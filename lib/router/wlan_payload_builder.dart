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

/// Builds the single atomic `set.cgi` request emitted by Huawei HG8145V5
/// `simplewificfg.asp` (`CfgMode = 'TEDATA2'`, `hiLinkRoll = '1'`).
///
/// Updates BOTH 2.4 GHz (`w0`) and 5 GHz (`w1`) SSID, password, hide-SSID,
/// and optional radio enable/disable (`r1`/`r2`/`r3`) in ONE HTTP POST so
/// the router applies both bands together before restarting Wi-Fi once.
HuaweiFormRequest buildDualBandSimpleWifiRequest({
  required WifiBandConfig current24,
  required WifiBandConfig current5,
  required String ssid24,
  required String ssid5,
  required bool broadcastEnabled,
  required bool enable24,
  required bool enable5,
  String? wpaKey,
}) {
  const domain24 = 'InternetGatewayDevice.LANDevice.1.WLANConfiguration.1';
  const domain5 = 'InternetGatewayDevice.LANDevice.1.WLANConfiguration.5';
  final hasKeyChange = wpaKey != null && wpaKey.isNotEmpty;
  final ssidVisible = broadcastEnabled ? '1' : '0';

  final fields = <MapEntry<String, String>>[];
  final urlParts = <String>[
    'm=InternetGatewayDevice.X_HW_DEBUG.AMP.WifiCoverSetWlanBasic',
  ];

  void appendBand({
    required int idx,
    required String domain,
    required WifiBandConfig current,
    required String ssid,
  }) {
    final coverIndex = idx == 0 ? '' : '5G';
    if (hasKeyChange) {
      fields.add(MapEntry('psk$idx.PreSharedKey', wpaKey));
      fields.add(MapEntry('m.Key$coverIndex', wpaKey));
      urlParts.add('psk$idx=$domain.PreSharedKey.1');
    }
    fields.addAll([
      MapEntry('w$idx.SSID', ssid),
      MapEntry('w$idx.SSIDAdvertisementEnabled', ssidVisible),
      MapEntry('m.SSID$coverIndex', ssid),
      MapEntry('m.SSIDAdvertisementEnabled$coverIndex', ssidVisible),
      MapEntry('m.SsidInst$coverIndex', idx == 0 ? '1' : '5'),
      MapEntry('m.Enable$coverIndex', current.enabled ? '1' : '0'),
      MapEntry('m.WMMEnable$coverIndex', current.wmmEnabled ? '1' : '0'),
      MapEntry('m.STAIsolation$coverIndex', current.isolation ? '1' : '0'),
      MapEntry('m.MaxAssociateNum$coverIndex', '${current.maxAssociatedDevices}'),
    ]);
    urlParts.add('w$idx=$domain');
  }

  // 1. 2.4 GHz (w0) then 5 GHz (w1), matching simplewificfg.asp SubmitForm()
  appendBand(idx: 0, domain: domain24, current: current24, ssid: ssid24);
  appendBand(idx: 1, domain: domain5, current: current5, ssid: ssid5);

  // 2. Radio enable/disable (addRadioEnablePara) — only when changed.
  final radio24Changed = enable24 != current24.enabled;
  final radio5Changed = enable5 != current5.enabled;
  if (radio24Changed || radio5Changed) {
    if (radio24Changed && radio5Changed) {
      fields.addAll([
        const MapEntry('r3.RadioInst', '0'),
        MapEntry('r3.FirstBandEnable', enable24 ? '1' : '0'),
        MapEntry('r3.SecondBandEnable', enable5 ? '1' : '0'),
      ]);
    } else if (radio24Changed) {
      fields.addAll([
        const MapEntry('r3.RadioInst', '1'),
        MapEntry('r3.FirstBandEnable', enable24 ? '1' : '0'),
      ]);
    } else {
      fields.addAll([
        const MapEntry('r3.RadioInst', '2'),
        MapEntry('r3.FirstBandEnable', enable5 ? '1' : '0'),
      ]);
    }
    urlParts.add('r3=InternetGatewayDevice.X_HW_DEBUG.AMP.SetDualWifiCoverEnable');

    if (radio24Changed) {
      fields.add(MapEntry('r1.Enable', enable24 ? '1' : '0'));
      urlParts.add('r1=InternetGatewayDevice.LANDevice.1.WiFi.Radio.1');
    }
    if (radio5Changed) {
      fields.add(MapEntry('r2.Enable', enable5 ? '1' : '0'));
      urlParts.add('r2=InternetGatewayDevice.LANDevice.1.WiFi.Radio.2');
    }
  }

  urlParts.add('RequestFile=html/amp/wlanbasic/simplewificfg.asp');

  return HuaweiFormRequest(
    path: '/html/amp/wlanbasic/set.cgi?${urlParts.join('&')}',
    fields: fields,
    refererPath: '/html/amp/wlanbasic/simplewificfg.asp',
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

/// Builds the exact `set.cgi` request for `WlanAdvance.asp?2G` Bandwidth Saver.
/// Verified against live HG8145V5 `wlanadvance_api.asp` (`AddSubmitParamHighBand`).
HuaweiFormRequest buildWlanAdvance2gSaverRequest({
  required String standard,
  required int transmitPower,
}) {
  const allowedStandards = {'11b', '11g', '11bg', '11bgn'};
  final safeStd = allowedStandards.contains(standard) ? standard : '11bgn';
  const allowedPowers = {20, 40, 60, 80, 100};
  final safePower = allowedPowers.contains(transmitPower) ? transmitPower : 100;
  // 1 = 20 MHz (required for 11b/11g/11bg), 0 = Auto 20/40 MHz (for 11bgn)
  final ht20 = safeStd == '11bgn' ? '0' : '1';

  return HuaweiFormRequest(
    path:
        '/html/amp/wlanadv/set.cgi?y=InternetGatewayDevice.LANDevice.1.WLANConfiguration.1&RequestFile=html/amp/wlanadv/WlanAdvance.asp',
    fields: [
      MapEntry('y.X_HW_HT20', ht20),
      MapEntry('y.TransmitPower', '$safePower'),
      MapEntry('y.X_HW_Standard', safeStd),
    ],
    refererPath: '/html/amp/wlanadv/WlanAdvance.asp?2G',
  );
}
