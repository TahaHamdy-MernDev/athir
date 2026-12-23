import 'router_errors.dart';
import 'router_models.dart';

enum RouterSupportTier {
  stable,
  experimental,
}

class RouterProfile {
  const RouterProfile({
    required this.id,
    required this.displayName,
    required this.tier,
    required this.summaryAr,
    required this.summaryEn,
    this.supportsWifi6 = false,
  });

  final String id;
  final String displayName;
  final RouterSupportTier tier;
  final String summaryAr;
  final String summaryEn;
  final bool supportsWifi6;

  bool get isStable => tier == RouterSupportTier.stable;
  bool get isExperimental => tier == RouterSupportTier.experimental;
}

/// Official list of Huawei EchoLife / OptiXstar ONT models supported by Athir.
const List<RouterProfile> kSupportedRouterProfiles = [
  RouterProfile(
    id: 'hg8145v5',
    displayName: 'Huawei HG8145V5',
    tier: RouterSupportTier.stable,
    summaryAr: 'مدعوم ومختبر بالكامل (فايبر WE)',
    summaryEn: 'Fully tested & verified (WE Fiber)',
  ),
  RouterProfile(
    id: 'eg8145v5',
    displayName: 'Huawei EG8145V5',
    tier: RouterSupportTier.experimental,
    summaryAr: 'دعم تجريبي (نفس عائلة HG8145V5)',
    summaryEn: 'Experimental (HG8145V5 twin)',
  ),
  RouterProfile(
    id: 'hg8145x6',
    displayName: 'Huawei HG8145X6',
    tier: RouterSupportTier.experimental,
    summaryAr: 'دعم تجريبي (فايبر Wi-Fi 6)',
    summaryEn: 'Experimental (Fiber Wi-Fi 6)',
    supportsWifi6: true,
  ),
  RouterProfile(
    id: 'hg8245w5',
    displayName: 'Huawei HG8245W5',
    tier: RouterSupportTier.experimental,
    summaryAr: 'دعم تجريبي (عائلة EchoLife ONT)',
    summaryEn: 'Experimental (EchoLife ONT)',
  ),
];

/// Resolves the connected router's [RouterProfile] automatically from the
/// firmware-reported model string (`deviceinfo.asp`).
RouterProfile resolveRouterProfile(String? rawModel) {
  final norm = (rawModel ?? '').toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  if (norm.contains('HG8145V5')) return kSupportedRouterProfiles[0];
  if (norm.contains('EG8145V5')) return kSupportedRouterProfiles[1];
  if (norm.contains('HG8145X6') || norm.contains('EG8145X6')) {
    return kSupportedRouterProfiles[2];
  }
  if (norm.contains('HG8245W5')) return kSupportedRouterProfiles[3];

  final cleanLabel = (rawModel ?? '').trim();
  return RouterProfile(
    id: 'huawei_ont_generic',
    displayName: cleanLabel.isNotEmpty ? cleanLabel : 'Huawei ONT',
    tier: RouterSupportTier.experimental,
    summaryAr: 'وضع تجريبي عام لعائلة Huawei ONT',
    summaryEn: 'Generic experimental Huawei ONT mode',
  );
}

/// Unified abstraction for router backends so Athir can auto-detect and support
/// multiple router families (Huawei ONT, Huawei VDSL JSON, ZTE, etc.) cleanly.
abstract class RouterDriver {
  String get driverId;
  bool get isLoggedIn;
  int get consecutiveAuthFailures;

  Future<void> login(
    RouterCredentials credentials, {
    bool forceOverrideLockoutGuard = false,
  });

  Future<void> logout();

  Future<RouterSnapshot> fetchSnapshot({RouterSnapshot? previous});

  Future<List<ConnectedDevice>> fetchDevicesOnly();

  Future<({DeviceVitals vitals, SystemSecurityState security, bool securityStale})>
      fetchSettingsOnly({SystemSecurityState? previousSecurity});

  Future<WanTrafficStats?> fetchWanTrafficStats();

  Future<({WifiSaveOutcome outcome, WifiBandConfig? verifiedConfig})> updateWifi({
    required WifiBand band,
    required WifiPatch patch,
    required WifiBandConfig current,
  });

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
  });

  Future<void> set2gBandwidthSaver({
    required String standard,
    required int transmitPower,
  });

  Future<void> set5gChannelWithoutDfs();

  Future<void> setNtpEnabled({required bool enabled});

  Future<void> setFirewallEnabled({required bool enabled});

  Future<void> applyAuditFix(AuditFixId fixId, RouterSnapshot current);

  Future<void> setMacFilterEntry(String mac, {required bool block});

  Future<void> rebootRouter();
}
