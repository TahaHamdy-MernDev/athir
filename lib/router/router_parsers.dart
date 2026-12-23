import 'router_errors.dart';
import 'router_models.dart';

/// Strips UTF-8 BOM (`\uFEFF`) and surrounding whitespace.
String cleanHuaweiToken(String raw) {
  return raw.replaceFirst(RegExp(r'^\uFEFF'), '').trim();
}

/// Extracts the page-scoped CSRF token (`onttoken` / `hwonttoken`) required by
/// Huawei HG8145V5 `set.cgi` endpoints (avoids HTTP 403).
String? extractOntToken(String html) {
  final patterns = [
    RegExp(r'id=["\x27]hwonttoken["\x27][^>]*value=["\x27]([^"\x27]+)["\x27]', caseSensitive: false),
    RegExp(r'name=["\x27]onttoken["\x27][^>]*value=["\x27]([^"\x27]+)["\x27]', caseSensitive: false),
    RegExp(r'value=["\x27]([0-9a-fA-F]{16,64})["\x27][^>]*(?:id=["\x27]hwonttoken["\x27]|name=["\x27]onttoken["\x27])', caseSensitive: false),
  ];
  for (final p in patterns) {
    final m = p.firstMatch(html);
    if (m != null && m.group(1) != null && m.group(1)!.isNotEmpty) {
      return m.group(1)!.trim();
    }
  }
  return null;
}

/// Decodes Huawei JS hex escape sequences such as `\x20`, `\x2e`, `\x3a`.
String decodeHuaweiEscapes(String input) {
  return input.replaceAllMapped(
    RegExp(r'\\x([0-9A-Fa-f]{2})'),
    (m) => String.fromCharCode(int.parse(m.group(1)!, radix: 16)),
  );
}

/// Extracts `var VarName = 'Value';` or `var VarName = 123;`.
String? extractJsVar(String content, String varName) {
  final regex = RegExp(
    'var\\s+$varName\\s*=\\s*[\'"]?([^\'";\\n\\r]+)[\'"]?\\s*;',
    caseSensitive: false,
  );
  final match = regex.firstMatch(content);
  if (match == null) return null;
  return decodeHuaweiEscapes(match.group(1)!.trim());
}

/// Extracts constructor calls such as `new stWlanBasic("...", "...")`.
List<List<String>> extractConstructorCalls(
  String content,
  String constructorName,
) {
  final results = <List<String>>[];
  final regex = RegExp('new\\s+$constructorName\\s*\\(([^\\)]*)\\)');

  for (final match in regex.allMatches(content)) {
    final rawArgs = match.group(1) ?? '';
    final args = <String>[];
    final buffer = StringBuffer();
    var inQuotes = false;
    var quoteChar = '';

    for (var i = 0; i < rawArgs.length; i++) {
      final char = rawArgs[i];
      final prevEscaped = i > 0 && rawArgs[i - 1] == '\\';
      if ((char == '"' || char == "'") && !prevEscaped) {
        if (!inQuotes) {
          inQuotes = true;
          quoteChar = char;
        } else if (char == quoteChar) {
          inQuotes = false;
        }
        buffer.write(char);
      } else if (char == ',' && !inQuotes) {
        args.add(_cleanArg(buffer.toString()));
        buffer.clear();
      } else {
        buffer.write(char);
      }
    }

    if (buffer.toString().trim().isNotEmpty) {
      args.add(_cleanArg(buffer.toString()));
    }
    results.add(args);
  }

  return results;
}

String _cleanArg(String raw) {
  var trimmed = raw.trim();
  if ((trimmed.startsWith('"') && trimmed.endsWith('"')) ||
      (trimmed.startsWith("'") && trimmed.endsWith("'"))) {
    trimmed = trimmed.substring(1, trimmed.length - 1);
  }
  return decodeHuaweiEscapes(trimmed);
}

double? _tryParseDouble(String? value) {
  if (value == null) return null;
  final cleaned = value.replaceAll(RegExp(r'[^0-9.\-]'), '');
  if (cleaned.isEmpty) return null;
  return double.tryParse(cleaned);
}

int? _tryParseInt(String? value) {
  if (value == null) return null;
  final cleaned = value.replaceAll(RegExp(r'[^0-9\-]'), '');
  if (cleaned.isEmpty) return null;
  return int.tryParse(cleaned);
}

bool isLocallyAdministeredMac(String mac) {
  final parts = mac.split(':');
  if (parts.isEmpty) return false;
  final firstByte = int.tryParse(parts.first, radix: 16);
  if (firstByte == null) return false;
  return (firstByte & 0x02) != 0;
}

/// Parses `/html/amp/opticinfo/opticinfo.asp`.
OpticalHealth parseOpticalHealth(String html) {
  final opticEntries = extractConstructorCalls(html, 'stOpticInfo');
  if (opticEntries.isNotEmpty) {
    final e = opticEntries.first;
    // Real HG8145V5 TEDATA2 stOpticInfo:
    // (domain, LinkStatus, transOpticPower, revOpticPower, voltage, temperature, bias, ...)
    final hasLinkStatus = e.length > 2 && _tryParseDouble(e[1]) == null;
    final offset = hasLinkStatus ? 1 : 0;
    final linkStatus = hasLinkStatus ? e[1] : '';
    final tx = e.length > 1 + offset ? _tryParseDouble(e[1 + offset]) : null;
    final rx = e.length > 2 + offset ? _tryParseDouble(e[2 + offset]) : null;
    final voltage = e.length > 3 + offset ? _tryParseDouble(e[3 + offset]) : null;
    final temp = e.length > 4 + offset ? _tryParseDouble(e[4 + offset]) : null;
    final bias = e.length > 5 + offset ? _tryParseDouble(e[5 + offset]) : null;
    final ontState = extractJsVar(html, 'ontPonMode') ??
        extractJsVar(html, 'OntStatus') ??
        (linkStatus.toLowerCase() == 'ok' ? 'O5 (OK)' : 'O5');
    return OpticalHealth(
      ontStatus: ontState.isEmpty ? 'O5' : ontState,
      rxPowerDbm: rx,
      txPowerDbm: tx,
      temperatureC: temp,
      voltageMv: voltage,
      biasCurrentMa: bias,
    );
  }

  return OpticalHealth(
    ontStatus: extractJsVar(html, 'OntStatus') ?? 'Unknown',
    rxPowerDbm: _tryParseDouble(extractJsVar(html, 'revOpticPower')),
    txPowerDbm: _tryParseDouble(extractJsVar(html, 'transOpticPower')),
    temperatureC: _tryParseDouble(extractJsVar(html, 'temperature')),
    voltageMv: _tryParseDouble(extractJsVar(html, 'voltage')),
  );
}

/// Formats uptime seconds into a compact human-readable string (e.g. `2d 4h 12m` / `12m 23s`).
String formatUptimeSeconds(int totalSeconds) {
  if (totalSeconds < 0) return '';
  final days = totalSeconds ~/ 86400;
  final hours = (totalSeconds % 86400) ~/ 3600;
  final mins = (totalSeconds % 3600) ~/ 60;
  final secs = totalSeconds % 60;
  if (days > 0) return '${days}d ${hours}h ${mins}m';
  if (hours > 0) return '${hours}h ${mins}m';
  if (mins > 0) return '${mins}m';
  return '${secs}s';
}

/// Parses `/html/ssmp/deviceinfo/deviceinfo.asp`.
DeviceVitals parseDeviceVitals(String html) {
  final stDevInfoEntries = extractConstructorCalls(html, 'stDevInfo');
  final stDeviceInfoEntries = extractConstructorCalls(html, 'stDeviceInfo');
  var model = 'Huawei HG8145V5';
  var sw = '';
  var hw = '';
  int? cpu;
  int? mem;
  var uptime = '';

  if (stDeviceInfoEntries.isNotEmpty) {
    // Real HG8145V5 WE firmware:
    // stDeviceInfo(domain, Serial, HardwareVersion, SoftwareVersion, ModelName, ...)
    final e = stDeviceInfoEntries.first;
    if (e.length > 2) hw = e[2];
    if (e.length > 3) sw = e[3];
    if (e.length > 4 && e[4].isNotEmpty) model = e[4];
  } else if (stDevInfoEntries.isNotEmpty) {
    final e = stDevInfoEntries.first;
    if (e.length > 1 && e[1].isNotEmpty) model = e[1];
    if (e.length > 3) hw = e[3];
    if (e.length > 4) sw = e[4];
  }

  cpu = _tryParseInt(extractJsVar(html, 'cpuUsed')) ??
      _tryParseInt(extractJsVar(html, 'CpuUsed'));
  mem = _tryParseInt(extractJsVar(html, 'memUsed')) ??
      _tryParseInt(extractJsVar(html, 'MemUsed'));

  final devUptimeSec = _tryParseInt(extractJsVar(html, 'dev_uptime'));
  if (devUptimeSec != null && devUptimeSec > 0) {
    uptime = formatUptimeSeconds(devUptimeSec);
  } else {
    uptime = extractJsVar(html, 'Uptime') ??
        extractJsVar(html, 'SystemTime') ??
        '';
  }

  return DeviceVitals(
    model: model,
    softwareVersion: sw,
    hardwareVersion: hw,
    cpuPercent: cpu,
    memoryPercent: mem,
    uptimeText: uptime,
  );
}

/// Parses `/html/amp/wlanbasic/WlanBasic.asp?2G` (and/or `?5G`).
({WifiBandConfig band24, WifiBandConfig band5}) parseWlanConfig(String html) {
  var band24 = const WifiBandConfig(
    band: WifiBand.band24,
    ssidIndex: 1,
    ssid: '',
    enabled: true,
    maxAssociatedDevices: 32,
    authMode: 'WPA2-PSK',
    encryptMode: 'AES',
    isolation: false,
  );

  var band5 = const WifiBandConfig(
    band: WifiBand.band5,
    ssidIndex: 5,
    ssid: '',
    enabled: true,
    maxAssociatedDevices: 32,
    authMode: 'WPA2-PSK',
    encryptMode: 'AES',
    isolation: false,
  );

  final stWlanEntries = extractConstructorCalls(html, 'stWlan');
  final stWlanBasicEntries = extractConstructorCalls(html, 'stWlanBasic');

  if (stWlanEntries.isNotEmpty) {
    for (final entry in stWlanEntries) {
      if (entry.length < 4) continue;
      final domain = entry[0];
      final name = entry[1];
      final is5G =
          domain.contains('.5') || name.contains('ath4') || domain.endsWith('.5');
      final enabled = entry[2] == '1';
      final ssid = entry[3];
      // Verified on live HG8145V5: stWlan[4] is wlHide (1 = SSID broadcast visible, 0 = hidden)
      final broadcastEnabled = entry.length > 4 ? entry[4] != '0' : true;
      final maxDevices =
          (entry.length > 5 ? int.tryParse(entry[5]) : null) ?? 32;
      final wmmEnabled = entry.length > 6 ? entry[6] == '1' : true;
      final beaconType = entry.length > 7 ? entry[7] : '11i';
      // Real HG8145V5 stWlan indices:
      // [12]=WPAEncryptionModes, [14]=IEEE11iEncryptionModes, [16]=WPAand11iEncryptionModes
      String encryptMode = 'AESEncryption';
      if (beaconType.toLowerCase() == '11i' && entry.length > 14 && entry[14].isNotEmpty) {
        encryptMode = entry[14];
      } else if (beaconType.toLowerCase().contains('wpaand11i') &&
          entry.length > 16 &&
          entry[16].isNotEmpty) {
        encryptMode = entry[16];
      } else if (entry.length > 12 && entry[12].isNotEmpty) {
        encryptMode = entry[12];
      }
      final isolation = entry.last == '1';

      final parsed = WifiBandConfig(
        band: is5G ? WifiBand.band5 : WifiBand.band24,
        ssidIndex: is5G ? 5 : 1,
        ssid: ssid,
        enabled: enabled,
        maxAssociatedDevices: maxDevices,
        authMode: beaconType,
        encryptMode: encryptMode,
        isolation: isolation,
        broadcastEnabled: broadcastEnabled,
        wmmEnabled: wmmEnabled,
      );

      if (is5G) {
        band5 = parsed;
      } else {
        band24 = parsed;
      }
    }
  } else if (stWlanBasicEntries.isNotEmpty) {
    for (final entry in stWlanBasicEntries) {
      if (entry.length < 3) continue;
      final domain = entry[0];
      final is5G = domain.contains('.5') || domain.endsWith('.5');
      final enabled = entry[1] == '1';
      final ssid = entry[2];
      final beaconType = entry.length > 3 ? entry[3] : 'WPA2-PSK';
      final wpaKey = entry.length > 5 && entry[5] != '********' ? entry[5] : null;
      final encrypt = entry.length > 6 && entry[6].isNotEmpty ? entry[6] : 'AES';
      final maxDevices =
          (entry.length > 7 ? int.tryParse(entry[7]) : null) ?? 32;
      final isolation = entry.last == '1';

      final parsed = WifiBandConfig(
        band: is5G ? WifiBand.band5 : WifiBand.band24,
        ssidIndex: is5G ? 5 : 1,
        ssid: ssid,
        enabled: enabled,
        maxAssociatedDevices: maxDevices,
        authMode: beaconType,
        encryptMode: encrypt,
        isolation: isolation,
        wpaKey: wpaKey,
      );

      if (is5G) {
        band5 = parsed;
      } else {
        band24 = parsed;
      }
    }
  } else {
    throw const RouterException(
      RouterErrorCode.parseError,
      'Failed to parse WLAN configuration: no stWlan or stWlanBasic entries found.',
      endpoint: '/html/amp/wlanbasic/WlanBasic.asp',
      action: 'parseWlanConfig',
    );
  }

  final pskEntries = extractConstructorCalls(html, 'stPreSharedKey');
  for (final psk in pskEntries) {
    if (psk.length < 2) continue;
    final domain = psk[0];
    final key = psk[1];
    if (key.isNotEmpty && key != '********') {
      if (domain.contains('.5') || domain.endsWith('.5')) {
        band5 = band5.copyWith(wpaKey: key);
      } else {
        band24 = band24.copyWith(wpaKey: key);
      }
    }
  }

  // Extract Wi-Fi radio standard (e.g. "11bgn", "11ac") from stWlanWifi.
  final wifiEntries = extractConstructorCalls(html, 'stWlanWifi');
  for (final e in wifiEntries) {
    if (e.length < 5) continue;
    final domain = e[0];
    final is5G = domain.contains('.5') || domain.endsWith('.5');
    final std = e[4].trim();
    if (std.isNotEmpty && std.startsWith('11')) {
      if (is5G) {
        band5 = band5.copyWith(standard: std);
      } else {
        band24 = band24.copyWith(standard: std);
      }
    }
  }

  return (band24: band24, band5: band5);
}

/// Returns true when `/html/amp/common/getSsidProcFlag.asp` reports the router
/// is currently synchronizing Wi-Fi configuration.
bool isWifiBusyFlag(String rawBody) {
  return rawBody.trim() == '1';
}

/// Parses 5GHz channel / DFS mode from `WlanBasic.asp` and `wlanadvance_com_api.asp`.
({String channel, bool withoutDfs}) parseWlan5gAdvanced(
  String advHtml, {
  String wlanBasicHtml = '',
}) {
  var channel = 'Auto';
  var withoutDfs = false;
  const dfsChannels = {'52', '56', '60', '64', '100', '104', '108', '112', '116', '120', '124', '128', '132', '136', '140', '144'};
  const nonDfsFixed = {'36', '40', '44', '48', '149', '153', '157', '161', '165'};

  // 1. Check full 33-arg stWlanWifi in wlanadvance_com_api.asp:
  //    [0]=domain, [6]=Channel, [9]=AutoChannelEnable, [22]=X_HW_AutoChannelScope
  final advEntries = extractConstructorCalls(advHtml, 'stWlanWifi');
  for (final e in advEntries) {
    if (e.length > 22 && e.first.contains('.5')) {
      final rawCh = e[6];
      final scope = e[22].trim();
      if (rawCh == '0') {
        if (scope.isNotEmpty) {
          final chList = scope.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
          final hasDfs = chList.any(dfsChannels.contains);
          if (chList.isNotEmpty && !hasDfs) {
            channel = 'Auto without DFS';
            withoutDfs = true;
          } else {
            channel = 'Auto';
          }
        } else {
          channel = 'Auto';
        }
      } else if (rawCh.isNotEmpty) {
        channel = rawCh;
        withoutDfs = nonDfsFixed.contains(rawCh);
      }
      break;
    }
  }

  // 2. Fallback to WlanBasic.asp 10-arg stWlanWifi if advHtml didn't match
  if (!withoutDfs && channel == 'Auto') {
    final basicEntries = extractConstructorCalls(wlanBasicHtml, 'stWlanWifi');
    for (final e in basicEntries) {
      if (e.length > 5 && e.first.contains('.5')) {
        final rawCh = e[5];
        if (rawCh == '-1') {
          channel = 'Auto without DFS';
          withoutDfs = true;
        } else if (rawCh != '0' && rawCh.isNotEmpty) {
          channel = rawCh;
          withoutDfs = nonDfsFixed.contains(rawCh);
        }
        break;
      }
    }
  }

  return (channel: channel, withoutDfs: withoutDfs);
}

/// Parses `/html/bbsp/firewalllevel/firewalllevel.asp`, `/html/ssmp/sntp/sntp_tedata.asp`,
/// and `/html/bbsp/dos/dos.asp`.
SystemSecurityState parseSecurityAndTime({
  required String firewallHtml,
  required String sntpHtml,
  String dosHtml = '',
}) {
  // Check FltsecLevelx FIRST (on TEDATA2 `var FltsecLevel = changechar(FltsecLevelx);`)
  var fwLevel = extractJsVar(firewallHtml, 'FltsecLevelx') ??
      extractJsVar(firewallHtml, 'FirewallLevel') ??
      'Unknown';

  if (fwLevel == 'Unknown' || fwLevel.contains('(')) {
    final flt = extractJsVar(firewallHtml, 'FltsecLevel');
    if (flt != null && !flt.contains('(')) {
      fwLevel = flt;
    }
  }

  var ntpEnabled = false;
  var tz = extractJsVar(sntpHtml, 'LocalTimeZone') ??
      extractJsVar(sntpHtml, 'TimeZone') ??
      '';
  var currentTime = extractJsVar(sntpHtml, 'CurrentTime') ??
      extractJsVar(sntpHtml, 'LocalTime') ??
      '';

  final ntpEnableVal = extractJsVar(sntpHtml, 'NtpEnable') ??
      extractJsVar(sntpHtml, 'Enable');
  if (ntpEnableVal != null) {
    ntpEnabled = ntpEnableVal == '1' || ntpEnableVal.toLowerCase() == 'true';
  }

  // Real TEDATA2 stTimeInfo(domain,Enable,ntp1,ntp2,ntp3,ntp4,ZoneName,SynInterval,...)
  final timeEntries = <List<String>>[
    ...extractConstructorCalls(sntpHtml, 'stTimeInfo'),
    ...extractConstructorCalls(sntpHtml, 'stSntpInfo'),
  ];
  if (timeEntries.isNotEmpty) {
    final e = timeEntries.first;
    if (e.length > 1) {
      ntpEnabled = e[1] == '1' || e[1].toLowerCase() == 'true';
    }
    if (e.length > 6 && e[6].isNotEmpty) {
      tz = e[6];
    }
  }

  return SystemSecurityState(
    firewallLevel: fwLevel,
    ntpEnabled: ntpEnabled,
    timeZone: tz,
    currentTime: currentTime,
  );
}

/// Parses `/html/bbsp/common/GetLanUserDevInfo.asp`.
List<ConnectedDevice> parseDeviceList(String html) {
  final devices = <ConnectedDevice>[];
  final seenMacs = <String>{};

  final entries = <List<String>>[
    ...extractConstructorCalls(html, 'USERDevice'),
    ...extractConstructorCalls(html, 'USERDeviceNew'),
    ...extractConstructorCalls(html, 'stUserDev'),
    ...extractConstructorCalls(html, 'stDevInfo'),
    ...extractConstructorCalls(html, 'stDhcpDev'),
  ];

  for (final entry in entries) {
    var mac = '';
    var ip = '';
    var port = '';
    var hostname = '';
    var isOnline = true;
    var isWifi = false;

    if (entry.length > 2 && entry[2].contains(':')) {
      ip = entry[1];
      mac = entry[2].toUpperCase();
      port = entry.length > 3 ? entry[3] : '';
      final status = entry.length > 6 ? entry[6] : '';
      isOnline = status.toLowerCase() == 'online';
      final portType = (entry.length > 7 ? entry[7] : '').toUpperCase();
      isWifi = portType == 'WIFI' || port.toUpperCase().startsWith('SSID');
      final rawHost = entry.length > 9 ? entry[9] : '';
      hostname = rawHost == '--' ? '' : rawHost;
    } else if (entry.length > 1 && entry[1].contains(':')) {
      mac = entry[1].toUpperCase();
      ip = entry.length > 2 ? entry[2] : '';
      port = entry.length > 4 ? entry[4] : '';
      final status = entry.length > 5 ? entry[5] : '';
      isOnline = status.toLowerCase() == 'online';
      isWifi = port.toLowerCase().contains('ssid') ||
          port.toLowerCase().contains('wlan');
      final rawHost = entry.length > 6 ? entry[6] : '';
      hostname = rawHost == '--' ? '' : rawHost;
    }

    if (mac.isEmpty || !mac.contains(':') || seenMacs.contains(mac)) continue;
    seenMacs.add(mac);

    final ssidMatch = RegExp(r'\d+').firstMatch(port);
    final ssidIndex = ssidMatch != null ? int.tryParse(ssidMatch.group(0)!) : 1;

    final DeviceConnectionType type;
    if (!isWifi) {
      type = DeviceConnectionType.wired;
    } else if ((ssidIndex ?? 1) >= 5) {
      type = DeviceConnectionType.wifi5;
    } else {
      type = DeviceConnectionType.wifi24;
    }

    devices.add(
      ConnectedDevice(
        mac: mac,
        ip: ip,
        hostname: hostname,
        connectionType: type,
        active: isOnline,
        ssidIndex: isWifi ? ssidIndex : null,
        isRandomizedMac: isLocallyAdministeredMac(mac),
      ),
    );
  }

  return devices;
}

/// Parses `/html/bbsp/wlanmacfilter/wlanmacfilter.asp`.
MacFilterConfig parseMacFilter(String html) {
  final enableFilter = extractJsVar(html, 'enableFilter');
  final modeVar = extractJsVar(html, 'Mode');
  final legacyModeVal = extractJsVar(html, 'FilterMode') ??
      extractJsVar(html, 'wlanFilterMode');

  final MacFilterMode mode;
  if (enableFilter != null) {
    if (enableFilter != '1') {
      mode = MacFilterMode.off;
    } else if (modeVar == '1') {
      mode = MacFilterMode.whitelist;
    } else {
      mode = MacFilterMode.blacklist;
    }
  } else if (legacyModeVal == '1' ||
      legacyModeVal?.toLowerCase() == 'blacklist') {
    mode = MacFilterMode.blacklist;
  } else if (legacyModeVal == '2' ||
      legacyModeVal?.toLowerCase() == 'whitelist') {
    mode = MacFilterMode.whitelist;
  } else {
    mode = MacFilterMode.off;
  }

  final entries = <String>[];
  final filterEntries = <List<String>>[
    ...extractConstructorCalls(html, 'stFilter'),
    ...extractConstructorCalls(html, 'stMacFilter'),
  ];

  for (final entry in filterEntries) {
    if (entry.isEmpty) continue;
    // Real HG8145V5 WE firmware: stMacFilter(domain, SSIDName, DeviceName, MACAddress)
    String candidate = '';
    if (entry.length > 3 && entry[3].contains(':')) {
      candidate = entry[3];
    } else if (entry.first.contains(':')) {
      candidate = entry.first;
    } else if (entry.length > 1 && entry[1].contains(':')) {
      candidate = entry[1];
    }
    final mac = candidate.toUpperCase();
    if (mac.contains(':') && !entries.contains(mac)) {
      entries.add(mac);
    }
  }

  return MacFilterConfig(mode: mode, entries: entries);
}

/// Extracts all `stMacFilter` domain paths matching [mac] for exact `del.cgi` removal.
List<String> extractMacFilterDomains(String html, String mac) {
  final target = mac.toUpperCase();
  final domains = <String>[];
  final filterEntries = <List<String>>[
    ...extractConstructorCalls(html, 'stMacFilter'),
    ...extractConstructorCalls(html, 'stFilter'),
  ];
  for (final entry in filterEntries) {
    if (entry.length > 3 && entry[3].toUpperCase() == target) {
      domains.add(entry[0]);
    }
  }
  return domains;
}

/// Parses WAN RX/TX byte & packet counters from `/html/bbsp/waninfo/waninfo.asp`.
/// Prefers `PPPWANStatistics` (WE Egypt Fiber primary internet PPPoE WAN),
/// falling back to the highest-traffic entry in `IPWANStatistics`.
WanTrafficStats? parseWanTrafficStats(String html, {DateTime? now}) {
  final calls = extractConstructorCalls(html, 'WANStats');
  if (calls.isEmpty) return null;

  WanTrafficStats? bestPpp;
  WanTrafficStats? bestAny;

  for (final args in calls) {
    // WANStats(domain, txPackets, txBytes, txErrors, txDiscarded, rxPackets, rxBytes, rxErrors, rxDiscarded)
    if (args.length < 7) continue;
    final domain = args[0];
    final txPackets = int.tryParse(args[1].trim()) ?? 0;
    final txBytes = int.tryParse(args[2].trim()) ?? 0;
    final rxPackets = int.tryParse(args[5].trim()) ?? 0;
    final rxBytes = int.tryParse(args[6].trim()) ?? 0;

    final stats = WanTrafficStats(
      rxBytes: rxBytes,
      txBytes: txBytes,
      rxPackets: rxPackets,
      txPackets: txPackets,
      fetchedAt: now ?? DateTime.now(),
    );

    final total = rxBytes + txBytes;
    if (domain.contains('WANPPPConnection')) {
      if (bestPpp == null || total > (bestPpp.rxBytes + bestPpp.txBytes)) {
        bestPpp = stats;
      }
    }
    if (bestAny == null || total > (bestAny.rxBytes + bestAny.txBytes)) {
      bestAny = stats;
    }
  }

  return bestPpp ?? bestAny;
}

/// Parses per-device Wi-Fi link & signal stats from
/// `/html/amp/wlaninfo/getassociateddeviceinfo.asp`.
Map<String, DeviceWifiStats> parseAssociatedDeviceStats(String js) {
  final calls = extractConstructorCalls(js, 'stAssociatedDevice');
  final map = <String, DeviceWifiStats>{};

  for (final args in calls) {
    // stAssociatedDevice(domain, MAC, Uptime, RxRate, TxRate, RSSI, Noise, SNR, SignalQuality, WorkingMode, ...)
    if (args.length < 10) continue;
    final mac = args[1].trim().toUpperCase();
    if (!mac.contains(':')) continue;
    final uptime = int.tryParse(args[2].trim()) ?? 0;
    final rxRate = int.tryParse(args[3].trim()) ?? 0;
    final txRate = int.tryParse(args[4].trim()) ?? 0;
    final rssi = int.tryParse(args[5].trim()) ?? 0;
    final snr = int.tryParse(args[7].trim());
    final quality = int.tryParse(args[8].trim());
    final mode = args[9].trim();

    map[mac] = DeviceWifiStats(
      mac: mac,
      uptimeSeconds: uptime,
      rxRateMbps: rxRate,
      txRateMbps: txRate,
      rssiDbm: rssi,
      snrDb: snr,
      signalQuality: quality,
      workingMode: mode,
    );
  }

  return map;
}

/// Parses 2.4GHz `X_HW_Standard` and `TransmitPower` from `wlanadvance_com_api.asp`.
({String? standard, int? transmitPower}) parse2gAdvanceSettings(String advHtml) {
  final calls = extractConstructorCalls(advHtml, 'stWlanWifi');
  for (final args in calls) {
    // stWlanWifi(domain, Name, Enable, SSID, wlHide, X_HW_Standard, Channel, TransmitPower, ...)
    if (args.length >= 8 && args[0].contains('WLANConfiguration.1')) {
      final std = args[5].trim();
      final pwr = int.tryParse(args[7].trim());
      return (standard: std.isNotEmpty ? std : null, transmitPower: pwr);
    }
  }
  return (standard: null, transmitPower: null);
}
