import 'router_models.dart';

class HuaweiFormRequest {
  const HuaweiFormRequest({
    required this.path,
    required this.fields,
    required this.refererPath,
  });

  final String path;

  /// Ordered list of `(key, value)` pairs BEFORE `x.X_HW_Token`.
  final List<MapEntry<String, String>> fields;
  final String refererPath;

  /// Uses `Uri.encodeComponent` (`%20` for spaces instead of `+`).
  String encodeBody(String token) {
    final parts = <String>[
      for (final entry in fields)
        '${Uri.encodeComponent(entry.key)}=${Uri.encodeComponent(entry.value)}',
      'x.X_HW_Token=${Uri.encodeComponent(token)}',
    ];
    return parts.join('&');
  }
}

/// Builds the exact `set.cgi` URL and ordered form body emitted by
/// Huawei HG8145V5 (`V5R022C10S445`, `HiLinkRoll = '1'`) `WlanBasic.asp`.
///
/// Pure function — zero network calls — so golden payload tests can verify
/// field ordering verbatim against the live router firmware.
HuaweiFormRequest buildWlanSetRequest({
  required WifiBand band,
  required WifiPatch patch,
  required WifiBandConfig current,
  bool includeWifiCoverAction = true,
  bool? wmmOverride,
}) {
  final ssidIndex = band == WifiBand.band5 ? 5 : 1;
  final pagePath = band == WifiBand.band5
      ? '/html/amp/wlanbasic/WlanBasic.asp?5G'
      : '/html/amp/wlanbasic/WlanBasic.asp?2G';
  final wlanDomain =
      'InternetGatewayDevice.LANDevice.1.WLANConfiguration.$ssidIndex';
  const configAction = 'InternetGatewayDevice.X_HW_DEBUG.WLANConfigAction';

  final targetSsid = patch.ssid ?? current.ssid;
  final targetEnabled = current.enabled ? '1' : '0';
  final targetBroadcast =
      (patch.broadcastEnabled ?? current.broadcastEnabled) ? '1' : '0';
  final targetIsolation = (patch.isolation ?? current.isolation) ? '1' : '0';
  final targetMaxAssoc =
      '${patch.maxAssociatedDevices ?? current.maxAssociatedDevices}';
  final targetWmm = (wmmOverride ?? current.wmmEnabled) ? '1' : '0';
  final targetStandard = current.standard.isNotEmpty
      ? current.standard
      : (band == WifiBand.band5 ? '11ac' : '11bgn');

  final rawAuth = patch.authMode ?? current.authMode;
  final beaconType =
      (rawAuth == 'WPA2-PSK' || rawAuth == '11i') ? '11i' : rawAuth;
  final encryptMode = patch.encryptMode ??
      (current.encryptMode.isNotEmpty ? current.encryptMode : 'AESEncryption');
  final hasKeyChange = patch.wpaKey != null && patch.wpaKey!.isNotEmpty;
  final hasSecurityChange = patch.authMode != null ||
      patch.encryptMode != null ||
      hasKeyChange;

  final fields = <MapEntry<String, String>>[
    MapEntry('y.Enable', targetEnabled),
    MapEntry('y.SSIDAdvertisementEnabled', targetBroadcast),
    // Match browser behavior: only emit y.WMMEnable when explicitly changed.
    if (wmmOverride != null && wmmOverride != current.wmmEnabled)
      MapEntry('y.WMMEnable', targetWmm),
    MapEntry('y.IsolationEnable', targetIsolation),
    MapEntry('y.SSID', targetSsid),
    // Only emit y.X_HW_AssociateNum when the user explicitly changed it.
    if (patch.maxAssociatedDevices != null)
      MapEntry('y.X_HW_AssociateNum', targetMaxAssoc),
  ];

  if (hasSecurityChange) {
    fields.addAll([
      MapEntry('y.BeaconType', beaconType),
      const MapEntry('y.IEEE11iAuthenticationMode', 'PSKAuthentication'),
      MapEntry('y.IEEE11iEncryptionModes', encryptMode),
    ]);
  }

  if (hasKeyChange) {
    fields.add(MapEntry('k.PreSharedKey', patch.wpaKey!));
  }

  final String path;
  if (includeWifiCoverAction) {
    fields.addAll([
      MapEntry('w.SsidInst', '$ssidIndex'),
      MapEntry('w.SSID', targetSsid),
      MapEntry('w.Enable', targetEnabled),
      MapEntry('w.Standard', targetStandard),
      const MapEntry('w.BasicAuthenticationMode', 'None'),
      MapEntry('w.BasicEncryptionModes', encryptMode),
      const MapEntry('w.WPAAuthenticationMode', 'EAPAuthentication'),
      MapEntry('w.WPAEncryptionModes', encryptMode),
      const MapEntry('w.IEEE11iAuthenticationMode', 'PSKAuthentication'),
      MapEntry('w.IEEE11iEncryptionModes', encryptMode),
      const MapEntry('w.MixAuthenticationMode', 'EAPAuthentication'),
      MapEntry('w.MixEncryptionModes', encryptMode),
      MapEntry('w.SSIDAdvertisementEnabled', targetBroadcast),
      MapEntry('w.WMMEnable', targetWmm),
      MapEntry('w.MaxAssociateNum', targetMaxAssoc),
      MapEntry('w.BeaconType', beaconType),
      const MapEntry('c1.ActionType', '0'),
      const MapEntry('c2.ActionType', '1'),
      MapEntry('c2.SSIDList', '$ssidIndex'),
    ]);

    path = hasKeyChange
        ? '/html/amp/wlanbasic/set.cgi?c1=$configAction&w=InternetGatewayDevice.X_HW_DEBUG.AMP.WifiCoverSetWlanBasic&y=$wlanDomain&k=$wlanDomain.PreSharedKey.1&c2=$configAction&RequestFile=html/amp/wlanbasic/WlanBasic.asp'
        : '/html/amp/wlanbasic/set.cgi?c1=$configAction&w=InternetGatewayDevice.X_HW_DEBUG.AMP.WifiCoverSetWlanBasic&y=$wlanDomain&c2=$configAction&RequestFile=html/amp/wlanbasic/WlanBasic.asp';
  } else {
    path = hasKeyChange
        ? '/html/amp/wlanbasic/set.cgi?y=$wlanDomain&k=$wlanDomain.PreSharedKey.1&RequestFile=html/amp/wlanbasic/WlanBasic.asp'
        : '/html/amp/wlanbasic/set.cgi?y=$wlanDomain&RequestFile=html/amp/wlanbasic/WlanBasic.asp';
  }

  return HuaweiFormRequest(
    path: path,
    fields: fields,
    refererPath: pagePath,
  );
}

/// Builds the exact `add.cgi` request for `wlanmacfilter.asp`.
/// Verified live on HG8145V5 (`V5R022C10S445`):
/// - `SSID1` returns HTTP 403 (`ErrCode = "0x1"`).
/// - `SSID-1` returns HTTP 200 and creates the rule.
HuaweiFormRequest buildMacFilterAddRequest({
  required String mac,
  required int ssidIndex,
  String deviceName = '',
}) {
  return HuaweiFormRequest(
    path:
        '/html/bbsp/wlanmacfilter/add.cgi?x=InternetGatewayDevice.X_HW_Security.WLANMacFilter&RequestFile=html/bbsp/wlanmacfilter/wlanmacfilter.asp',
    fields: [
      MapEntry('x.SourceMACAddress', mac.toUpperCase()),
      MapEntry('x.SSIDName', 'SSID-$ssidIndex'),
      MapEntry('x.DeviceName', deviceName),
      const MapEntry('x.Enable', '1'),
    ],
    refererPath: '/html/bbsp/wlanmacfilter/wlanmacfilter.asp',
  );
}
