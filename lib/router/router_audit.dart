import 'router_models.dart';

/// Builds the Athir security audit checklist for Huawei HG8145V5.
/// Excludes AP Isolation (optional home setting) and DoS (disabled/read-only for root on WE firmware).
List<AuditCheckItem> buildRouterAudit(RouterSnapshot snapshot) {
  final encryptionOk =
      snapshot.band24.isStrongEncryption && snapshot.band5.isStrongEncryption;
  final channel5gOk = snapshot.band5.autoChannelWithoutDfs;
  final ntpOk = snapshot.security.isTimeSynced;
  final firewallOk = snapshot.security.isFirewallOptimal;

  return [
    AuditCheckItem(
      id: AuditFixId.channel5gNoDfs,
      passed: channel5gOk,
      currentValue: snapshot.band5.channel,
      recommendedValue: 'بدون DFS',
    ),
    AuditCheckItem(
      id: AuditFixId.wifiEncryption,
      passed: encryptionOk,
      currentValue:
          '${snapshot.band24.authMode} / ${snapshot.band24.encryptMode}',
      recommendedValue: 'WPA2-AES',
    ),
    AuditCheckItem(
      id: AuditFixId.enableNtpCairo,
      passed: ntpOk,
      currentValue: snapshot.security.ntpEnabled
          ? (snapshot.security.timeZone.isEmpty
              ? 'مفعّلة'
              : snapshot.security.timeZone)
          : 'متوقفة',
      recommendedValue: 'مفعّلة (القاهرة)',
    ),
    AuditCheckItem(
      id: AuditFixId.firewallMedium,
      passed: firewallOk,
      currentValue: snapshot.security.firewallLevel,
      recommendedValue: 'Medium',
    ),
  ];
}

int computeSecurityScore(List<AuditCheckItem> items) {
  if (items.isEmpty) return 0;
  final passed = items.where((i) => i.passed).length;
  return ((passed / items.length) * 100).round();
}
