import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../router/router_models.dart';

class BlockedDeviceMeta {
  const BlockedDeviceMeta({
    required this.mac,
    required this.blockedAt,
    this.savedName,
  });

  final String mac;
  final DateTime blockedAt;
  final String? savedName;

  Map<String, dynamic> toJson() => {
        'mac': mac,
        'blockedAt': blockedAt.toIso8601String(),
        if (savedName != null && savedName!.isNotEmpty) 'savedName': savedName,
      };

  static BlockedDeviceMeta? fromJson(Map<String, dynamic> map) {
    final mac = map['mac'] as String?;
    final rawDate = map['blockedAt'] as String?;
    if (mac == null || rawDate == null) return null;
    final parsed = DateTime.tryParse(rawDate);
    if (parsed == null) return null;
    return BlockedDeviceMeta(
      mac: mac.toUpperCase(),
      blockedAt: parsed,
      savedName: map['savedName'] as String?,
    );
  }
}

class DeviceHistoryEntry {
  const DeviceHistoryEntry({
    required this.mac,
    required this.lastSeenAt,
    this.lastIp = '',
    this.lastHostname = '',
    this.lastConnectionType = DeviceConnectionType.wifi24,
  });

  final String mac;
  final DateTime lastSeenAt;
  final String lastIp;
  final String lastHostname;
  final DeviceConnectionType lastConnectionType;

  Map<String, dynamic> toJson() => {
        'mac': mac,
        'lastSeenAt': lastSeenAt.toIso8601String(),
        'lastIp': lastIp,
        'lastHostname': lastHostname,
        'lastConnectionType': lastConnectionType.name,
      };

  static DeviceHistoryEntry? fromJson(Map<String, dynamic> map) {
    final mac = map['mac'] as String?;
    final rawDate = map['lastSeenAt'] as String?;
    if (mac == null || rawDate == null) return null;
    final parsed = DateTime.tryParse(rawDate);
    if (parsed == null) return null;
    final rawType = map['lastConnectionType'] as String? ?? '';
    final type = DeviceConnectionType.values.firstWhere(
      (e) => e.name == rawType,
      orElse: () => DeviceConnectionType.wifi24,
    );
    return DeviceHistoryEntry(
      mac: mac.toUpperCase(),
      lastSeenAt: parsed,
      lastIp: map['lastIp'] as String? ?? '',
      lastHostname: map['lastHostname'] as String? ?? '',
      lastConnectionType: type,
    );
  }
}

/// Local-only metadata store for device nicknames, known/new tracking, history, and block history.
class DeviceMetaStore {
  static const _keyInitialized = 'athir_meta_initialized';
  static const _keyKnownMacs = 'athir_known_macs';
  static const _keyFirstSeen = 'athir_first_seen_map';
  static const _keyCustomNames = 'athir_custom_names_map';
  static const _keyBlockedMeta = 'athir_blocked_meta_map';
  static const _keyHistory = 'athir_device_history_map';

  Set<String> knownMacs = {};
  Map<String, DateTime> firstSeenAt = {};
  Map<String, String> customNames = {};
  Map<String, BlockedDeviceMeta> blockedMeta = {};
  Map<String, DeviceHistoryEntry> history = {};
  bool _hasBaseline = false;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _hasBaseline = prefs.getBool(_keyInitialized) ?? false;

    knownMacs = (prefs.getStringList(_keyKnownMacs) ?? const [])
        .map((m) => m.toUpperCase())
        .toSet();

    final rawFirstSeen = prefs.getString(_keyFirstSeen);
    firstSeenAt = {};
    if (rawFirstSeen != null && rawFirstSeen.isNotEmpty) {
      final decoded = jsonDecode(rawFirstSeen);
      if (decoded is Map<String, dynamic>) {
        for (final e in decoded.entries) {
          final dt = DateTime.tryParse(e.value.toString());
          if (dt != null) firstSeenAt[e.key.toUpperCase()] = dt;
        }
      }
    }

    final rawNames = prefs.getString(_keyCustomNames);
    customNames = {};
    if (rawNames != null && rawNames.isNotEmpty) {
      final decoded = jsonDecode(rawNames);
      if (decoded is Map<String, dynamic>) {
        for (final e in decoded.entries) {
          final v = e.value.toString().trim();
          if (v.isNotEmpty) customNames[e.key.toUpperCase()] = v;
        }
      }
    }

    final rawBlocked = prefs.getString(_keyBlockedMeta);
    blockedMeta = {};
    if (rawBlocked != null && rawBlocked.isNotEmpty) {
      final decoded = jsonDecode(rawBlocked);
      if (decoded is Map<String, dynamic>) {
        for (final e in decoded.entries) {
          if (e.value is Map<String, dynamic>) {
            final meta =
                BlockedDeviceMeta.fromJson(e.value as Map<String, dynamic>);
            if (meta != null) blockedMeta[e.key.toUpperCase()] = meta;
          }
        }
      }
    }

    final rawHistory = prefs.getString(_keyHistory);
    history = {};
    if (rawHistory != null && rawHistory.isNotEmpty) {
      final decoded = jsonDecode(rawHistory);
      if (decoded is Map<String, dynamic>) {
        for (final e in decoded.entries) {
          if (e.value is Map<String, dynamic>) {
            final entry =
                DeviceHistoryEntry.fromJson(e.value as Map<String, dynamic>);
            if (entry != null) history[e.key.toUpperCase()] = entry;
          }
        }
      }
    }
  }

  /// Records currently connected devices for new/known tracking and local Device History.
  Future<void> observeDevices(Iterable<ConnectedDevice> devices) async {
    final now = DateTime.now();
    final activeList = devices.toList();
    if (activeList.isEmpty) return;

    final normalizedMacs = activeList.map((d) => d.mac.toUpperCase()).toList();
    if (!_hasBaseline) {
      knownMacs.addAll(normalizedMacs);
      _hasBaseline = true;
    }

    for (final d in activeList) {
      final mac = d.mac.toUpperCase();
      firstSeenAt.putIfAbsent(mac, () => now);
      history[mac] = DeviceHistoryEntry(
        mac: mac,
        lastSeenAt: now,
        lastIp: d.ip,
        lastHostname: d.hostname,
        lastConnectionType: d.connectionType,
      );
    }

    await _persist();
  }

  bool isNewDevice(String mac) {
    return !knownMacs.contains(mac.toUpperCase());
  }

  DateTime? getFirstSeen(String mac) => firstSeenAt[mac.toUpperCase()];

  String? getCustomName(String mac) => customNames[mac.toUpperCase()];

  BlockedDeviceMeta? getBlockedMeta(String mac) => blockedMeta[mac.toUpperCase()];

  List<DeviceHistoryEntry> getHistorySorted({Set<String> excludeMacs = const {}}) {
    final upperExcluded = excludeMacs.map((e) => e.toUpperCase()).toSet();
    final list = history.values
        .where((e) => !upperExcluded.contains(e.mac.toUpperCase()))
        .toList();
    list.sort((a, b) => b.lastSeenAt.compareTo(a.lastSeenAt));
    return list;
  }

  Future<void> clearHistory() async {
    history.clear();
    await _persist();
  }

  Future<void> markKnown(String mac) async {
    final key = mac.toUpperCase();
    knownMacs.add(key);
    firstSeenAt.putIfAbsent(key, () => DateTime.now());
    await _persist();
  }

  Future<void> setCustomName(String mac, String name) async {
    final key = mac.toUpperCase();
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      customNames.remove(key);
    } else {
      customNames[key] = trimmed;
    }
    knownMacs.add(key);
    await _persist();
  }

  Future<void> recordBlocked(String mac, {String? name}) async {
    final key = mac.toUpperCase();
    blockedMeta[key] = BlockedDeviceMeta(
      mac: key,
      blockedAt: DateTime.now(),
      savedName: name ?? customNames[key],
    );
    await _persist();
  }

  Future<void> removeBlocked(String mac) async {
    blockedMeta.remove(mac.toUpperCase());
    await _persist();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyInitialized, _hasBaseline);
    await prefs.setStringList(_keyKnownMacs, knownMacs.toList());
    await prefs.setString(
      _keyFirstSeen,
      jsonEncode(firstSeenAt.map((k, v) => MapEntry(k, v.toIso8601String()))),
    );
    await prefs.setString(_keyCustomNames, jsonEncode(customNames));
    await prefs.setString(
      _keyBlockedMeta,
      jsonEncode(blockedMeta.map((k, v) => MapEntry(k, v.toJson()))),
    );
    await prefs.setString(
      _keyHistory,
      jsonEncode(history.map((k, v) => MapEntry(k, v.toJson()))),
    );
  }
}
