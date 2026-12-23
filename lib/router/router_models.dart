class RouterCredentials {
  const RouterCredentials({
    required this.host,
    required this.username,
    required this.password,
    this.useHttps = true,
  });

  final String host;
  final String username;
  final String password;
  final bool useHttps;

  String get normalizedHost {
    var h = host.trim();
    h = h.replaceFirst(RegExp(r'^https?://'), '');
    h = h.replaceAll(RegExp(r'/+$'), '');
    return h;
  }

  String get baseUrl => '${useHttps ? 'https' : 'http'}://$normalizedHost';
}

class OpticalHealth {
  const OpticalHealth({
    required this.ontStatus,
    this.rxPowerDbm,
    this.txPowerDbm,
    this.temperatureC,
    this.voltageMv,
    this.biasCurrentMa,
  });

  final String ontStatus;
  final double? rxPowerDbm;
  final double? txPowerDbm;
  final double? temperatureC;
  final double? voltageMv;
  final double? biasCurrentMa;

  bool get isRxHealthy =>
      rxPowerDbm != null && rxPowerDbm! >= -25.0 && rxPowerDbm! <= -12.0;

  bool get isTxHealthy =>
      txPowerDbm != null && txPowerDbm! >= 0.5 && txPowerDbm! <= 5.0;

  bool get isTempHealthy => temperatureC == null || temperatureC! < 65.0;
}

class DeviceVitals {
  const DeviceVitals({
    required this.model,
    this.softwareVersion = '',
    this.hardwareVersion = '',
    this.cpuPercent,
    this.memoryPercent,
    this.uptimeText = '',
  });

  final String model;
  final String softwareVersion;
  final String hardwareVersion;
  final int? cpuPercent;
  final int? memoryPercent;
  final String uptimeText;
}

enum WifiBand { band24, band5 }

class WifiBandConfig {
  const WifiBandConfig({
    required this.band,
    required this.ssidIndex,
    required this.ssid,
    required this.enabled,
    required this.maxAssociatedDevices,
    required this.authMode,
    required this.encryptMode,
    required this.isolation,
    this.broadcastEnabled = true,
    this.wmmEnabled = true,
    this.standard = '',
    this.wpaKey,
    this.channel = 'Auto',
    this.autoChannelWithoutDfs = false,
    this.transmitPower = 100,
  });

  final WifiBand band;
  final int ssidIndex;
  final String ssid;
  final bool enabled;
  final int maxAssociatedDevices;
  final String authMode;
  final String encryptMode;
  final bool isolation;
  final bool broadcastEnabled;
  final bool wmmEnabled;
  final String standard;
  final String? wpaKey;
  final String channel;
  final bool autoChannelWithoutDfs;
  final int transmitPower;

  bool get isStrongEncryption {
    final auth = authMode.toLowerCase();
    final enc = encryptMode.toLowerCase();
    final isStrongAuth = auth == '11i' ||
        auth == 'wpa2-psk' ||
        auth == 'wpa2presharedkey' ||
        auth == 'wpa2' ||
        auth.contains('wpa3') ||
        auth.contains('sae');
    final isAesOnly = enc == 'aes' || enc == 'aesencryption';
    return isStrongAuth && isAesOnly;
  }

  WifiBandConfig copyWith({
    String? ssid,
    bool? enabled,
    int? maxAssociatedDevices,
    String? authMode,
    String? encryptMode,
    bool? isolation,
    bool? broadcastEnabled,
    bool? wmmEnabled,
    String? standard,
    String? wpaKey,
    String? channel,
    bool? autoChannelWithoutDfs,
    int? transmitPower,
  }) {
    return WifiBandConfig(
      band: band,
      ssidIndex: ssidIndex,
      ssid: ssid ?? this.ssid,
      enabled: enabled ?? this.enabled,
      maxAssociatedDevices: maxAssociatedDevices ?? this.maxAssociatedDevices,
      authMode: authMode ?? this.authMode,
      encryptMode: encryptMode ?? this.encryptMode,
      isolation: isolation ?? this.isolation,
      broadcastEnabled: broadcastEnabled ?? this.broadcastEnabled,
      wmmEnabled: wmmEnabled ?? this.wmmEnabled,
      standard: standard ?? this.standard,
      wpaKey: wpaKey ?? this.wpaKey,
      channel: channel ?? this.channel,
      autoChannelWithoutDfs:
          autoChannelWithoutDfs ?? this.autoChannelWithoutDfs,
      transmitPower: transmitPower ?? this.transmitPower,
    );
  }
}

class WifiPatch {
  const WifiPatch({
    this.ssid,
    this.wpaKey,
    this.maxAssociatedDevices,
    this.authMode,
    this.encryptMode,
    this.isolation,
    this.broadcastEnabled,
  });

  final String? ssid;
  final String? wpaKey;
  final int? maxAssociatedDevices;
  final String? authMode;
  final String? encryptMode;
  final bool? isolation;
  final bool? broadcastEnabled;
}

class SystemSecurityState {
  const SystemSecurityState({
    this.firewallLevel = 'Unknown',
    this.ntpEnabled = false,
    this.timeZone = '',
    this.currentTime = '',
  });

  final String firewallLevel;
  final bool ntpEnabled;
  final String timeZone;
  final String currentTime;

  bool get isFirewallOptimal {
    final lvl = firewallLevel.toLowerCase();
    return lvl == 'medium' || lvl == 'high';
  }

  bool get isTimeSynced =>
      ntpEnabled && !currentTime.startsWith('1981') && !currentTime.startsWith('1970');

  SystemSecurityState copyWith({
    String? firewallLevel,
    bool? ntpEnabled,
    String? timeZone,
    String? currentTime,
  }) {
    return SystemSecurityState(
      firewallLevel: firewallLevel ?? this.firewallLevel,
      ntpEnabled: ntpEnabled ?? this.ntpEnabled,
      timeZone: timeZone ?? this.timeZone,
      currentTime: currentTime ?? this.currentTime,
    );
  }
}

enum DeviceConnectionType { wifi24, wifi5, wired }

class ConnectedDevice {
  const ConnectedDevice({
    required this.mac,
    required this.ip,
    required this.hostname,
    required this.connectionType,
    required this.active,
    this.ssidIndex,
    this.isRandomizedMac = false,
  });

  final String mac;
  final String ip;
  final String hostname;
  final DeviceConnectionType connectionType;
  final bool active;
  final int? ssidIndex;
  final bool isRandomizedMac;

  String get displayName =>
      hostname.trim().isEmpty || hostname == '--' ? mac : hostname;
}

enum MacFilterMode { off, blacklist, whitelist }

class MacFilterConfig {
  const MacFilterConfig({
    required this.mode,
    required this.entries,
  });

  final MacFilterMode mode;
  final List<String> entries;

  MacFilterConfig copyWith({
    MacFilterMode? mode,
    List<String>? entries,
  }) {
    return MacFilterConfig(
      mode: mode ?? this.mode,
      entries: entries ?? this.entries,
    );
  }
}

class WanTrafficStats {
  const WanTrafficStats({
    required this.rxBytes,
    required this.txBytes,
    this.rxPackets = 0,
    this.txPackets = 0,
    required this.fetchedAt,
  });

  final int rxBytes;
  final int txBytes;
  final int rxPackets;
  final int txPackets;
  final DateTime fetchedAt;
}

class DeviceWifiStats {
  const DeviceWifiStats({
    required this.mac,
    required this.uptimeSeconds,
    required this.rxRateMbps,
    required this.txRateMbps,
    required this.rssiDbm,
    this.snrDb,
    this.signalQuality,
    this.workingMode = '',
  });

  final String mac;
  final int uptimeSeconds;
  final int rxRateMbps;
  final int txRateMbps;
  final int rssiDbm;
  final int? snrDb;
  final int? signalQuality;
  final String workingMode;

  bool get isSignalStrong => rssiDbm >= -65;
  bool get isSignalFair => rssiDbm < -65 && rssiDbm >= -75;
}

class RouterSnapshot {
  const RouterSnapshot({
    required this.fetchedAt,
    required this.optical,
    required this.vitals,
    required this.band24,
    required this.band5,
    required this.security,
    required this.devices,
    required this.macFilter,
    this.staleSections = const <String>{},
    this.wanStats,
    this.deviceWifiStats = const <String, DeviceWifiStats>{},
  });

  final DateTime fetchedAt;
  final OpticalHealth optical;
  final DeviceVitals vitals;
  final WifiBandConfig band24;
  final WifiBandConfig band5;
  final SystemSecurityState security;
  final List<ConnectedDevice> devices;
  final MacFilterConfig macFilter;
  final Set<String> staleSections;
  final WanTrafficStats? wanStats;
  final Map<String, DeviceWifiStats> deviceWifiStats;

  bool isSectionStale(String section) => staleSections.contains(section);

  RouterSnapshot copyWith({
    DateTime? fetchedAt,
    OpticalHealth? optical,
    DeviceVitals? vitals,
    WifiBandConfig? band24,
    WifiBandConfig? band5,
    SystemSecurityState? security,
    List<ConnectedDevice>? devices,
    MacFilterConfig? macFilter,
    Set<String>? staleSections,
    WanTrafficStats? wanStats,
    Map<String, DeviceWifiStats>? deviceWifiStats,
  }) {
    return RouterSnapshot(
      fetchedAt: fetchedAt ?? this.fetchedAt,
      optical: optical ?? this.optical,
      vitals: vitals ?? this.vitals,
      band24: band24 ?? this.band24,
      band5: band5 ?? this.band5,
      security: security ?? this.security,
      devices: devices ?? this.devices,
      macFilter: macFilter ?? this.macFilter,
      staleSections: staleSections ?? this.staleSections,
      wanStats: wanStats ?? this.wanStats,
      deviceWifiStats: deviceWifiStats ?? this.deviceWifiStats,
    );
  }
}

enum AuditFixId {
  wifiEncryption,
  channel5gNoDfs,
  enableNtpCairo,
  firewallMedium,
}

enum FixStepStatus { waiting, running, done, failed }

class AuditFixStep {
  const AuditFixStep({
    required this.id,
    required this.label,
    required this.status,
  });

  final AuditFixId? id; // null for final "saving/reconnecting" step
  final String label;
  final FixStepStatus status;

  AuditFixStep copyWith({FixStepStatus? status}) {
    return AuditFixStep(
      id: id,
      label: label,
      status: status ?? this.status,
    );
  }
}

class AuditCheckItem {
  const AuditCheckItem({
    required this.id,
    required this.passed,
    required this.currentValue,
    required this.recommendedValue,
  });

  final AuditFixId id;
  final bool passed;
  final String currentValue;
  final String recommendedValue;
}
