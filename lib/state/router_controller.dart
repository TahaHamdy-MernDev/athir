import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_strings.dart';
import '../core/theme/app_theme.dart';
import '../core/services/device_network_service.dart';
import '../core/storage/credentials_store.dart';
import '../core/storage/device_meta_store.dart';
import '../router/huawei_client.dart';
import '../router/router_audit.dart';
import '../router/router_driver.dart';
import '../router/router_errors.dart';
import '../router/router_models.dart';

class RouterController extends ChangeNotifier {
  RouterController({
    RouterDriver? driver,
    HuaweiHg8145v5Client? client,
    CredentialsStore? store,
    DeviceMetaStore? metaStore,
    DeviceNetworkService? networkService,
  })  : _client = driver ?? client ?? HuaweiHg8145v5Client(),
        _store = store ?? CredentialsStore(),
        _metaStore = metaStore ?? DeviceMetaStore(),
        _networkService = networkService ?? DeviceNetworkService();

  final RouterDriver _client;
  final CredentialsStore _store;
  final DeviceMetaStore _metaStore;
  final DeviceNetworkService _networkService;

  Locale _locale = const Locale('ar');
  ThemeMode _themeMode = ThemeMode.dark;
  bool _isInitialized = false;
  bool _isBusy = false;
  bool _rememberCredentials = true;
  bool _biometricAvailable = false;
  bool _gatewayAutoDetected = false;
  String? _detectedGatewayIp;
  RouterCredentials? _savedCredentials;
  RouterSnapshot? _snapshot;
  String? _errorMessage;
  RouterErrorCode? _errorCode;
  RouterException? _lastError;
  Timer? _wanPollTimer;
  bool _wanPollInFlight = false;
  WanTrafficStats? _prevWanSample;
  double _liveWanDownMbps = 0;
  double _liveWanUpMbps = 0;

  Locale get locale => _locale;
  ThemeMode get themeMode => _themeMode;
  bool get isDark => _themeMode != ThemeMode.light;
  bool get isInitialized => _isInitialized;
  bool get isBusy => _isBusy;
  bool get isConnected => _client.isLoggedIn && _snapshot != null;
  bool get rememberCredentials => _rememberCredentials;
  bool get biometricAvailable => _biometricAvailable;
  bool get gatewayAutoDetected => _gatewayAutoDetected;
  String? get detectedGatewayIp => _detectedGatewayIp;
  RouterCredentials? get savedCredentials => _savedCredentials;
  RouterSnapshot? get snapshot => _snapshot;
  String? get errorMessage => _errorMessage;
  RouterErrorCode? get errorCode => _errorCode;
  RouterException? get lastError => _lastError;
  DeviceMetaStore get metaStore => _metaStore;
  int get consecutiveAuthFailures => _client.consecutiveAuthFailures;
  RouterProfile get routerProfile =>
      resolveRouterProfile(_snapshot?.vitals.model);
  double get liveWanDownMbps => _liveWanDownMbps;
  double get liveWanUpMbps => _liveWanUpMbps;
  bool get isLiveWanMonitoring => _wanPollTimer != null;

  DeviceWifiStats? wifiStatsForDevice(String mac) =>
      _snapshot?.deviceWifiStats[mac.toUpperCase()];

  void startLiveWanMonitor() {
    if (_wanPollTimer != null) return;
    _prevWanSample = _snapshot?.wanStats;
    _wanPollTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _pollWanOnce(),
    );
    notifyListeners();
    // Trigger an immediate first poll so the baseline refreshes right away.
    unawaited(_pollWanOnce());
  }

  void stopLiveWanMonitor() {
    _wanPollTimer?.cancel();
    _wanPollTimer = null;
    _wanPollInFlight = false;
    notifyListeners();
  }

  Future<void> _pollWanOnce() async {
    if (_wanPollInFlight || _isBusy || !isConnected) return;
    _wanPollInFlight = true;
    try {
      final sample = await _client.fetchWanTrafficStats();
      if (sample == null) return;
      final prev = _prevWanSample;
      if (prev != null) {
        final dtSec =
            sample.fetchedAt.difference(prev.fetchedAt).inMilliseconds / 1000.0;
        if (dtSec > 0.2) {
          final dRx = sample.rxBytes - prev.rxBytes;
          final dTx = sample.txBytes - prev.txBytes;
          if (dRx >= 0) {
            _liveWanDownMbps = (dRx * 8.0) / (dtSec * 1000000.0);
          }
          if (dTx >= 0) {
            _liveWanUpMbps = (dTx * 8.0) / (dtSec * 1000000.0);
          }
        }
      }
      _prevWanSample = sample;
      final cur = _snapshot;
      if (cur != null) {
        _snapshot = cur.copyWith(wanStats: sample);
      }
      notifyListeners();
    } catch (_) {
      // Best-effort live monitor; ignore transient poll errors.
    } finally {
      _wanPollInFlight = false;
    }
  }

  Future<bool> apply2gBandwidthSaver({
    required String standard,
    required int transmitPower,
  }) async {
    final current = _snapshot;
    if (current == null) return false;
    _isBusy = true;
    _errorMessage = null;
    _lastError = null;
    notifyListeners();

    try {
      await _client.set2gBandwidthSaver(
        standard: standard,
        transmitPower: transmitPower,
      );
      _snapshot = current.copyWith(
        fetchedAt: DateTime.now(),
        band24: current.band24.copyWith(
          standard: standard,
          transmitPower: transmitPower,
        ),
      );
      return true;
    } on RouterException catch (e) {
      _recordError(e, action: 'apply2gBandwidthSaver');
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  List<AuditCheckItem> get auditItems =>
      _snapshot == null ? const [] : buildRouterAudit(_snapshot!);

  int get securityScore => computeSecurityScore(auditItems);

  List<AuditCheckItem> get pendingAuditItems =>
      auditItems.where((i) => !i.passed).toList();

  List<ConnectedDevice> get activeDevices =>
      (_snapshot?.devices ?? const []).where((d) => d.active).toList();

  List<ConnectedDevice> get newDevices =>
      activeDevices.where((d) => _metaStore.isNewDevice(d.mac)).toList();

  String displayNameForDevice(ConnectedDevice device) {
    final custom = _metaStore.getCustomName(device.mac);
    if (custom != null && custom.isNotEmpty) return custom;
    final host = device.hostname.trim();
    if (host.isNotEmpty && host != '--') return host;
    return AthirStrings.tr('جهاز غير معروف', 'Unknown device');
  }

  String displayNameForHistory(DeviceHistoryEntry entry) {
    final custom = _metaStore.getCustomName(entry.mac);
    if (custom != null && custom.isNotEmpty) return custom;
    final host = entry.lastHostname.trim();
    if (host.isNotEmpty && host != '--') return host;
    return AthirStrings.tr('جهاز غير معروف', 'Unknown device');
  }

  String displayNameForBlockedMac(String mac) {
    final custom = _metaStore.getCustomName(mac);
    if (custom != null && custom.isNotEmpty) return custom;
    final meta = _metaStore.getBlockedMeta(mac);
    if (meta?.savedName != null && meta!.savedName!.isNotEmpty) {
      return meta.savedName!;
    }
    return AthirStrings.tr('جهاز غير معروف', 'Unknown device');
  }

  Future<void> init() async {
    final code = await _store.loadLocaleCode();
    _locale = Locale(code == 'en' ? 'en' : 'ar');
    AthirStrings.isEn = _locale.languageCode == 'en';

    final themeCode = await _store.loadThemeModeCode();
    _themeMode = themeCode == 'light' ? ThemeMode.light : ThemeMode.dark;
    AthirColors.isDark = _themeMode != ThemeMode.light;

    await _metaStore.load();
    final loaded = await _store.loadCredentials();
    _savedCredentials = loaded.creds;
    _rememberCredentials = loaded.remember;

    _biometricAvailable = await _networkService.isBiometricAvailable();
    final detected = await _networkService.detectGatewayIp();
    if (detected != null) {
      _detectedGatewayIp = detected;
      _gatewayAutoDetected = true;
    }

    _isInitialized = true;
    notifyListeners();
  }

  Future<void> setLocale(Locale next) async {
    if (_locale.languageCode == next.languageCode) return;
    _locale = next;
    AthirStrings.isEn = next.languageCode == 'en';
    await _store.saveLocaleCode(next.languageCode);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    AthirColors.isDark = mode != ThemeMode.light;
    await _store.saveThemeModeCode(mode == ThemeMode.light ? 'light' : 'dark');
    notifyListeners();
  }

  Future<bool> rebootRouter() async {
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _client.rebootRouter();
      _snapshot = null;
      return true;
    } on RouterException catch (e) {
      _recordError(e, action: 'rebootRouter');
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> clearDeviceHistory() async {
    await _metaStore.clearHistory();
    notifyListeners();
  }

  Future<bool> authenticateWithBiometrics() {
    return _networkService.authenticateForCredentials();
  }

  void _recordError(RouterException e, {String? action}) {
    final enriched = action != null ? e.withContext(action: action) : e;
    _lastError = enriched;
    _errorCode = enriched.code;
    _errorMessage = enriched.message;
  }

  void clearError() {
    _errorMessage = null;
    _errorCode = null;
    _lastError = null;
    notifyListeners();
  }

  Future<bool> connect(
    RouterCredentials creds, {
    required bool remember,
    bool forceOverrideLockoutGuard = false,
  }) async {
    _isBusy = true;
    _errorMessage = null;
    _errorCode = null;
    notifyListeners();

    try {
      await _client.login(
        creds,
        forceOverrideLockoutGuard: forceOverrideLockoutGuard,
      );
      _snapshot = await _client.fetchSnapshot();
      await _metaStore.observeDevices(
        _snapshot!.devices.where((d) => d.active),
      );
      _savedCredentials = creds;
      _rememberCredentials = remember;
      await _store.saveCredentials(creds, remember: remember);
      return true;
    } on RouterException catch (e) {
      _errorCode = e.code;
      _errorMessage = e.message;
      return false;
    } catch (e) {
      _errorCode = RouterErrorCode.unreachable;
      _errorMessage = e.toString();
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> refresh() async {
    if (!_client.isLoggedIn) return;
    _isBusy = true;
    _errorMessage = null;
    _errorCode = null;
    _lastError = null;
    notifyListeners();

    try {
      _snapshot = await _client.fetchSnapshot(previous: _snapshot);
      await _metaStore.observeDevices(
        _snapshot!.devices.where((d) => d.active),
      );
    } on RouterException catch (e) {
      _recordError(e, action: 'refresh');
      if (e.code == RouterErrorCode.sessionExpired) {
        _snapshot = null;
      }
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  /// Fast targeted refresh for Devices tab (~8 KB instead of ~560 KB).
  Future<void> refreshDevices() async {
    final current = _snapshot;
    if (!_client.isLoggedIn || current == null) return;
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final devices = await _client.fetchDevicesOnly();
      final nextStale = Set<String>.from(current.staleSections)..remove('devices');
      _snapshot = current.copyWith(
        fetchedAt: DateTime.now(),
        devices: devices,
        staleSections: nextStale,
      );
      await _metaStore.observeDevices(devices.where((d) => d.active));
    } on RouterException catch (e) {
      _recordError(e, action: 'refreshDevices');
      final nextStale = Set<String>.from(current.staleSections)..add('devices');
      _snapshot = current.copyWith(staleSections: nextStale);
      if (e.code == RouterErrorCode.sessionExpired) _snapshot = null;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  /// Fast targeted refresh for Settings tab (~114 KB instead of ~560 KB).
  Future<void> refreshSettings() async {
    final current = _snapshot;
    if (!_client.isLoggedIn || current == null) return;
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final res = await _client.fetchSettingsOnly(
        previousSecurity: current.security,
      );
      final nextStale = Set<String>.from(current.staleSections);
      if (res.securityStale) {
        nextStale.add('security');
      } else {
        nextStale.remove('security');
      }
      _snapshot = current.copyWith(
        fetchedAt: DateTime.now(),
        vitals: res.vitals,
        security: res.security,
        staleSections: nextStale,
      );
    } on RouterException catch (e) {
      _recordError(e, action: 'refreshSettings');
      if (e.code == RouterErrorCode.sessionExpired) _snapshot = null;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  /// Applies a list of audit fixes sequentially, invoking [onProgress] on every step.
  Future<({bool success, int beforeScore, int afterScore, List<AuditFixId> applied})>
      applyFixesWithProgress(
    List<AuditFixId> fixIds, {
    required void Function(List<AuditFixStep> steps) onProgress,
    required String Function(AuditFixId id) labelForFix,
  }) async {
    final current = _snapshot;
    if (current == null || fixIds.isEmpty) {
      return (
        success: false,
        beforeScore: securityScore,
        afterScore: securityScore,
        applied: const <AuditFixId>[],
      );
    }

    final beforeScore = securityScore;
    final steps = <AuditFixStep>[
      for (final id in fixIds)
        AuditFixStep(
          id: id,
          label: labelForFix(id),
          status: FixStepStatus.waiting,
        ),
      AuditFixStep(
        id: null,
        label: AthirStrings.tr('حفظ إعدادات الراوتر', 'Saving router settings'),
        status: FixStepStatus.waiting,
      ),
    ];

    _isBusy = true;
    _errorMessage = null;
    notifyListeners();
    onProgress(List.unmodifiable(steps));

    final applied = <AuditFixId>[];
    var latest = current;

    try {
      for (var i = 0; i < fixIds.length; i++) {
        steps[i] = steps[i].copyWith(status: FixStepStatus.running);
        onProgress(List.unmodifiable(steps));

        await _client.applyAuditFix(fixIds[i], latest);
        applied.add(fixIds[i]);

        steps[i] = steps[i].copyWith(status: FixStepStatus.done);
        onProgress(List.unmodifiable(steps));
      }

      // Final step: refresh snapshot (with brief retry if Wi-Fi radio restarted)
      final lastIdx = steps.length - 1;
      steps[lastIdx] = steps[lastIdx].copyWith(status: FixStepStatus.running);
      onProgress(List.unmodifiable(steps));

      RouterSnapshot? refreshed;
      for (var attempt = 0; attempt < 3; attempt++) {
        try {
          if (attempt > 0) {
            await Future<void>.delayed(const Duration(seconds: 2));
          }
          refreshed = await _client.fetchSnapshot();
          break;
        } catch (_) {
          if (attempt == 2) rethrow;
        }
      }
      if (refreshed != null) {
        _snapshot = refreshed;
      }

      steps[lastIdx] = steps[lastIdx].copyWith(status: FixStepStatus.done);
      onProgress(List.unmodifiable(steps));

      return (
        success: true,
        beforeScore: beforeScore,
        afterScore: securityScore,
        applied: applied,
      );
    } on RouterException catch (e) {
      _errorCode = e.code;
      _errorMessage = e.message;
      return (
        success: false,
        beforeScore: beforeScore,
        afterScore: securityScore,
        applied: applied,
      );
    } catch (e) {
      _errorCode = RouterErrorCode.applyFailed;
      _errorMessage = e.toString();
      return (
        success: false,
        beforeScore: beforeScore,
        afterScore: securityScore,
        applied: applied,
      );
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<WifiSaveOutcome> updateWifiBand(WifiBand band, WifiPatch patch) async {
    final current = _snapshot;
    if (current == null) return WifiSaveOutcome.failed;

    _isBusy = true;
    _errorMessage = null;
    _lastError = null;
    notifyListeners();

    try {
      final bandCfg = band == WifiBand.band5 ? current.band5 : current.band24;
      final res = await _client.updateWifi(
        band: band,
        patch: patch,
        current: bandCfg,
      );

      if (res.outcome == WifiSaveOutcome.confirmed) {
        final nextStale = Set<String>.from(current.staleSections);
        if (res.verifiedConfig != null) {
          nextStale.remove('wifi');
          _snapshot = current.copyWith(
            fetchedAt: DateTime.now(),
            band5: band == WifiBand.band5 ? res.verifiedConfig : current.band5,
            band24:
                band == WifiBand.band24 ? res.verifiedConfig : current.band24,
            staleSections: nextStale,
          );
        } else {
          // Router acknowledged save, but re-read failed: mark Wi-Fi unverified
          // instead of guessing local state.
          nextStale.add('wifi');
          _snapshot = current.copyWith(staleSections: nextStale);
          return WifiSaveOutcome.sentUnverified;
        }
      } else if (res.outcome == WifiSaveOutcome.sentUnverified) {
        final nextStale = Set<String>.from(current.staleSections)..add('wifi');
        _snapshot = current.copyWith(staleSections: nextStale);
      }

      return res.outcome;
    } on RouterException catch (e) {
      _recordError(
        e,
        action: 'updateWifiBand(${band == WifiBand.band5 ? '5G' : '2.4G'})',
      );
      return WifiSaveOutcome.failed;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  /// Updates both 2.4 GHz and 5 GHz atomically in ONE `simplewificfg.asp` request.
  Future<WifiSaveOutcome> updateWifiBothBandsAtomic({
    required String ssid,
    required bool broadcastEnabled,
    required bool enable24,
    required bool enable5,
    String? wpaKey,
  }) async {
    final current = _snapshot;
    if (current == null) return WifiSaveOutcome.failed;

    _isBusy = true;
    _errorMessage = null;
    _lastError = null;
    notifyListeners();

    try {
      final res = await _client.updateWifiBothBandsAtomic(
        current24: current.band24,
        current5: current.band5,
        ssid: ssid,
        broadcastEnabled: broadcastEnabled,
        enable24: enable24,
        enable5: enable5,
        wpaKey: wpaKey,
      );

      if (res.outcome == WifiSaveOutcome.confirmed) {
        final nextStale = Set<String>.from(current.staleSections);
        if (res.verified24 != null && res.verified5 != null) {
          nextStale.remove('wifi');
          _snapshot = current.copyWith(
            fetchedAt: DateTime.now(),
            band24: res.verified24,
            band5: res.verified5,
            staleSections: nextStale,
          );
        } else {
          nextStale.add('wifi');
          _snapshot = current.copyWith(staleSections: nextStale);
          return WifiSaveOutcome.sentUnverified;
        }
      } else if (res.outcome == WifiSaveOutcome.sentUnverified) {
        final nextStale = Set<String>.from(current.staleSections)..add('wifi');
        _snapshot = current.copyWith(staleSections: nextStale);
      }

      return res.outcome;
    } on RouterException catch (e) {
      _recordError(e, action: 'updateWifiBothBandsAtomic');
      return WifiSaveOutcome.failed;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> toggleNtp(bool enabled) async {
    final current = _snapshot;
    if (current == null) return false;

    _isBusy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _client.setNtpEnabled(enabled: enabled);
      _snapshot = current.copyWith(
        fetchedAt: DateTime.now(),
        security: current.security.copyWith(
          ntpEnabled: enabled,
          timeZone: enabled ? 'Cairo' : current.security.timeZone,
          currentTime: enabled ? DateTime.now().toIso8601String() : current.security.currentTime,
        ),
      );
      return true;
    } on RouterException catch (e) {
      _recordError(e, action: 'toggleNtp');
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> toggleFirewall(bool enabled) async {
    final current = _snapshot;
    if (current == null) return false;

    _isBusy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _client.setFirewallEnabled(enabled: enabled);
      _snapshot = current.copyWith(
        fetchedAt: DateTime.now(),
        security: current.security.copyWith(
          firewallLevel: enabled ? 'Medium' : 'Disabled',
        ),
      );
      return true;
    } on RouterException catch (e) {
      _recordError(e, action: 'toggleFirewall');
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> markDeviceKnown(String mac) async {
    await _metaStore.markKnown(mac);
    notifyListeners();
  }

  Future<void> renameDevice(String mac, String name) async {
    await _metaStore.setCustomName(mac, name);
    notifyListeners();
  }

  Future<bool> setMacBlocked(
    String mac, {
    required bool block,
    String? deviceName,
  }) async {
    final current = _snapshot;
    if (current == null) return false;

    _isBusy = true;
    _errorMessage = null;
    _lastError = null;
    notifyListeners();

    try {
      await _client.setMacFilterEntry(mac, block: block);
      final normalized = mac.toUpperCase();
      final nextEntries = List<String>.from(current.macFilter.entries);
      if (block) {
        await _metaStore.recordBlocked(normalized, name: deviceName);
        if (!nextEntries.contains(normalized)) nextEntries.add(normalized);
      } else {
        await _metaStore.removeBlocked(normalized);
        nextEntries.removeWhere((e) => e.toUpperCase() == normalized);
      }
      _snapshot = current.copyWith(
        fetchedAt: DateTime.now(),
        macFilter: current.macFilter.copyWith(
          mode: block ? MacFilterMode.blacklist : current.macFilter.mode,
          entries: nextEntries,
        ),
      );
      return true;
    } on RouterException catch (e) {
      _recordError(e, action: block ? 'blockMac' : 'unblockMac');
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    stopLiveWanMonitor();
    await _client.logout();
    _snapshot = null;
    _prevWanSample = null;
    _liveWanDownMbps = 0;
    _liveWanUpMbps = 0;
    _errorMessage = null;
    _errorCode = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _wanPollTimer?.cancel();
    super.dispose();
  }
}
