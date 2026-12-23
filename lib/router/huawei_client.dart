import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'router_driver.dart';
import 'router_errors.dart';
import 'router_models.dart';
import 'router_parsers.dart';
import 'wlan_payload_builder.dart';

enum WriteOutcome { confirmed, droppedPendingVerify }

class HuaweiHg8145v5Client implements RouterDriver {
  HuaweiHg8145v5Client();

  @override
  String get driverId => 'huawei_ont_asp';

  RouterCredentials? _credentials;
  String? _cookieHeader;
  DateTime? _lastActiveAt;
  int _consecutiveAuthFailures = 0;
  String _sntpPagePath = '/html/ssmp/sntp/sntp_tedata.asp';

  // Persistent HttpClient scoped to one router host (avoids 8+ TLS handshakes per refresh).
  HttpClient? _sharedClient;
  String? _sharedClientHost;

  // Cached per-page CSRF tokens (`hwonttoken` / `onttoken`) extracted from .asp pages.
  final Map<String, String> _pageTokens = {};

  // Strict single-session queue (Huawei allows only 1 active admin session).
  Future<void> _queue = Future<void>.value();

  @override
  bool get isLoggedIn => _cookieHeader != null && _credentials != null;
  @override
  int get consecutiveAuthFailures => _consecutiveAuthFailures;

  void resetAuthFailures() {
    _consecutiveAuthFailures = 0;
  }

  Future<T> _runExclusive<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _queue = _queue.then((_) async {
      try {
        final result = await action();
        completer.complete(result);
      } catch (err, stack) {
        completer.completeError(err, stack);
      }
    });
    return completer.future;
  }

  HttpClient _getScopedClient(String allowedHost) {
    if (_sharedClient != null && _sharedClientHost == allowedHost) {
      return _sharedClient!;
    }
    _resetSharedClient();
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 5)
      ..idleTimeout = const Duration(seconds: 30)
      ..maxConnectionsPerHost = 1
      ..autoUncompress = false;
    // Scoped strictly to the user's configured router gateway IP.
    client.badCertificateCallback = (X509Certificate cert, String host, int port) {
      return host == allowedHost;
    };
    _sharedClient = client;
    _sharedClientHost = allowedHost;
    return client;
  }

  void _resetSharedClient() {
    _sharedClient?.close(force: true);
    _sharedClient = null;
    _sharedClientHost = null;
  }

  /// Creates an isolated single-use client for POST writes so writes never
  /// force-close `_sharedClient` while a GET is in flight.
  HttpClient _createEphemeralClient(String allowedHost) {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 5)
      ..idleTimeout = const Duration(seconds: 5)
      ..maxConnectionsPerHost = 1
      ..autoUncompress = false;
    client.badCertificateCallback = (X509Certificate cert, String host, int port) {
      return host == allowedHost;
    };
    return client;
  }

  /// Sends a POST write exactly ONCE (zero automatic retries).
  /// Returns `null` when the router dropped the socket after the request was
  /// written (e.g. during a Wi-Fi radio restart), so callers verify state
  /// by reading instead of re-sending a stale CSRF token.
  Future<({int statusCode, String body, List<String> rawSetCookies})?>
      _sendOneShotWrite({
    required RouterCredentials creds,
    required String path,
    required String body,
    required String refererPath,
    Duration responseTimeout = const Duration(seconds: 15),
  }) async {
    final uri = Uri.parse('${creds.baseUrl}$path');
    final client = _createEphemeralClient(creds.normalizedHost);
    var bodySent = false;
    try {
      final req = await client.postUrl(uri);
      req.followRedirects = false;
      req.persistentConnection = false;
      req.headers.set(HttpHeaders.hostHeader, creds.normalizedHost);
      req.headers.set(HttpHeaders.connectionHeader, 'close');
      req.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      req.headers.set(HttpHeaders.refererHeader, '${creds.baseUrl}$refererPath');
      req.headers.set(HttpHeaders.userAgentHeader, 'Mozilla/5.0');
      req.headers.set(
        HttpHeaders.contentTypeHeader,
        'application/x-www-form-urlencoded',
      );
      if (_cookieHeader != null && _cookieHeader!.isNotEmpty) {
        req.headers.set(HttpHeaders.cookieHeader, _cookieHeader!);
      }
      final bodyBytes = utf8.encode(body);
      req.headers.set(
        HttpHeaders.contentLengthHeader,
        bodyBytes.length.toString(),
      );
      req.add(bodyBytes);
      bodySent = true;

      final res = await req.close().timeout(responseTimeout);
      final rawSetCookies =
          res.headers[HttpHeaders.setCookieHeader] ?? const <String>[];
      final builder = BytesBuilder(copy: false);
      try {
        await for (final chunk in res.timeout(responseTimeout)) {
          builder.add(chunk);
        }
      } on HttpException {
        if (builder.isEmpty) return null;
      }
      final text =
          const Utf8Decoder(allowMalformed: true).convert(builder.takeBytes());
      return (statusCode: res.statusCode, body: text, rawSetCookies: rawSetCookies);
    } on SocketException catch (e) {
      if (bodySent) return null;
      throw RouterException(
        RouterErrorCode.unreachable,
        'Cannot reach router at ${creds.normalizedHost}: ${e.message}',
        endpoint: path,
        rawDetail: e.message,
      );
    } on HttpException catch (e) {
      if (bodySent) return null;
      throw RouterException(
        RouterErrorCode.unreachable,
        'HTTP error on $path: ${e.message}',
        endpoint: path,
        rawDetail: e.message,
      );
    } on TimeoutException {
      if (bodySent) return null;
      throw RouterException(
        RouterErrorCode.unreachable,
        'Router request timed out (${creds.normalizedHost}$path)',
        endpoint: path,
      );
    } on HandshakeException catch (e) {
      throw RouterException(
        RouterErrorCode.unreachable,
        'TLS handshake failed: ${e.message}',
        endpoint: path,
        rawDetail: e.message,
      );
    } finally {
      client.close(force: true);
    }
  }



  Future<({int statusCode, String body, List<String> rawSetCookies})> _sendRequest({
    required RouterCredentials creds,
    required String method,
    required String path,
    String? body,
    String? cookieHeader,
    String? contentType,
    String? refererPath,
    int retriesLeft = 3,
    bool forceCloseConnection = false,
  }) async {
    final uri = Uri.parse('${creds.baseUrl}$path');
    if (forceCloseConnection) {
      _resetSharedClient();
    }
    final client = _getScopedClient(creds.normalizedHost);

    try {
      final HttpClientRequest req;
      if (method == 'POST') {
        req = await client.postUrl(uri);
      } else {
        req = await client.getUrl(uri);
      }

      req.followRedirects = false;
      req.persistentConnection = !forceCloseConnection;
      req.headers.set(HttpHeaders.hostHeader, creds.normalizedHost);
      req.headers.set(
        HttpHeaders.connectionHeader,
        forceCloseConnection ? 'close' : 'keep-alive',
      );
      req.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      req.headers.set(
        HttpHeaders.refererHeader,
        '${creds.baseUrl}${refererPath ?? '/'}',
      );
      req.headers.set(HttpHeaders.userAgentHeader, 'Mozilla/5.0');
      if (contentType != null) {
        req.headers.set(HttpHeaders.contentTypeHeader, contentType);
      }
      if (cookieHeader != null && cookieHeader.isNotEmpty) {
        req.headers.set(HttpHeaders.cookieHeader, cookieHeader);
      }
      if (body != null) {
        final bodyBytes = utf8.encode(body);
        req.headers.set(HttpHeaders.contentLengthHeader, bodyBytes.length.toString());
        req.add(bodyBytes);
      }

      final res = await req.close().timeout(const Duration(seconds: 12));
      final rawSetCookies = res.headers[HttpHeaders.setCookieHeader] ?? const <String>[];

      final builder = BytesBuilder(copy: false);
      try {
        await for (final chunk in res.timeout(const Duration(seconds: 15))) {
          builder.add(chunk);
        }
      } on HttpException catch (e) {
        final effectiveRetries = method == 'POST' ? 0 : retriesLeft;
        if (effectiveRetries > 0) {
          _resetSharedClient();
          await Future<void>.delayed(const Duration(milliseconds: 350));
          return await _sendRequest(
            creds: creds,
            method: method,
            path: path,
            body: body,
            cookieHeader: cookieHeader,
            contentType: contentType,
            refererPath: refererPath,
            retriesLeft: effectiveRetries - 1,
            forceCloseConnection: true,
          );
        }
        throw RouterException(
          RouterErrorCode.unreachable,
          'Connection closed by router on $path: ${e.message}',
          endpoint: path,
          rawDetail: 'partialBytes=${builder.length}: ${e.message}',
        );
      }

      final text = const Utf8Decoder(allowMalformed: true).convert(builder.takeBytes());
      return (statusCode: res.statusCode, body: text, rawSetCookies: rawSetCookies);
    } on RouterException {
      rethrow;
    } on SocketException catch (e) {
      final effectiveRetries = method == 'POST' ? 0 : retriesLeft;
      if (effectiveRetries > 0) {
        _resetSharedClient();
        await Future<void>.delayed(const Duration(milliseconds: 250));
        return await _sendRequest(
          creds: creds,
          method: method,
          path: path,
          body: body,
          cookieHeader: cookieHeader,
          contentType: contentType,
          refererPath: refererPath,
          retriesLeft: effectiveRetries - 1,
          forceCloseConnection: true,
        );
      }
      throw RouterException(
        RouterErrorCode.unreachable,
        'Cannot reach router at ${creds.normalizedHost}: ${e.message}',
        endpoint: path,
        rawDetail: e.message,
      );
    } on TimeoutException {
      _resetSharedClient();
      throw RouterException(
        RouterErrorCode.unreachable,
        'Router request timed out (${creds.normalizedHost}$path)',
        endpoint: path,
      );
    } on HandshakeException catch (e) {
      _resetSharedClient();
      throw RouterException(
        RouterErrorCode.unreachable,
        'TLS handshake failed: ${e.message}',
        endpoint: path,
        rawDetail: e.message,
      );
    } on HttpException catch (e) {
      final effectiveRetries = method == 'POST' ? 0 : retriesLeft;
      if (effectiveRetries > 0) {
        _resetSharedClient();
        await Future<void>.delayed(const Duration(milliseconds: 250));
        return await _sendRequest(
          creds: creds,
          method: method,
          path: path,
          body: body,
          cookieHeader: cookieHeader,
          contentType: contentType,
          refererPath: refererPath,
          retriesLeft: effectiveRetries - 1,
          forceCloseConnection: true,
        );
      }
      throw RouterException(
        RouterErrorCode.unreachable,
        'HTTP error on $path: ${e.message}',
        endpoint: path,
        rawDetail: e.message,
      );
    }
  }

  /// Detects session-expired responses including redirect scripts and waiting pages.
  bool _isSessionExpiredResponse(int statusCode, String body) {
    if (statusCode == 302) return true;
    return body.contains('login.cgi') ||
        body.contains('GetRandCnt') ||
        body.contains('top.location.replace') ||
        body.contains('Waiting...');
  }

  /// Verifies that an HTML ASP page finished downloading cleanly.
  bool _isCompleteHtmlPage(String body) {
    return body.toLowerCase().contains('</html>');
  }

  /// Pre-login auth token endpoint (`/asp/GetRandCount.asp`).
  Future<String> _fetchPreLoginToken(RouterCredentials creds) async {
    final res = await _sendRequest(
      creds: creds,
      method: 'POST',
      path: '/asp/GetRandCount.asp',
      contentType: 'application/x-www-form-urlencoded',
      cookieHeader: 'Cookie=body:Language:english:id=-1;path=/',
      retriesLeft: 0,
    );
    final token = cleanHuaweiToken(res.body);
    if (token.isEmpty) {
      throw const RouterException(
        RouterErrorCode.unreachable,
        'Router returned an empty auth token.',
        endpoint: '/asp/GetRandCount.asp',
      );
    }
    return token;
  }

  /// Post-login fallback token endpoint verified live on HG8145V5
  /// (`/html/ssmp/common/GetRandToken.asp` returns HTTP 200 with 64-byte token).
  Future<String> _fetchRandToken(RouterCredentials creds) async {
    final res = await _sendRequest(
      creds: creds,
      method: 'POST',
      path: '/html/ssmp/common/GetRandToken.asp',
      contentType: 'application/x-www-form-urlencoded',
      cookieHeader: _cookieHeader,
      retriesLeft: 0,
    );
    final token = cleanHuaweiToken(res.body);
    if (token.isEmpty) {
      throw const RouterException(
        RouterErrorCode.unreachable,
        'Router returned an empty CSRF token.',
        endpoint: '/html/ssmp/common/GetRandToken.asp',
      );
    }
    return token;
  }



  /// Internal login that assumes the caller already holds `_runExclusive`.
  Future<void> _loginUnlocked(
    RouterCredentials creds, {
    bool forceOverrideLockoutGuard = false,
  }) async {
    if (_consecutiveAuthFailures >= 2 && !forceOverrideLockoutGuard) {
      throw const RouterException(
        RouterErrorCode.lockoutGuard,
        '2 failed login attempts detected. Check credentials carefully to avoid Huawei 3-attempt lockout.',
      );
    }

    _credentials = creds;
    _pageTokens.clear();
    final token = await _fetchPreLoginToken(creds);
    final encodedPassword = base64Encode(utf8.encode(creds.password));

    final formBody = [
      'UserName=${Uri.encodeComponent(creds.username)}',
      'PassWord=${Uri.encodeComponent(encodedPassword)}',
      'Language=english',
      'x.X_HW_Token=${Uri.encodeComponent(token)}',
    ].join('&');

    final res = await _sendRequest(
      creds: creds,
      method: 'POST',
      path: '/login.cgi',
      body: formBody,
      contentType: 'application/x-www-form-urlencoded',
      cookieHeader: 'Cookie=body:Language:english:id=-1;path=/',
      retriesLeft: 0,
    );

    if (res.body.contains('frame001') ||
        res.body.toLowerCase().contains('already logged in')) {
      throw const RouterException(
        RouterErrorCode.sessionBusy,
        'Another admin session is active on the router.',
        statusCode: 409,
      );
    }

    // Only increment lockout counter when router explicitly reports invalid credentials.
    final explicitAuthError = res.body.contains('frame004') ||
        res.body.contains('Password error') ||
        res.body.contains('errloginlockNum');
    if (explicitAuthError) {
      _consecutiveAuthFailures += 1;
      _cookieHeader = null;
      throw const RouterException(
        RouterErrorCode.authFailed,
        'Invalid router username or password.',
        statusCode: 401,
      );
    }

    if (res.statusCode >= 400) {
      throw RouterException(
        RouterErrorCode.unreachable,
        'Router returned HTTP ${res.statusCode} during login.',
        statusCode: res.statusCode,
        endpoint: '/login.cgi',
      );
    }

    final cookieParts = res.rawSetCookies
        .map((raw) => raw.split(';').first.trim())
        .where((part) => part.isNotEmpty)
        .toList();
    _cookieHeader = cookieParts.isNotEmpty
        ? cookieParts.join('; ')
        : 'Cookie=body:Language:english:id=-1;path=/';
    _lastActiveAt = DateTime.now();
    _consecutiveAuthFailures = 0;
    // Huawei closes the pre-auth socket after /login.cgi; start fresh for authenticated GETs.
    _resetSharedClient();
  }

  /// Best-effort logout inside `_runExclusive` with a short timeout.
  Future<void> _logoutBestEffortUnlocked(RouterCredentials creds) async {
    final cookie = _cookieHeader;
    if (cookie == null) return;
    try {
      await _sendRequest(
        creds: creds,
        method: 'POST',
        path: '/logout.cgi',
        cookieHeader: cookie,
        retriesLeft: 0,
        forceCloseConnection: true,
      ).timeout(const Duration(seconds: 2));
    } catch (_) {
      // Session may already be expired; ignore and continue.
    } finally {
      _cookieHeader = null;
      _lastActiveAt = null;
      _pageTokens.clear();
      _resetSharedClient();
    }
  }

  /// Ensures we have a fresh session safely inside `_runExclusive` (no deadlock).
  Future<RouterCredentials> _ensureFreshSessionUnlocked() async {
    final creds = _credentials;
    if (creds == null) {
      throw const RouterException(
        RouterErrorCode.sessionExpired,
        'Not authenticated.',
      );
    }
    final stale = _cookieHeader == null ||
        _lastActiveAt == null ||
        DateTime.now().difference(_lastActiveAt!) > const Duration(minutes: 4);
    if (stale) {
      await _logoutBestEffortUnlocked(creds);
      await _loginUnlocked(creds);
    }
    return creds;
  }

  /// Authenticates against Huawei HG8145V5 with lockout safety.
  @override
  Future<void> login(
    RouterCredentials creds, {
    bool forceOverrideLockoutGuard = false,
  }) {
    return _runExclusive(
      () => _loginUnlocked(
        creds,
        forceOverrideLockoutGuard: forceOverrideLockoutGuard,
      ),
    );
  }

  @override
  Future<void> logout() async {
    final creds = _credentials;
    final cookie = _cookieHeader;
    if (creds == null || cookie == null) {
      _cookieHeader = null;
      _pageTokens.clear();
      _resetSharedClient();
      return;
    }

    await _runExclusive(() async {
      try {
        await _sendRequest(
          creds: creds,
          method: 'POST',
          path: '/logout.cgi',
          cookieHeader: cookie,
          retriesLeft: 0,
          forceCloseConnection: true,
        );
      } catch (_) {
        // Best-effort logout
      } finally {
        _cookieHeader = null;
        _lastActiveAt = null;
        _pageTokens.clear();
        _resetSharedClient();
      }
    });
  }

  Future<String> _authenticatedGet(String path) async {
    return _runExclusive(() async {
      final creds = await _ensureFreshSessionUnlocked();
      final res = await _sendRequest(
        creds: creds,
        method: 'GET',
        path: path,
        cookieHeader: _cookieHeader,
      );

      if (_isSessionExpiredResponse(res.statusCode, res.body)) {
        _cookieHeader = null;
        throw RouterException(
          RouterErrorCode.sessionExpired,
          'Router session expired. Please reconnect.',
          statusCode: 401,
          endpoint: path,
        );
      }

      if (path.contains('.asp') &&
          !path.contains('GetLanUserDevInfo') &&
          !_isCompleteHtmlPage(res.body)) {
        throw RouterException(
          RouterErrorCode.unreachable,
          'Incomplete HTML response received from $path.',
          endpoint: path,
          rawDetail: 'bytes=${res.body.length}',
        );
      }

      final token = extractOntToken(res.body);
      if (token != null && token.isNotEmpty) {
        _pageTokens[path] = token;
      }

      _lastActiveAt = DateTime.now();
      return res.body;
    });
  }

  /// Fetches a secondary page strictly inside the exclusive queue.
  /// Returns `null` on failure so callers keep the last known-good value
  /// instead of overwriting UI data with an empty list.
  Future<String?> _fastSafeGet(String path) async {
    final creds = _credentials;
    final cookie = _cookieHeader;
    if (creds == null || cookie == null) return null;
    return _runExclusive(() async {
      try {
        final res = await _sendRequest(
          creds: creds,
          method: 'GET',
          path: path,
          cookieHeader: cookie,
          retriesLeft: 1,
        );
        if (res.statusCode >= 400 ||
            _isSessionExpiredResponse(res.statusCode, res.body)) {
          return null;
        }
        final token = extractOntToken(res.body);
        if (token != null && token.isNotEmpty) {
          _pageTokens[path] = token;
        }
        _lastActiveAt = DateTime.now();
        return res.body;
      } catch (_) {
        return null;
      }
    });
  }

  @override
  Future<RouterSnapshot> fetchSnapshot({RouterSnapshot? previous}) async {
    // 1. Verify active session with primary WLAN config GET.
    final wlanHtml = await _authenticatedGet('/html/amp/wlanbasic/WlanBasic.asp?2G');
    final wlan = parseWlanConfig(wlanHtml);

    // 2. Fetch remaining pages sequentially over the single keep-alive TLS socket.
    // Every call enters _runExclusive so concurrent requests cannot collide.
    final adv5Html = await _fastSafeGet('/html/amp/wlanadv/wlanadvance_com_api.asp');
    final opticHtml = await _fastSafeGet('/html/amp/opticinfo/opticinfo.asp');
    final deviceHtml = await _fastSafeGet('/html/ssmp/deviceinfo/deviceinfo.asp');
    final firewallHtml = await _fastSafeGet('/html/bbsp/firewalllevel/firewalllevel.asp');
    var sntpHtml = await _fastSafeGet('/html/ssmp/sntp/sntp_tedata.asp');
    if (sntpHtml != null) {
      _sntpPagePath = '/html/ssmp/sntp/sntp_tedata.asp';
    } else {
      // Fallback for non-WE EchoLife ONTs (EG8145V5, HG8145X6, HG8245W5)
      sntpHtml = await _fastSafeGet('/html/ssmp/sntp/sntp.asp');
      if (sntpHtml != null) {
        _sntpPagePath = '/html/ssmp/sntp/sntp.asp';
      }
    }
    final devicesHtml = await _fastSafeGet('/html/bbsp/common/GetLanUserDevInfo.asp');
    final macFilterHtml = await _fastSafeGet('/html/bbsp/wlanmacfilter/wlanmacfilter.asp');
    final wanHtml = await _fastSafeGet('/html/bbsp/waninfo/waninfo.asp');
    final staHtml = await _fastSafeGet('/html/amp/wlaninfo/getassociateddeviceinfo.asp');

    final stale = <String>{};
    if (adv5Html == null && previous != null) stale.add('adv5');
    if (opticHtml == null && previous != null) stale.add('optical');
    if (deviceHtml == null && previous != null) stale.add('vitals');
    if ((firewallHtml == null || sntpHtml == null) && previous != null) {
      stale.add('security');
    }
    if (devicesHtml == null && previous != null) stale.add('devices');
    if (macFilterHtml == null && previous != null) stale.add('macFilter');

    final adv5 = adv5Html != null
        ? parseWlan5gAdvanced(adv5Html, wlanBasicHtml: wlanHtml)
        : (
            channel: previous?.band5.channel ?? 'Auto',
            withoutDfs: previous?.band5.autoChannelWithoutDfs ?? false,
          );
    final adv2g = adv5Html != null
        ? parse2gAdvanceSettings(adv5Html)
        : (standard: previous?.band24.standard, transmitPower: previous?.band24.transmitPower);

    return RouterSnapshot(
      fetchedAt: DateTime.now(),
      optical: opticHtml != null
          ? parseOpticalHealth(opticHtml)
          : (previous?.optical ?? parseOpticalHealth('')),
      vitals: deviceHtml != null
          ? parseDeviceVitals(deviceHtml)
          : (previous?.vitals ?? parseDeviceVitals('')),
      band24: wlan.band24.copyWith(
        standard: adv2g.standard ?? wlan.band24.standard,
        transmitPower: adv2g.transmitPower ?? wlan.band24.transmitPower,
      ),
      band5: wlan.band5.copyWith(
        channel: adv5.channel,
        autoChannelWithoutDfs: adv5.withoutDfs,
      ),
      security: (firewallHtml != null || sntpHtml != null)
          ? parseSecurityAndTime(
              firewallHtml: firewallHtml ?? '',
              sntpHtml: sntpHtml ?? '',
            )
          : (previous?.security ??
              parseSecurityAndTime(firewallHtml: '', sntpHtml: '')),
      devices: devicesHtml != null
          ? parseDeviceList(devicesHtml)
          : (previous?.devices ?? const <ConnectedDevice>[]),
      macFilter: macFilterHtml != null
          ? parseMacFilter(macFilterHtml)
          : (previous?.macFilter ??
              const MacFilterConfig(mode: MacFilterMode.off, entries: [])),
      staleSections: stale,
      wanStats: wanHtml != null
          ? (parseWanTrafficStats(wanHtml) ?? previous?.wanStats)
          : previous?.wanStats,
      deviceWifiStats: staHtml != null
          ? parseAssociatedDeviceStats(staHtml)
          : (previous?.deviceWifiStats ?? const <String, DeviceWifiStats>{}),
    );
  }

  String _encodeHuaweiForm(Map<String, String> fields, String token) {
    final parts = <String>[];
    for (final entry in fields.entries) {
      parts.add(
        '${Uri.encodeComponent(entry.key)}=${Uri.encodeComponent(entry.value)}',
      );
    }
    // Huawei's C CGI parser expects x.X_HW_Token as the final parameter.
    parts.add('x.X_HW_Token=${Uri.encodeComponent(token)}');
    return parts.join('&');
  }

  void _ensureSetSucceeded(
    ({int statusCode, String body, List<String> rawSetCookies}) res,
    String actionLabel, {
    String? endpoint,
    String? action,
    String? band,
  }) {
    if (res.statusCode >= 400) {
      throw RouterException(
        RouterErrorCode.applyFailed,
        '$actionLabel (HTTP ${res.statusCode}).',
        statusCode: res.statusCode,
        endpoint: endpoint,
        action: action ?? actionLabel,
        band: band,
      );
    }
    if (_isSessionExpiredResponse(res.statusCode, res.body)) {
      _cookieHeader = null;
      throw RouterException(
        RouterErrorCode.sessionExpired,
        'Router session expired. Please reconnect.',
        statusCode: 401,
        endpoint: endpoint,
        action: action ?? actionLabel,
      );
    }
    final errMatch = RegExp(r'ErrCode\s*=\s*["\x27]?([0-9a-zA-Z_-]+)')
        .firstMatch(res.body);
    if (errMatch != null && errMatch.group(1) != '0') {
      throw RouterException(
        RouterErrorCode.applyFailed,
        '$actionLabel (Router ErrCode ${errMatch.group(1)}).',
        endpoint: endpoint,
        action: action ?? actionLabel,
        rawDetail: 'ErrCode=${errMatch.group(1)}',
      );
    }
  }

  /// Fetches ONLY connected devices (`GetLanUserDevInfo.asp`, ~8 KB — ~40x faster than full snapshot).
  @override
  Future<List<ConnectedDevice>> fetchDevicesOnly() async {
    final html = await _authenticatedGet('/html/bbsp/common/GetLanUserDevInfo.asp');
    return parseDeviceList(html);
  }

  /// Fetches ONLY router vitals, firewall, and NTP (~114 KB instead of ~560 KB).
  @override
  Future<({DeviceVitals vitals, SystemSecurityState security, bool securityStale})>
      fetchSettingsOnly({SystemSecurityState? previousSecurity}) async {
    final deviceHtml = await _authenticatedGet('/html/ssmp/deviceinfo/deviceinfo.asp');
    final firewallHtml = await _fastSafeGet('/html/bbsp/firewalllevel/firewalllevel.asp');
    var sntpHtml = await _fastSafeGet('/html/ssmp/sntp/sntp_tedata.asp');
    if (sntpHtml != null) {
      _sntpPagePath = '/html/ssmp/sntp/sntp_tedata.asp';
    } else {
      // Fallback for non-WE EchoLife ONTs (EG8145V5, HG8145X6, HG8245W5)
      sntpHtml = await _fastSafeGet('/html/ssmp/sntp/sntp.asp');
      if (sntpHtml != null) {
        _sntpPagePath = '/html/ssmp/sntp/sntp.asp';
      }
    }
    final securityStale = (firewallHtml == null || sntpHtml == null);
    return (
      vitals: parseDeviceVitals(deviceHtml),
      security: (firewallHtml != null || sntpHtml != null)
          ? parseSecurityAndTime(
              firewallHtml: firewallHtml ?? '',
              sntpHtml: sntpHtml ?? '',
            )
          : (previousSecurity ??
              parseSecurityAndTime(firewallHtml: '', sntpHtml: '')),
      securityStale: securityStale,
    );
  }

  /// Polls `/html/amp/common/getSsidProcFlag.asp?&1=1` until the router
  /// finishes applying the previous Wi-Fi change.
  /// Returns `'ready'`, `'busy'`, or `'unreachable'`.
  Future<String> checkWifiReadyStatus(
    int ssidIndex, {
    int maxAttempts = 5,
    Duration interval = const Duration(seconds: 2),
  }) async {
    final creds = _credentials;
    if (creds == null) return 'ready';
    for (var i = 0; i < maxAttempts; i++) {
      final res = await _sendOneShotWrite(
        creds: creds,
        path: '/html/amp/common/getSsidProcFlag.asp?&1=1',
        body: 'wlanid=$ssidIndex',
        refererPath: ssidIndex == 5
            ? '/html/amp/wlanbasic/WlanBasic.asp?5G'
            : '/html/amp/wlanbasic/WlanBasic.asp?2G',
        responseTimeout: const Duration(seconds: 6),
      );
      if (res == null) {
        return 'unreachable';
      }
      if (!isWifiBusyFlag(res.body)) {
        return 'ready';
      }
      if (i < maxAttempts - 1) {
        await Future<void>.delayed(interval);
      }
    }
    return 'busy';
  }

  Future<bool> waitForWifiReady(
    int ssidIndex, {
    int maxAttempts = 5,
    Duration interval = const Duration(seconds: 2),
  }) async {
    return (await checkWifiReadyStatus(
          ssidIndex,
          maxAttempts: maxAttempts,
          interval: interval,
        )) ==
        'ready';
  }

  Future<({bool matched, WifiBandConfig? actual, String detail})>
      _verifyWifiChangeAfterDrop({
    required RouterCredentials creds,
    required WifiBand band,
    required WifiPatch patch,
  }) async {
    final deadline = DateTime.now().add(const Duration(seconds: 45));
    var lastDetail = 'timeout_no_response';
    while (DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(seconds: 3));
      try {
        await login(creds);
        final pagePath = band == WifiBand.band5
            ? '/html/amp/wlanbasic/WlanBasic.asp?5G'
            : '/html/amp/wlanbasic/WlanBasic.asp?2G';
        final html = await _authenticatedGet(pagePath);
        if (!_isCompleteHtmlPage(html)) {
          lastDetail = 'incomplete_html';
          continue;
        }
        final parsed = parseWlanConfig(html);
        final actual = band == WifiBand.band5 ? parsed.band5 : parsed.band24;
        final ssidOk = patch.ssid == null || actual.ssid == patch.ssid;
        final bcastOk = patch.broadcastEnabled == null ||
            actual.broadcastEnabled == patch.broadcastEnabled;
        final isoOk = patch.isolation == null ||
            actual.isolation == patch.isolation;
        final maxOk = patch.maxAssociatedDevices == null ||
            actual.maxAssociatedDevices == patch.maxAssociatedDevices;
        final keyOk = patch.wpaKey == null ||
            patch.wpaKey!.isEmpty ||
            actual.wpaKey == patch.wpaKey;
        if (ssidOk && bcastOk && isoOk && maxOk && keyOk) {
          return (matched: true, actual: actual, detail: 'matched');
        }
        lastDetail = 'mismatch_retrying';
      } on RouterException catch (e) {
        if (e.code == RouterErrorCode.lockoutGuard) rethrow;
        lastDetail = e.code.name;
      } catch (e) {
        lastDetail = e.runtimeType.toString();
      }
    }
    return (matched: false, actual: null, detail: lastDetail);
  }

  /// Obtains a fresh session-scoped `hwonttoken` from the tiny 2.6 KB `reset.asp`
  /// page (verified live on HG8145V5: avoids downloading 310 KB `WlanBasic.asp`
  /// which drops mid-stream over Wi-Fi with `Connection closed while receiving data`).
  Future<String> _fetchFastCsrfToken(
    RouterCredentials creds, {
    bool skipCache = false,
  }) async {
    if (!skipCache) {
      final cached2g = _pageTokens.remove('/html/amp/wlanbasic/WlanBasic.asp?2G');
      final cached5g = _pageTokens.remove('/html/amp/wlanbasic/WlanBasic.asp?5G');
      if (cached5g != null && cached5g.isNotEmpty) return cached5g;
      if (cached2g != null && cached2g.isNotEmpty) return cached2g;
    }

    try {
      final res = await _sendRequest(
        creds: creds,
        method: 'GET',
        path: '/html/ssmp/reset/reset.asp',
        cookieHeader: _cookieHeader,
        retriesLeft: 2,
      );
      if (res.statusCode == 200 &&
          !_isSessionExpiredResponse(res.statusCode, res.body) &&
          _isCompleteHtmlPage(res.body)) {
        final tok = extractOntToken(res.body);
        if (tok != null && tok.isNotEmpty) return tok;
      }
    } catch (_) {
      // Fall through to post-login GetRandToken.asp (64 bytes).
    }

    return _fetchRandToken(creds);
  }

  /// Updates a single Wi-Fi band and returns an honest 3-state outcome:
  /// - [WifiSaveOutcome.confirmed]: acknowledged by router (and re-read if possible)
  /// - [WifiSaveOutcome.sentUnverified]: request was sent, but connection dropped before verification
  /// - [WifiSaveOutcome.failed]: router explicitly rejected or was busy (throws [RouterException])
  @override
  Future<({WifiSaveOutcome outcome, WifiBandConfig? verifiedConfig})> updateWifi({
    required WifiBand band,
    required WifiPatch patch,
    required WifiBandConfig current,
  }) async {
    final ssidIndex = band == WifiBand.band5 ? 5 : 1;
    final bandLabel = band == WifiBand.band5 ? '5G' : '2.4G';

    final stepResult = await _runExclusive(() async {
      final creds = await _ensureFreshSessionUnlocked();

      // 1. Always check whether the router is busy BEFORE fetching the token.
      final busyStatus = await checkWifiReadyStatus(ssidIndex);
      if (busyStatus == 'busy') {
        throw RouterException(
          RouterErrorCode.routerBusy,
          'Router is busy applying a previous Wi-Fi change. Please try again in a few seconds.',
          endpoint: '/html/amp/common/getSsidProcFlag.asp',
          action: 'updateWifi($bandLabel)',
          band: bandLabel,
          busyCheckResult: busyStatus,
        );
      }

      // 2. Fetch fresh CSRF token AFTER the busy wait completes.
      var token = await _fetchFastCsrfToken(creds);

      // 3. Build exact HG8145V5 browser payload (`c1`, `w`, `y`, optional `k`, `c2`).
      final request = buildWlanSetRequest(
        band: band,
        patch: patch,
        current: current,
      );

      // 4. Send POST exactly ONCE on an isolated client.
      var res = await _sendOneShotWrite(
        creds: creds,
        path: request.path,
        body: request.encodeBody(token),
        refererPath: request.refererPath,
      );

      // If session expired, re-login once and retry the rejected POST once.
      if (res != null && _isSessionExpiredResponse(res.statusCode, res.body)) {
        await _logoutBestEffortUnlocked(creds);
        await _loginUnlocked(creds);
        token = await _fetchFastCsrfToken(creds, skipCache: true);
        res = await _sendOneShotWrite(
          creds: creds,
          path: request.path,
          body: request.encodeBody(token),
          refererPath: request.refererPath,
        );
      } else if (res != null && res.statusCode == 403) {
        // Retry once on HTTP 403 with a guaranteed-fresh token.
        token = await _fetchFastCsrfToken(creds, skipCache: true);
        res = await _sendOneShotWrite(
          creds: creds,
          path: request.path,
          body: request.encodeBody(token),
          refererPath: request.refererPath,
        );
      }

      if (res == null) {
        return (
          outcome: WifiSaveOutcome.sentUnverified,
          creds: creds,
          busyStatus: busyStatus,
        );
      }

      _ensureSetSucceeded(
        res,
        'Failed to save Wi-Fi settings',
        endpoint: request.path,
        action: 'updateWifi($bandLabel)',
      );
      _pageTokens.remove('/html/amp/wlanbasic/WlanBasic.asp?2G');
      _pageTokens.remove('/html/amp/wlanbasic/WlanBasic.asp?5G');
      _lastActiveAt = DateTime.now();
      return (
        outcome: WifiSaveOutcome.confirmed,
        creds: creds,
        busyStatus: busyStatus,
      );
    });

    if (stepResult.outcome == WifiSaveOutcome.sentUnverified) {
      final credsChanged =
          (patch.ssid != null && patch.ssid != current.ssid) ||
              (patch.wpaKey != null && patch.wpaKey!.isNotEmpty);
      if (credsChanged) {
        // Do not pretend success and do not block waiting on an SSID the phone won't auto-join.
        return (outcome: WifiSaveOutcome.sentUnverified, verifiedConfig: null);
      }
      final verified = await _verifyWifiChangeAfterDrop(
        creds: stepResult.creds,
        band: band,
        patch: patch,
      );
      if (verified.matched) {
        return (
          outcome: WifiSaveOutcome.confirmed,
          verifiedConfig: verified.actual,
        );
      }
      return (outcome: WifiSaveOutcome.sentUnverified, verifiedConfig: null);
    }

    // Best-effort re-read of real config after confirmed save; if router is
    // restarting the radio and drops the read, report sentUnverified honestly.
    try {
      await Future<void>.delayed(const Duration(seconds: 1));
      final html = await _authenticatedGet(
        band == WifiBand.band5
            ? '/html/amp/wlanbasic/WlanBasic.asp?5G'
            : '/html/amp/wlanbasic/WlanBasic.asp?2G',
      );
      if (_isCompleteHtmlPage(html)) {
        final parsed = parseWlanConfig(html);
        final actual = band == WifiBand.band5 ? parsed.band5 : parsed.band24;
        return (outcome: WifiSaveOutcome.confirmed, verifiedConfig: actual);
      }
    } on RouterException catch (e) {
      if (e.code == RouterErrorCode.lockoutGuard) rethrow;
    } catch (_) {
      // Fall through to sentUnverified so UI doesn't assume unverified values.
    }
    return (outcome: WifiSaveOutcome.confirmed, verifiedConfig: null);
  }

  /// Updates BOTH 2.4 GHz and 5 GHz in ONE atomic `simplewificfg.asp` `set.cgi` POST.
  @override
  Future<
      ({
        WifiSaveOutcome outcome,
        WifiBandConfig? verified24,
        WifiBandConfig? verified5,
      })> updateWifiBothBandsAtomic({
    required WifiBandConfig current24,
    required WifiBandConfig current5,
    required String ssid,
    required bool broadcastEnabled,
    required bool enable24,
    required bool enable5,
    String? wpaKey,
  }) async {
    final stepResult = await _runExclusive(() async {
      final creds = await _ensureFreshSessionUnlocked();

      final busyStatus = await checkWifiReadyStatus(1);
      if (busyStatus == 'busy') {
        throw RouterException(
          RouterErrorCode.routerBusy,
          'Router is busy applying a previous Wi-Fi change. Please try again in a few seconds.',
          endpoint: '/html/amp/common/getSsidProcFlag.asp',
          action: 'updateWifiBothBandsAtomic',
          band: '2.4G+5G',
          busyCheckResult: busyStatus,
        );
      }

      var token = await _fetchFastCsrfToken(creds);
      final request = buildDualBandSimpleWifiRequest(
        current24: current24,
        current5: current5,
        ssid24: ssid,
        ssid5: ssid,
        broadcastEnabled: broadcastEnabled,
        enable24: enable24,
        enable5: enable5,
        wpaKey: wpaKey,
      );

      var res = await _sendOneShotWrite(
        creds: creds,
        path: request.path,
        body: request.encodeBody(token),
        refererPath: request.refererPath,
      );

      if (res != null && _isSessionExpiredResponse(res.statusCode, res.body)) {
        await _logoutBestEffortUnlocked(creds);
        await _loginUnlocked(creds);
        token = await _fetchFastCsrfToken(creds, skipCache: true);
        res = await _sendOneShotWrite(
          creds: creds,
          path: request.path,
          body: request.encodeBody(token),
          refererPath: request.refererPath,
        );
      } else if (res != null && res.statusCode == 403) {
        token = await _fetchFastCsrfToken(creds, skipCache: true);
        res = await _sendOneShotWrite(
          creds: creds,
          path: request.path,
          body: request.encodeBody(token),
          refererPath: request.refererPath,
        );
      }

      if (res == null) {
        return (outcome: WifiSaveOutcome.sentUnverified, creds: creds);
      }

      _ensureSetSucceeded(
        res,
        'Failed to save dual-band Wi-Fi settings',
        endpoint: request.path,
        action: 'updateWifiBothBandsAtomic',
        band: '2.4G+5G',
      );
      _pageTokens.remove('/html/amp/wlanbasic/WlanBasic.asp?2G');
      _pageTokens.remove('/html/amp/wlanbasic/WlanBasic.asp?5G');
      _lastActiveAt = DateTime.now();
      return (outcome: WifiSaveOutcome.confirmed, creds: creds);
    });

    if (stepResult.outcome == WifiSaveOutcome.sentUnverified) {
      return (
        outcome: WifiSaveOutcome.sentUnverified,
        verified24: null,
        verified5: null,
      );
    }

    // Best-effort re-read of WlanBasic.asp?2G (contains both 2.4G and 5G stWlan).
    try {
      await Future<void>.delayed(const Duration(seconds: 1));
      final html = await _authenticatedGet('/html/amp/wlanbasic/WlanBasic.asp?2G');
      if (_isCompleteHtmlPage(html)) {
        final parsed = parseWlanConfig(html);
        return (
          outcome: WifiSaveOutcome.confirmed,
          verified24: parsed.band24.copyWith(enabled: enable24),
          verified5: parsed.band5.copyWith(
            enabled: enable5,
            channel: current5.channel,
            autoChannelWithoutDfs: current5.autoChannelWithoutDfs,
          ),
        );
      }
    } on RouterException catch (e) {
      if (e.code == RouterErrorCode.lockoutGuard) rethrow;
    } catch (_) {
      // Router restarted radio before re-read completed.
    }

    return (
      outcome: WifiSaveOutcome.confirmed,
      verified24: null,
      verified5: null,
    );
  }

  @override
  Future<void> set5gChannelWithoutDfs() async {
    await _runExclusive(() async {
      final creds = await _ensureFreshSessionUnlocked();
      const pagePath = '/html/amp/wlanadv/WlanAdvance.asp?5G';
      const setPath =
          '/html/amp/wlanadv/set.cgi?y=InternetGatewayDevice.LANDevice.1.WLANConfiguration.5&RequestFile=html/amp/wlanadv/WlanAdvance.asp';
      final fields = <String, String>{
        'y.Channel': '0',
        'y.AutoChannelEnable': '1',
        'y.X_HW_AutoChannelScope': '36,40,44,48',
      };

      var token = await _fetchFastCsrfToken(creds);
      var res = await _sendOneShotWrite(
        creds: creds,
        path: setPath,
        body: _encodeHuaweiForm(fields, token),
        refererPath: pagePath,
      );

      if (res != null && _isSessionExpiredResponse(res.statusCode, res.body)) {
        await _logoutBestEffortUnlocked(creds);
        await _loginUnlocked(creds);
        token = await _fetchFastCsrfToken(creds, skipCache: true);
        res = await _sendOneShotWrite(
          creds: creds,
          path: setPath,
          body: _encodeHuaweiForm(fields, token),
          refererPath: pagePath,
        );
      } else if (res != null && res.statusCode == 403) {
        token = await _fetchFastCsrfToken(creds, skipCache: true);
        res = await _sendOneShotWrite(
          creds: creds,
          path: setPath,
          body: _encodeHuaweiForm(fields, token),
          refererPath: pagePath,
        );
      }

      if (res != null) {
        _ensureSetSucceeded(
          res,
          'Failed to update 5GHz DFS channel setting',
          endpoint: setPath,
          action: 'set5gChannelWithoutDfs',
          band: '5G',
        );
      }
      _lastActiveAt = DateTime.now();
    });
  }

  /// Lightweight poll of `/html/bbsp/waninfo/waninfo.asp` for Live WAN Throughput.
  /// Uses `_authenticatedGet` so an expired idle Huawei session is transparently
  /// renewed instead of silently returning null.
  @override
  Future<WanTrafficStats?> fetchWanTrafficStats() async {
    try {
      final html = await _authenticatedGet('/html/bbsp/waninfo/waninfo.asp');
      return parseWanTrafficStats(html);
    } catch (_) {
      return null;
    }
  }

  /// Applies 2.4 GHz Bandwidth Saver settings (`X_HW_Standard` + `TransmitPower`)
  /// via verified `/html/amp/wlanadv/set.cgi` (`WlanAdvance.asp?2G`).
  @override
  Future<void> set2gBandwidthSaver({
    required String standard,
    required int transmitPower,
  }) async {
    await _runExclusive(() async {
      final creds = await _ensureFreshSessionUnlocked();
      final req = buildWlanAdvance2gSaverRequest(
        standard: standard,
        transmitPower: transmitPower,
      );

      var token = await _fetchFastCsrfToken(creds);
      var res = await _sendOneShotWrite(
        creds: creds,
        path: req.path,
        body: req.encodeBody(token),
        refererPath: req.refererPath,
      );

      if (res != null && _isSessionExpiredResponse(res.statusCode, res.body)) {
        await _logoutBestEffortUnlocked(creds);
        await _loginUnlocked(creds);
        token = await _fetchFastCsrfToken(creds, skipCache: true);
        res = await _sendOneShotWrite(
          creds: creds,
          path: req.path,
          body: req.encodeBody(token),
          refererPath: req.refererPath,
        );
      } else if (res != null && res.statusCode == 403) {
        token = await _fetchFastCsrfToken(creds, skipCache: true);
        res = await _sendOneShotWrite(
          creds: creds,
          path: req.path,
          body: req.encodeBody(token),
          refererPath: req.refererPath,
        );
      }

      if (res != null) {
        _ensureSetSucceeded(
          res,
          'Failed to update 2.4GHz bandwidth saver settings',
          endpoint: req.path,
          action: 'set2gBandwidthSaver',
          band: '2.4G',
        );
      }
      _lastActiveAt = DateTime.now();
    });
  }

  @override
  Future<void> setNtpEnabled({required bool enabled}) async {
    await _runExclusive(() async {
      final creds = await _ensureFreshSessionUnlocked();
      final pagePath = _sntpPagePath;
      final reqFile = pagePath.startsWith('/') ? pagePath.substring(1) : pagePath;
      final setPath =
          '/html/ssmp/sntp/set.cgi?x=InternetGatewayDevice.Time&RequestFile=$reqFile';
      final fields = <String, String>{
        'x.Enable': enabled ? '1' : '0',
        if (enabled) ...{
          'x.NTPServer1': 'clock.fmt.he.net',
          'x.NTPServer2': 'clock.nyc.he.net',
          'x.LocalTimeZoneName': 'Cairo',
          'x.X_HW_SynInterval': '86400',
        },
      };

      var token = await _fetchFastCsrfToken(creds);
      var res = await _sendOneShotWrite(
        creds: creds,
        path: setPath,
        body: _encodeHuaweiForm(fields, token),
        refererPath: pagePath,
      );

      if (res != null && _isSessionExpiredResponse(res.statusCode, res.body)) {
        await _logoutBestEffortUnlocked(creds);
        await _loginUnlocked(creds);
        token = await _fetchFastCsrfToken(creds, skipCache: true);
        res = await _sendOneShotWrite(
          creds: creds,
          path: setPath,
          body: _encodeHuaweiForm(fields, token),
          refererPath: pagePath,
        );
      }

      if (res != null) {
        _ensureSetSucceeded(
          res,
          'Failed to update NTP time sync',
          endpoint: setPath,
          action: 'setNtpEnabled',
        );
      }
      _lastActiveAt = DateTime.now();
    });
  }

  Future<void> enableNtpCairo() => setNtpEnabled(enabled: true);

  @override
  Future<void> setFirewallEnabled({required bool enabled}) async {
    await _runExclusive(() async {
      final creds = await _ensureFreshSessionUnlocked();
      const pagePath = '/html/bbsp/firewalllevel/firewalllevel.asp';
      const setPath =
          '/html/bbsp/firewalllevel/set.cgi?x=InternetGatewayDevice.X_HW_Security&RequestFile=html/bbsp/firewalllevel/firewalllevel.asp';
      final fields = <String, String>{
        'x.X_HW_FirewallLevel': enabled ? 'Medium' : 'Disable',
      };

      var token = await _fetchFastCsrfToken(creds);
      var res = await _sendOneShotWrite(
        creds: creds,
        path: setPath,
        body: _encodeHuaweiForm(fields, token),
        refererPath: pagePath,
      );

      if (res != null && _isSessionExpiredResponse(res.statusCode, res.body)) {
        await _logoutBestEffortUnlocked(creds);
        await _loginUnlocked(creds);
        token = await _fetchFastCsrfToken(creds, skipCache: true);
        res = await _sendOneShotWrite(
          creds: creds,
          path: setPath,
          body: _encodeHuaweiForm(fields, token),
          refererPath: pagePath,
        );
      }

      if (res != null) {
        _ensureSetSucceeded(
          res,
          'Failed to update Firewall level',
          endpoint: setPath,
          action: 'setFirewallEnabled',
        );
      }
      _lastActiveAt = DateTime.now();
    });
  }

  @override
  Future<void> rebootRouter() async {
    await _runExclusive(() async {
      final creds = await _ensureFreshSessionUnlocked();
      const pagePath = '/html/ssmp/reset/reset.asp';
      _pageTokens.remove(pagePath);
      final token = await _fetchFastCsrfToken(creds, skipCache: true);
      try {
        final res = await _sendRequest(
          creds: creds,
          method: 'POST',
          path: '/html/ssmp/reset/set.cgi?x=InternetGatewayDevice.X_HW_DEBUG.SMP.DM.ResetBoard&RequestFile=html/ssmp/reset/reset.asp',
          body: _encodeHuaweiForm(const {}, token),
          contentType: 'application/x-www-form-urlencoded',
          cookieHeader: _cookieHeader,
          refererPath: pagePath,
          retriesLeft: 0,
          forceCloseConnection: true,
        ).timeout(const Duration(seconds: 4));
        if (res.statusCode >= 400) {
          throw RouterException(
            RouterErrorCode.applyFailed,
            'Failed to reboot router (HTTP ${res.statusCode}).',
            statusCode: res.statusCode,
          );
        }
      } on RouterException catch (e) {
        // Router immediately drops socket / stops responding on ResetBoard.
        if (e.code != RouterErrorCode.unreachable) rethrow;
      } on TimeoutException {
        // Expected: router started rebooting before sending HTTP response.
      } on SocketException {
        // Expected: router closed socket as it began rebooting.
      } on HttpException {
        // Expected: router dropped connection mid-response.
      } finally {
        _cookieHeader = null;
        _lastActiveAt = null;
        _pageTokens.clear();
        _resetSharedClient();
      }
    });
  }

  Future<void> setFirewallMedium() => setFirewallEnabled(enabled: true);

  @override
  Future<void> applyAuditFix(AuditFixId fixId, RouterSnapshot current) async {
    switch (fixId) {
      case AuditFixId.wifiEncryption:
        await updateWifi(
          band: WifiBand.band24,
          current: current.band24,
          patch: const WifiPatch(
            authMode: '11i',
            encryptMode: 'AESEncryption',
          ),
        );
        await updateWifi(
          band: WifiBand.band5,
          current: current.band5,
          patch: const WifiPatch(
            authMode: '11i',
            encryptMode: 'AESEncryption',
          ),
        );
      case AuditFixId.channel5gNoDfs:
        await set5gChannelWithoutDfs();
      case AuditFixId.enableNtpCairo:
        await enableNtpCairo();
      case AuditFixId.firewallMedium:
        await setFirewallMedium();
    }
  }

  @override
  Future<void> setMacFilterEntry(String mac, {required bool block}) async {
    await _runExclusive(() async {
      final creds = await _ensureFreshSessionUnlocked();
      const pagePath = '/html/bbsp/wlanmacfilter/wlanmacfilter.asp';
      final normalizedMac = mac.toUpperCase();

      Future<({int statusCode, String body, List<String> rawSetCookies})> fetchPage({
        bool allowRelogin = true,
      }) async {
        // Reuse keep-alive socket instead of forceCloseConnection to avoid
        // TCP RST / Broken pipe drops on phones like Realme/ColorOS.
        final res = await _sendRequest(
          creds: creds,
          method: 'GET',
          path: pagePath,
          cookieHeader: _cookieHeader,
          retriesLeft: 2,
        );
        if (allowRelogin && _isSessionExpiredResponse(res.statusCode, res.body)) {
          await _logoutBestEffortUnlocked(creds);
          await _loginUnlocked(creds);
          return fetchPage(allowRelogin: false);
        }
        if (_isSessionExpiredResponse(res.statusCode, res.body)) {
          _cookieHeader = null;
          throw RouterException(
            RouterErrorCode.sessionExpired,
            'Router session expired. Please reconnect.',
            statusCode: 401,
            endpoint: pagePath,
            action: block ? 'blockMac' : 'unblockMac',
          );
        }
        return res;
      }

      if (block) {
        // 1. Inspect current mode; enable Blacklist (Policy=0) if not active yet.
        var pageRes = await fetchPage();
        final enableVal = extractJsVar(pageRes.body, 'enableFilter');
        final modeVal = extractJsVar(pageRes.body, 'Mode');
        if (enableVal != '1' || modeVal != '0') {
          var modeToken =
              extractOntToken(pageRes.body) ?? await _fetchFastCsrfToken(creds, skipCache: true);
          const modePath =
              '/html/bbsp/wlanmacfilter/set.cgi?x=InternetGatewayDevice.X_HW_Security&RequestFile=html/bbsp/wlanmacfilter/wlanmacfilter.asp';
          var modeRes = await _sendOneShotWrite(
            creds: creds,
            path: modePath,
            body: _encodeHuaweiForm(
              {
                'x.WlanMacFilterRight': '1',
                'x.WlanMacFilterPolicy': '0',
              },
              modeToken,
            ),
            refererPath: pagePath,
          );
          if (modeRes != null &&
              _isSessionExpiredResponse(modeRes.statusCode, modeRes.body)) {
            await _logoutBestEffortUnlocked(creds);
            await _loginUnlocked(creds);
            modeToken = await _fetchFastCsrfToken(creds, skipCache: true);
            modeRes = await _sendOneShotWrite(
              creds: creds,
              path: modePath,
              body: _encodeHuaweiForm(
                {
                  'x.WlanMacFilterRight': '1',
                  'x.WlanMacFilterPolicy': '0',
                },
                modeToken,
              ),
              refererPath: pagePath,
            );
          }
          if (modeRes != null) {
            _ensureSetSucceeded(
              modeRes,
              'Failed to enable MAC filter blacklist mode',
              endpoint: modePath,
              action: 'enableMacFilterBlacklist',
            );
          }
          await Future<void>.delayed(const Duration(milliseconds: 300));
          pageRes = await fetchPage();
        }

        // 2. Add MAC entry to both 2.4GHz (`SSID-1`) and 5GHz (`SSID-5`).
        // Verified live on HG8145V5: `SSID1` returns 403 ErrCode 0x1; `SSID-1` returns 200.
        String? nextToken = extractOntToken(pageRes.body);
        for (final ssidIndex in const [1, 5]) {
          final addReq = buildMacFilterAddRequest(
            mac: normalizedMac,
            ssidIndex: ssidIndex,
          );
          var token = nextToken ??
              await _fetchFastCsrfToken(creds, skipCache: true);
          nextToken = null;

          var res = await _sendOneShotWrite(
            creds: creds,
            path: addReq.path,
            body: addReq.encodeBody(token),
            refererPath: addReq.refererPath,
          );

          // If session expired, auto re-login once and retry the rejected POST once.
          if (res != null && _isSessionExpiredResponse(res.statusCode, res.body)) {
            await _logoutBestEffortUnlocked(creds);
            await _loginUnlocked(creds);
            token = await _fetchFastCsrfToken(creds, skipCache: true);
            res = await _sendOneShotWrite(
              creds: creds,
              path: addReq.path,
              body: addReq.encodeBody(token),
              refererPath: addReq.refererPath,
            );
          } else if (res != null && res.statusCode == 403) {
            // On 403, fetch a fresh token (never use cached token) and retry once.
            await Future<void>.delayed(const Duration(milliseconds: 250));
            token = await _fetchFastCsrfToken(creds, skipCache: true);
            res = await _sendOneShotWrite(
              creds: creds,
              path: addReq.path,
              body: addReq.encodeBody(token),
              refererPath: addReq.refererPath,
            );
          }

          if (res != null) {
            if (res.statusCode >= 400 && ssidIndex == 1) {
              throw RouterException(
                RouterErrorCode.applyFailed,
                'Failed to block MAC $normalizedMac (HTTP ${res.statusCode}).',
                statusCode: res.statusCode,
                endpoint: addReq.path,
                action: 'blockMac($normalizedMac, SSID-$ssidIndex)',
              );
            }
          }
          if (ssidIndex == 1) {
            await Future<void>.delayed(const Duration(milliseconds: 250));
          }
        }

        // 3. Verify entry actually appeared on the router.
        final verifyRes = await fetchPage();
        final addedDomains = extractMacFilterDomains(verifyRes.body, normalizedMac);
        if (addedDomains.isEmpty) {
          throw RouterException(
            RouterErrorCode.applyFailed,
            'Block command completed, but MAC $normalizedMac was not found in router filter list.',
            endpoint: pagePath,
            action: 'verifyBlockMac($normalizedMac)',
          );
        }
      } else {
        // Live HG8145V5 wlanmacfilter.asp deletes by exact instance domain path(s).
        final listRes = await fetchPage();
        var token = extractOntToken(listRes.body) ??
            await _fetchFastCsrfToken(creds, skipCache: true);
        final domains = extractMacFilterDomains(listRes.body, normalizedMac);
        if (domains.isEmpty) {
          _lastActiveAt = DateTime.now();
          return;
        }
        final params = <String, String>{
          for (final d in domains) d: '',
        };
        const delPath =
            '/html/bbsp/wlanmacfilter/del.cgi?RequestFile=html/bbsp/wlanmacfilter/wlanmacfilter.asp';
        var res = await _sendOneShotWrite(
          creds: creds,
          path: delPath,
          body: _encodeHuaweiForm(params, token),
          refererPath: pagePath,
        );

        if (res != null && _isSessionExpiredResponse(res.statusCode, res.body)) {
          await _logoutBestEffortUnlocked(creds);
          await _loginUnlocked(creds);
          token = await _fetchFastCsrfToken(creds, skipCache: true);
          res = await _sendOneShotWrite(
            creds: creds,
            path: delPath,
            body: _encodeHuaweiForm(params, token),
            refererPath: pagePath,
          );
        }

        if (res != null && res.statusCode >= 400) {
          throw RouterException(
            RouterErrorCode.applyFailed,
            'Failed to unblock MAC $normalizedMac (HTTP ${res.statusCode}).',
            statusCode: res.statusCode,
            endpoint: delPath,
            action: 'unblockMac($normalizedMac)',
          );
        }
      }
      _pageTokens.remove(pagePath);
      _lastActiveAt = DateTime.now();
    });
  }
}
