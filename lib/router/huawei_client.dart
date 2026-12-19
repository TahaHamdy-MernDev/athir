import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'router_errors.dart';
import 'router_models.dart';
import 'router_parsers.dart';

class HuaweiHg8145v5Client {
  HuaweiHg8145v5Client();

  RouterCredentials? _credentials;
  String? _cookieHeader;
  DateTime? _lastActiveAt;
  int _consecutiveAuthFailures = 0;

  // Persistent HttpClient scoped to one router host (avoids 8+ TLS handshakes per refresh).
  HttpClient? _sharedClient;
  String? _sharedClientHost;

  // Cached per-page CSRF tokens (`hwonttoken` / `onttoken`) extracted from .asp pages.
  final Map<String, String> _pageTokens = {};

  // Strict single-session queue (Huawei allows only 1 active admin session).
  Future<void> _queue = Future<void>.value();

  bool get isLoggedIn => _cookieHeader != null && _credentials != null;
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
        if (builder.isEmpty) {
          if (retriesLeft > 0) {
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
              retriesLeft: retriesLeft - 1,
              forceCloseConnection: true,
            );
          }
          throw RouterException(
            RouterErrorCode.unreachable,
            'Connection closed by router on $path: ${e.message}',
          );
        }
      }

      final text = const Utf8Decoder(allowMalformed: true).convert(builder.takeBytes());
      return (statusCode: res.statusCode, body: text, rawSetCookies: rawSetCookies);
    } on RouterException {
      rethrow;
    } on SocketException catch (e) {
      if (retriesLeft > 0) {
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
          retriesLeft: retriesLeft - 1,
          forceCloseConnection: true,
        );
      }
      throw RouterException(
        RouterErrorCode.unreachable,
        'Cannot reach router at ${creds.normalizedHost}: ${e.message}',
      );
    } on TimeoutException {
      _resetSharedClient();
      throw RouterException(
        RouterErrorCode.unreachable,
        'Router request timed out (${creds.normalizedHost}$path)',
      );
    } on HandshakeException catch (e) {
      _resetSharedClient();
      throw RouterException(
        RouterErrorCode.unreachable,
        'TLS handshake failed: ${e.message}',
      );
    } on HttpException catch (e) {
      if (retriesLeft > 0) {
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
          retriesLeft: retriesLeft - 1,
          forceCloseConnection: true,
        );
      }
      throw RouterException(
        RouterErrorCode.unreachable,
        'HTTP error on $path: ${e.message}',
      );
    }
  }

  Future<String> _fetchRandToken(RouterCredentials creds) async {
    final res = await _sendRequest(
      creds: creds,
      method: 'POST',
      path: '/asp/GetRandCount.asp',
      contentType: 'application/x-www-form-urlencoded',
      cookieHeader: _cookieHeader,
    );
    final token = cleanHuaweiToken(res.body);
    if (token.isEmpty) {
      throw const RouterException(
        RouterErrorCode.unreachable,
        'Router returned an empty auth token.',
      );
    }
    return token;
  }

  /// Obtains the page-scoped `hwonttoken` CSRF token required by Huawei `set.cgi`.
  Future<String> _getCsrfToken(RouterCredentials creds, String pagePath) async {
    // Always consume cached token once (Huawei invalidates token after a POST).
    final cached = _pageTokens.remove(pagePath);
    if (cached != null && cached.isNotEmpty) {
      return cached;
    }

    final res = await _sendRequest(
      creds: creds,
      method: 'GET',
      path: pagePath,
      cookieHeader: _cookieHeader,
      forceCloseConnection: true,
    );
    final pageToken = extractOntToken(res.body);
    if (pageToken != null && pageToken.isNotEmpty) {
      return pageToken;
    }

    return _fetchRandToken(creds);
  }

  /// Authenticates against Huawei HG8145V5 with lockout safety.
  Future<void> login(
    RouterCredentials creds, {
    bool forceOverrideLockoutGuard = false,
  }) async {
    if (_consecutiveAuthFailures >= 2 && !forceOverrideLockoutGuard) {
      throw const RouterException(
        RouterErrorCode.lockoutGuard,
        '2 failed login attempts detected. Check credentials carefully to avoid Huawei 3-attempt lockout.',
      );
    }

    return _runExclusive(() async {
      _credentials = creds;
      _pageTokens.clear();
      final token = await _fetchRandToken(creds);
      final encodedPassword = base64Encode(utf8.encode(creds.password));

      final formBody = Uri(
        queryParameters: {
          'UserName': creds.username,
          'PassWord': encodedPassword,
          'Language': 'english',
          'x.X_HW_Token': token,
        },
      ).query;

      final res = await _sendRequest(
        creds: creds,
        method: 'POST',
        path: '/login.cgi',
        body: formBody,
        contentType: 'application/x-www-form-urlencoded',
        cookieHeader: 'Cookie=body:Language:english:id=-1;path=/',
      );

      if (res.body.contains('frame001') ||
          res.body.toLowerCase().contains('already logged in')) {
        throw const RouterException(
          RouterErrorCode.sessionBusy,
          'Another admin session is active on the router.',
          statusCode: 409,
        );
      }

      if (res.statusCode >= 400 ||
          res.body.contains('frame004') ||
          res.body.contains('Password error') ||
          res.body.contains('errloginlockNum')) {
        _consecutiveAuthFailures += 1;
        _cookieHeader = null;
        throw const RouterException(
          RouterErrorCode.authFailed,
          'Invalid router username or password.',
          statusCode: 401,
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
    });
  }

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
    final creds = _credentials;
    if (creds == null) {
      throw const RouterException(
        RouterErrorCode.sessionExpired,
        'Not authenticated.',
      );
    }

    if (_cookieHeader == null ||
        _lastActiveAt == null ||
        DateTime.now().difference(_lastActiveAt!) > const Duration(minutes: 4)) {
      await login(creds);
    }

    return _runExclusive(() async {
      final res = await _sendRequest(
        creds: creds,
        method: 'GET',
        path: path,
        cookieHeader: _cookieHeader,
      );

      if (res.statusCode == 302 ||
          res.body.contains('login.cgi') ||
          res.body.contains('GetRandCnt')) {
        _cookieHeader = null;
        throw const RouterException(
          RouterErrorCode.sessionExpired,
          'Router session expired. Please reconnect.',
          statusCode: 401,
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

  Future<String> _fastSafeGet(String path) async {
    final creds = _credentials;
    final cookie = _cookieHeader;
    if (creds == null || cookie == null) return '';
    try {
      final res = await _sendRequest(
        creds: creds,
        method: 'GET',
        path: path,
        cookieHeader: cookie,
        retriesLeft: 1,
      );
      if (res.statusCode == 302 ||
          res.body.contains('login.cgi') ||
          res.body.contains('GetRandCnt')) {
        return '';
      }
      final token = extractOntToken(res.body);
      if (token != null && token.isNotEmpty) {
        _pageTokens[path] = token;
      }
      _lastActiveAt = DateTime.now();
      return res.body;
    } catch (_) {
      return '';
    }
  }

  Future<RouterSnapshot> fetchSnapshot() async {
    // 1. Verify active session with primary WLAN config GET.
    final wlanHtml = await _authenticatedGet('/html/amp/wlanbasic/WlanBasic.asp?2G');
    final wlan = parseWlanConfig(wlanHtml);

    // 2. Fetch remaining pages sequentially over the single keep-alive TLS socket.
    // Huawei HG8145V5's embedded server stalls/resets under parallel TLS handshakes.
    final adv5Html = await _fastSafeGet('/html/amp/wlanadv/wlanadvance_com_api.asp');
    final opticHtml = await _fastSafeGet('/html/amp/opticinfo/opticinfo.asp');
    final deviceHtml = await _fastSafeGet('/html/ssmp/deviceinfo/deviceinfo.asp');
    final firewallHtml = await _fastSafeGet('/html/bbsp/firewalllevel/firewalllevel.asp');
    final sntpHtml = await _fastSafeGet('/html/ssmp/sntp/sntp_tedata.asp');
    final devicesHtml = await _fastSafeGet('/html/bbsp/common/GetLanUserDevInfo.asp');
    final macFilterHtml = await _fastSafeGet('/html/bbsp/wlanmacfilter/wlanmacfilter.asp');

    final adv5 = parseWlan5gAdvanced(adv5Html, wlanBasicHtml: wlanHtml);

    return RouterSnapshot(
      fetchedAt: DateTime.now(),
      optical: parseOpticalHealth(opticHtml),
      vitals: parseDeviceVitals(deviceHtml),
      band24: wlan.band24,
      band5: wlan.band5.copyWith(
        channel: adv5.channel,
        autoChannelWithoutDfs: adv5.withoutDfs,
      ),
      security: parseSecurityAndTime(
        firewallHtml: firewallHtml,
        sntpHtml: sntpHtml,
      ),
      devices: parseDeviceList(devicesHtml),
      macFilter: parseMacFilter(macFilterHtml),
    );
  }

  String _encodeHuaweiForm(Map<String, String> fields, String token) {
    final parts = <String>[];
    for (final entry in fields.entries) {
      parts.add(
        '${Uri.encodeQueryComponent(entry.key)}=${Uri.encodeQueryComponent(entry.value)}',
      );
    }
    // Huawei's C CGI parser expects x.X_HW_Token as the final parameter.
    parts.add('x.X_HW_Token=${Uri.encodeQueryComponent(token)}');
    return parts.join('&');
  }

  void _ensureSetSucceeded(
    ({int statusCode, String body, List<String> rawSetCookies}) res,
    String actionLabel,
  ) {
    if (res.statusCode >= 400) {
      throw RouterException(
        RouterErrorCode.applyFailed,
        '$actionLabel (HTTP ${res.statusCode}).',
        statusCode: res.statusCode,
      );
    }
    if (res.body.contains('login.cgi') || res.body.contains('GetRandCnt')) {
      _cookieHeader = null;
      throw const RouterException(
        RouterErrorCode.sessionExpired,
        'Router session expired. Please reconnect.',
        statusCode: 401,
      );
    }
    final errMatch = RegExp(r'ErrCode\s*=\s*["\x27]?([0-9a-zA-Z_-]+)')
        .firstMatch(res.body);
    if (errMatch != null && errMatch.group(1) != '0') {
      throw RouterException(
        RouterErrorCode.applyFailed,
        '$actionLabel (Router ErrCode ${errMatch.group(1)}).',
      );
    }
  }

  /// Fetches ONLY connected devices (`GetLanUserDevInfo.asp`, ~8 KB — ~40x faster than full snapshot).
  Future<List<ConnectedDevice>> fetchDevicesOnly() async {
    final html = await _authenticatedGet('/html/bbsp/common/GetLanUserDevInfo.asp');
    return parseDeviceList(html);
  }

  /// Fetches ONLY router vitals, firewall, and NTP (~114 KB instead of ~560 KB).
  Future<({DeviceVitals vitals, SystemSecurityState security})> fetchSettingsOnly() async {
    final deviceHtml = await _authenticatedGet('/html/ssmp/deviceinfo/deviceinfo.asp');
    final firewallHtml = await _fastSafeGet('/html/bbsp/firewalllevel/firewalllevel.asp');
    final sntpHtml = await _fastSafeGet('/html/ssmp/sntp/sntp_tedata.asp');
    return (
      vitals: parseDeviceVitals(deviceHtml),
      security: parseSecurityAndTime(
        firewallHtml: firewallHtml,
        sntpHtml: sntpHtml,
      ),
    );
  }

  Future<void> updateWifi({
    required WifiBand band,
    required WifiPatch patch,
    required WifiBandConfig current,
  }) async {
    final creds = _credentials;
    if (creds == null) {
      throw const RouterException(
        RouterErrorCode.sessionExpired,
        'Not authenticated.',
      );
    }

    await _runExclusive(() async {
      final pagePath = band == WifiBand.band5
          ? '/html/amp/wlanbasic/WlanBasic.asp?5G'
          : '/html/amp/wlanbasic/WlanBasic.asp?2G';
      // Reuse cached hwonttoken from WlanBasic (2G and 5G return identical 302 KB pages).
      final cached2g = _pageTokens.remove('/html/amp/wlanbasic/WlanBasic.asp?2G');
      final cached5g = _pageTokens.remove('/html/amp/wlanbasic/WlanBasic.asp?5G');
      final token = cached5g ?? cached2g ?? await _getCsrfToken(creds, pagePath);
      final ssidIndex = band == WifiBand.band5 ? 5 : 1;
      final wlanDomain =
          'InternetGatewayDevice.LANDevice.1.WLANConfiguration.$ssidIndex';

      final fields = <String, String>{
        'y.Enable': '1',
        'y.SSID': patch.ssid ?? current.ssid,
        'y.SSIDAdvertisementEnabled':
            (patch.broadcastEnabled ?? current.broadcastEnabled) ? '1' : '0',
        'y.WMMEnable': '1',
        'y.X_HW_AssociateNum':
            '${patch.maxAssociatedDevices ?? current.maxAssociatedDevices}',
        'y.IsolationEnable': (patch.isolation ?? current.isolation) ? '1' : '0',
      };

      if (patch.authMode != null || patch.encryptMode != null || patch.wpaKey != null) {
        final rawAuth = patch.authMode ?? current.authMode;
        final beaconType = rawAuth == 'WPA2-PSK' || rawAuth == '11i'
            ? '11i'
            : rawAuth;
        fields['y.BeaconType'] = beaconType;
        fields['y.IEEE11iAuthenticationMode'] = 'PSKAuthentication';
        fields['y.IEEE11iEncryptionModes'] =
            patch.encryptMode ?? 'AESEncryption';
      }

      final hasKeyChange = patch.wpaKey != null && patch.wpaKey!.isNotEmpty;
      if (hasKeyChange) {
        fields['k.PreSharedKey'] = patch.wpaKey!;
      }

      final path = hasKeyChange
          ? '/html/amp/wlanbasic/set.cgi?y=$wlanDomain&k=$wlanDomain.PreSharedKey.1&RequestFile=html/amp/wlanbasic/WlanBasic.asp'
          : '/html/amp/wlanbasic/set.cgi?y=$wlanDomain&RequestFile=html/amp/wlanbasic/WlanBasic.asp';

      final res = await _sendRequest(
        creds: creds,
        method: 'POST',
        path: path,
        body: _encodeHuaweiForm(fields, token),
        contentType: 'application/x-www-form-urlencoded',
        cookieHeader: _cookieHeader,
        refererPath: pagePath,
        forceCloseConnection: true,
      );

      _ensureSetSucceeded(res, 'Failed to save Wi-Fi settings');
      _lastActiveAt = DateTime.now();
    });
  }

  Future<void> set5gChannelWithoutDfs() async {
    final creds = _credentials;
    if (creds == null) {
      throw const RouterException(RouterErrorCode.sessionExpired, 'Not authenticated.');
    }

    await _runExclusive(() async {
      const pagePath = '/html/amp/wlanadv/WlanAdvance.asp?5G';
      // Reuse cached token from wlanadvance_com_api.asp if available.
      final token = _pageTokens.remove(pagePath) ??
          _pageTokens.remove('/html/amp/wlanadv/wlanadvance_com_api.asp') ??
          await _getCsrfToken(creds, pagePath);
      const wlanDomain = 'InternetGatewayDevice.LANDevice.1.WLANConfiguration.5';
      final fields = <String, String>{
        'y.Channel': '0',
        'y.AutoChannelEnable': '1',
        'y.X_HW_AutoChannelScope': '36,40,44,48',
      };

      final res = await _sendRequest(
        creds: creds,
        method: 'POST',
        path: '/html/amp/wlanadv/set.cgi?y=$wlanDomain&RequestFile=html/amp/wlanadv/WlanAdvance.asp',
        body: _encodeHuaweiForm(fields, token),
        contentType: 'application/x-www-form-urlencoded',
        cookieHeader: _cookieHeader,
        refererPath: pagePath,
        forceCloseConnection: true,
      );

      _ensureSetSucceeded(res, 'Failed to update 5GHz DFS channel setting');
      _lastActiveAt = DateTime.now();
    });
  }

  Future<void> setNtpEnabled({required bool enabled}) async {
    final creds = _credentials;
    if (creds == null) {
      throw const RouterException(RouterErrorCode.sessionExpired, 'Not authenticated.');
    }

    await _runExclusive(() async {
      const pagePath = '/html/ssmp/sntp/sntp_tedata.asp';
      final token = await _getCsrfToken(creds, pagePath);
      final fields = <String, String>{
        'x.Enable': enabled ? '1' : '0',
        if (enabled) ...{
          'x.NTPServer1': 'clock.fmt.he.net',
          'x.NTPServer2': 'clock.nyc.he.net',
          'x.LocalTimeZoneName': 'Cairo',
          'x.X_HW_SynInterval': '86400',
        },
      };

      final res = await _sendRequest(
        creds: creds,
        method: 'POST',
        path: '/html/ssmp/sntp/set.cgi?x=InternetGatewayDevice.Time&RequestFile=html/ssmp/sntp/sntp_tedata.asp',
        body: _encodeHuaweiForm(fields, token),
        contentType: 'application/x-www-form-urlencoded',
        cookieHeader: _cookieHeader,
        refererPath: pagePath,
        forceCloseConnection: true,
      );

      _ensureSetSucceeded(res, 'Failed to update NTP time sync');
      _lastActiveAt = DateTime.now();
    });
  }

  Future<void> enableNtpCairo() => setNtpEnabled(enabled: true);

  Future<void> setFirewallEnabled({required bool enabled}) async {
    final creds = _credentials;
    if (creds == null) {
      throw const RouterException(RouterErrorCode.sessionExpired, 'Not authenticated.');
    }

    await _runExclusive(() async {
      const pagePath = '/html/bbsp/firewalllevel/firewalllevel.asp';
      final token = await _getCsrfToken(creds, pagePath);
      final fields = <String, String>{
        'x.X_HW_FirewallLevel': enabled ? 'Medium' : 'Disable',
      };

      final res = await _sendRequest(
        creds: creds,
        method: 'POST',
        path: '/html/bbsp/firewalllevel/set.cgi?x=InternetGatewayDevice.X_HW_Security&RequestFile=html/bbsp/firewalllevel/firewalllevel.asp',
        body: _encodeHuaweiForm(fields, token),
        contentType: 'application/x-www-form-urlencoded',
        cookieHeader: _cookieHeader,
        refererPath: pagePath,
        forceCloseConnection: true,
      );

      _ensureSetSucceeded(res, 'Failed to update Firewall level');
      _lastActiveAt = DateTime.now();
    });
  }

  Future<void> rebootRouter() async {
    final creds = _credentials;
    if (creds == null) {
      throw const RouterException(RouterErrorCode.sessionExpired, 'Not authenticated.');
    }

    await _runExclusive(() async {
      const pagePath = '/html/ssmp/reset/reset.asp';
      _pageTokens.remove(pagePath);
      final token = await _getCsrfToken(creds, pagePath);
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

  Future<void> setMacFilterEntry(String mac, {required bool block}) async {
    final creds = _credentials;
    if (creds == null) {
      throw const RouterException(RouterErrorCode.sessionExpired, 'Not authenticated.');
    }

    await _runExclusive(() async {
      const pagePath = '/html/bbsp/wlanmacfilter/wlanmacfilter.asp';
      final normalizedMac = mac.toUpperCase();

      if (block) {
        // 1. Inspect current mode so we only call set.cgi when Blacklist isn't active yet.
        var pageRes = await _sendRequest(
          creds: creds,
          method: 'GET',
          path: pagePath,
          cookieHeader: _cookieHeader,
          forceCloseConnection: true,
        );
        final enableVal = extractJsVar(pageRes.body, 'enableFilter');
        final modeVal = extractJsVar(pageRes.body, 'Mode');
        if (enableVal != '1' || modeVal != '0') {
          final modeToken =
              extractOntToken(pageRes.body) ?? await _fetchRandToken(creds);
          await _sendRequest(
            creds: creds,
            method: 'POST',
            path: '/html/bbsp/wlanmacfilter/set.cgi?x=InternetGatewayDevice.X_HW_Security&RequestFile=html/bbsp/wlanmacfilter/wlanmacfilter.asp',
            body: _encodeHuaweiForm(
              {
                'x.WlanMacFilterRight': '1',
                'x.WlanMacFilterPolicy': '0',
              },
              modeToken,
            ),
            contentType: 'application/x-www-form-urlencoded',
            cookieHeader: _cookieHeader,
            refererPath: pagePath,
            forceCloseConnection: true,
          );
          await Future<void>.delayed(const Duration(milliseconds: 300));
          pageRes = await _sendRequest(
            creds: creds,
            method: 'GET',
            path: pagePath,
            cookieHeader: _cookieHeader,
            forceCloseConnection: true,
          );
        }

        // 2. Add MAC entry to both 2.4GHz (SSID1) and 5GHz (SSID5) with fresh token per POST.
        String? nextToken = extractOntToken(pageRes.body);
        for (final ssidName in const ['SSID1', 'SSID5']) {
          var token = nextToken ?? await _getCsrfToken(creds, pagePath);
          nextToken = null;
          var res = await _sendRequest(
            creds: creds,
            method: 'POST',
            path: '/html/bbsp/wlanmacfilter/add.cgi?x=InternetGatewayDevice.X_HW_Security.WLANMacFilter&RequestFile=html/bbsp/wlanmacfilter/wlanmacfilter.asp',
            body: _encodeHuaweiForm(
              {
                'x.SourceMACAddress': normalizedMac,
                'x.SSIDName': ssidName,
                'x.DeviceName': '',
                'x.Enable': '1',
              },
              token,
            ),
            contentType: 'application/x-www-form-urlencoded',
            cookieHeader: _cookieHeader,
            refererPath: pagePath,
            forceCloseConnection: true,
          );
          // Retry once on HTTP 403 with a freshly fetched CSRF token.
          if (res.statusCode == 403) {
            await Future<void>.delayed(const Duration(milliseconds: 250));
            token = await _getCsrfToken(creds, pagePath);
            res = await _sendRequest(
              creds: creds,
              method: 'POST',
              path: '/html/bbsp/wlanmacfilter/add.cgi?x=InternetGatewayDevice.X_HW_Security.WLANMacFilter&RequestFile=html/bbsp/wlanmacfilter/wlanmacfilter.asp',
              body: _encodeHuaweiForm(
                {
                  'x.SourceMACAddress': normalizedMac,
                  'x.SSIDName': ssidName,
                  'x.DeviceName': '',
                  'x.Enable': '1',
                },
                token,
              ),
              contentType: 'application/x-www-form-urlencoded',
              cookieHeader: _cookieHeader,
              refererPath: pagePath,
              forceCloseConnection: true,
            );
          }
          if (res.statusCode >= 400 && ssidName == 'SSID1') {
            throw RouterException(
              RouterErrorCode.applyFailed,
              'Failed to block MAC $normalizedMac (HTTP ${res.statusCode}).',
              statusCode: res.statusCode,
            );
          }
          if (ssidName == 'SSID1') {
            await Future<void>.delayed(const Duration(milliseconds: 250));
          }
        }
      } else {
        // Live HG8145V5 wlanmacfilter.asp deletes by exact instance domain path(s).
        final listRes = await _sendRequest(
          creds: creds,
          method: 'GET',
          path: pagePath,
          cookieHeader: _cookieHeader,
        );
        final token = extractOntToken(listRes.body) ??
            await _fetchRandToken(creds);
        final domains = extractMacFilterDomains(listRes.body, normalizedMac);
        if (domains.isEmpty) {
          _lastActiveAt = DateTime.now();
          return;
        }
        final params = <String, String>{
          for (final d in domains) d: '',
        };
        final res = await _sendRequest(
          creds: creds,
          method: 'POST',
          path: '/html/bbsp/wlanmacfilter/del.cgi?RequestFile=html/bbsp/wlanmacfilter/wlanmacfilter.asp',
          body: _encodeHuaweiForm(params, token),
          contentType: 'application/x-www-form-urlencoded',
          cookieHeader: _cookieHeader,
          refererPath: pagePath,
          forceCloseConnection: true,
        );

        if (res.statusCode >= 400) {
          throw RouterException(
            RouterErrorCode.applyFailed,
            'Failed to unblock MAC $normalizedMac (HTTP ${res.statusCode}).',
            statusCode: res.statusCode,
          );
        }
      }
      _lastActiveAt = DateTime.now();
    });
  }
}
