import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/l10n/router_error_text.dart';
import 'error_report_screen.dart';
import '../../core/theme/app_theme.dart';
import '../../router/router_models.dart';
import '../../state/router_controller.dart';
import '../widgets/brand_widgets.dart';

enum _DeviceFilter { all, wifi5, wifi24, wired }

/// Screen 07 · Devices (الأجهزة).
class DevicesTab extends StatefulWidget {
  const DevicesTab({super.key, required this.controller});

  final RouterController controller;

  @override
  State<DevicesTab> createState() => _DevicesTabState();
}

class _DevicesTabState extends State<DevicesTab> {
  final TextEditingController _searchController = TextEditingController();
  _DeviceFilter _filter = _DeviceFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<ConnectedDevice> _applyFilter(List<ConnectedDevice> all) {
    final q = _searchController.text.trim().toLowerCase();
    return all.where((d) {
      if (_filter == _DeviceFilter.wifi5 &&
          d.connectionType != DeviceConnectionType.wifi5) {
        return false;
      }
      if (_filter == _DeviceFilter.wifi24 &&
          d.connectionType != DeviceConnectionType.wifi24) {
        return false;
      }
      if (_filter == _DeviceFilter.wired &&
          d.connectionType != DeviceConnectionType.wired) {
        return false;
      }
      if (q.isEmpty) return true;
      final name = widget.controller.displayNameForDevice(d).toLowerCase();
      return name.contains(q) ||
          d.mac.toLowerCase().contains(q) ||
          d.ip.toLowerCase().contains(q) ||
          d.hostname.toLowerCase().contains(q);
    }).toList();
  }

  void _openDetails(ConnectedDevice device) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DeviceDetailScreen(
          controller: widget.controller,
          device: device,
        ),
      ),
    );
  }

  void _openBlockConfirm(ConnectedDevice device) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlockConfirmScreen(
          controller: widget.controller,
          device: device,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final snap = c.snapshot;
    if (snap == null) return const SizedBox.shrink();

    final active = c.activeDevices;
    final filtered = _applyFilter(active);
    final newOnes = filtered.where((d) => c.metaStore.isNewDevice(d.mac)).toList();
    final knownOnes = filtered.where((d) => !c.metaStore.isNewDevice(d.mac)).toList();
    final blockedCount = snap.macFilter.entries.length;

    return RefreshIndicator(
      color: AthirColors.accent,
      backgroundColor: AthirColors.surface,
      onRefresh: c.refreshDevices,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          Row(
            children: [
              Text(
                AthirStrings.tr('الأجهزة', 'Devices'),
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AthirColors.textPrimary,
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: AthirStrings.tr('سجل الأجهزة', 'Device history'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => DeviceHistoryScreen(controller: c),
                  ),
                ),
                icon: Icon(
                  Icons.history_rounded,
                  size: 22,
                  color: AthirColors.textMuted,
                ),
              ),
              const SizedBox(width: 4),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => BlockedListScreen(controller: c),
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                icon: const Icon(Icons.block_rounded, size: 16),
                label: Text(
                  blockedCount > 0
                      ? AthirStrings.tr(
                          'المحظورة ($blockedCount)',
                          'Blocked ($blockedCount)',
                        )
                      : AthirStrings.tr('المحظورة', 'Blocked'),
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (c.snapshot?.isSectionStale('devices') == true) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AthirColors.warning.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AthirColors.warning.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded, size: 18, color: AthirColors.warning),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      AthirStrings.tr(
                        'تعذر تحديث قائمة الأجهزة — يتم عرض آخر قائمة محفوظة. اسحب للتحديث.',
                        'Could not refresh devices — showing last saved list. Pull to refresh.',
                      ),
                      style: TextStyle(fontSize: 12, color: AthirColors.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Search box
          TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: Icon(
                Icons.search_rounded,
                size: 20,
                color: AthirColors.textMuted,
              ),
              hintText: AthirStrings.tr(
                'ابحث بالاسم أو MAC أو IP',
                'Search by name, MAC, or IP',
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Filter pills
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _FilterChip(
                  label: AthirStrings.tr(
                    'الكل ${active.length}',
                    'All ${active.length}',
                  ),
                  selected: _filter == _DeviceFilter.all,
                  onTap: () => setState(() => _filter = _DeviceFilter.all),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: AthirStrings.tr('5 جيجا', '5 GHz'),
                  selected: _filter == _DeviceFilter.wifi5,
                  onTap: () => setState(() => _filter = _DeviceFilter.wifi5),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: AthirStrings.tr('2.4 جيجا', '2.4 GHz'),
                  selected: _filter == _DeviceFilter.wifi24,
                  onTap: () => setState(() => _filter = _DeviceFilter.wifi24),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: AthirStrings.tr('سلكي', 'Wired'),
                  selected: _filter == _DeviceFilter.wired,
                  onTap: () => setState(() => _filter = _DeviceFilter.wired),
                ),
              ],
            ),
          ),

          // New devices section
          if (newOnes.isNotEmpty) ...[
            const SizedBox(height: 20),
            AthirSectionHeader(
              title: AthirStrings.tr('جديد', 'New'),
              count: newOnes.length,
              badgeColor: AthirColors.warning,
            ),
            const SizedBox(height: 10),
            for (final device in newOnes) ...[
              AthirCard(
                onTap: () => _openDetails(device),
                borderColor: AthirColors.warning.withValues(alpha: 0.45),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AthirColors.warningSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.device_unknown_rounded,
                            color: AthirColors.warning,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                c.displayNameForDevice(device),
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: AthirColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${AthirStrings.connectionTypeLabel(device.connectionType)}${device.isRandomizedMac ? AthirStrings.tr(' · MAC عشوائي', ' · Random MAC') : ' · ${device.ip}'}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AthirColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: AthirColors.textMuted,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        if (device.connectionType != DeviceConnectionType.wired) ...[
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _openBlockConfirm(device),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 38),
                                foregroundColor: AthirColors.danger,
                                side: BorderSide(
                                  color: AthirColors.dangerBorder,
                                ),
                                backgroundColor: AthirColors.dangerBg,
                              ),
                              child: Text(AthirStrings.tr('احظر', 'Block')),
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => c.markDeviceKnown(device.mac),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 38),
                              foregroundColor: AthirColors.accent,
                              side: BorderSide(color: AthirColors.accent),
                            ),
                            child: Text(AthirStrings.tr('أعرفه', 'Trust')),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],

          // Connected devices section
          const SizedBox(height: 20),
          AthirSectionHeader(
            title: AthirStrings.tr('متصلة الآن', 'Connected now'),
            count: knownOnes.length,
            badgeColor: AthirColors.accent,
          ),
          const SizedBox(height: 10),
          if (knownOnes.isEmpty)
            AthirCard(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: Text(
                  AthirStrings.tr(
                    'لا توجد أجهزة مطابقة للبحث.',
                    'No devices match your search.',
                  ),
                  style: TextStyle(
                    fontSize: 13,
                    color: AthirColors.textMuted,
                  ),
                ),
              ),
            )
          else
            AthirCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < knownOnes.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    _DeviceRow(
                      device: knownOnes[i],
                      displayName: c.displayNameForDevice(knownOnes[i]),
                      onTap: () => _openDetails(knownOnes[i]),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AthirColors.accentSoft : AthirColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AthirColors.accent : AthirColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? AthirColors.accent : AthirColors.textMuted,
          ),
        ),
      ),
    );
  }
}

class _DeviceRow extends StatelessWidget {
  const _DeviceRow({
    required this.device,
    required this.displayName,
    required this.onTap,
  });

  final ConnectedDevice device;
  final String displayName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final icon = switch (device.connectionType) {
      DeviceConnectionType.wired => Icons.settings_ethernet_rounded,
      DeviceConnectionType.wifi5 => Icons.wifi_rounded,
      DeviceConnectionType.wifi24 => Icons.wifi_2_bar_rounded,
    };

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AthirColors.surfaceElevated,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 19, color: AthirColors.textMuted),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AthirColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${AthirStrings.connectionTypeLabel(device.connectionType)} · ${device.ip}',
                    style: TextStyle(
                      fontSize: 12,
                      color: AthirColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: AthirColors.textMuted,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

/// Screen 08 · Device Details (تفاصيل الجهاز).
class DeviceDetailScreen extends StatefulWidget {
  const DeviceDetailScreen({
    super.key,
    required this.controller,
    required this.device,
  });

  final RouterController controller;
  final ConnectedDevice device;

  @override
  State<DeviceDetailScreen> createState() => _DeviceDetailScreenState();
}

class _DeviceDetailScreenState extends State<DeviceDetailScreen> {
  late final TextEditingController _nameController;

  @override
  void initState() {
    super.initState();
    final saved = widget.controller.metaStore.getCustomName(widget.device.mac);
    _nameController = TextEditingController(text: saved ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _saveNameAndTrust() async {
    await widget.controller.renameDevice(
      widget.device.mac,
      _nameController.text,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AthirStrings.tr(
            'تم حفظ اسم الجهاز واعتماده.',
            'Device name saved and trusted.',
          ),
        ),
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final d = widget.device;
    final firstSeen = c.metaStore.getFirstSeen(d.mac);
    final isWired = d.connectionType == DeviceConnectionType.wired;

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AthirBackBar(parentLabel: AthirStrings.tr('الأجهزة', 'Devices')),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                children: [
                  Text(
                    c.displayNameForDevice(d),
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: AthirColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AthirStrings.relativeTime(firstSeen),
                    style: TextStyle(
                      fontSize: 13,
                      color: AthirColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 20),

                  Text(
                    AthirStrings.tr(
                      'اسم الجهاز (يُحفظ في التطبيق فقط)',
                      'Nickname (stored on this device only)',
                    ),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AthirColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _nameController,
                    decoration: InputDecoration(
                      hintText: AthirStrings.tr('أضف اسماً', 'Add a name'),
                    ),
                  ),
                  const SizedBox(height: 18),

                  AthirCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        _DetailRow(
                          label: AthirStrings.tr('الشبكة', 'Network'),
                          value: AthirStrings.connectionTypeLabel(d.connectionType),
                        ),
                        const Divider(height: 1),
                        _DetailRow(
                          label: AthirStrings.tr('عنوان IP', 'IP address'),
                          value: d.ip,
                          isMono: true,
                        ),
                        const Divider(height: 1),
                        _DetailRow(
                          label: AthirStrings.tr('عنوان MAC', 'MAC address'),
                          value: d.mac,
                          isMono: true,
                        ),
                        const Divider(height: 1),
                        _DetailRow(
                          label: AthirStrings.tr('نوع MAC', 'MAC type'),
                          value: d.isRandomizedMac
                              ? AthirStrings.tr('عشوائي (Random)', 'Randomized')
                              : AthirStrings.tr('ثابت (Hardware)', 'Hardware'),
                        ),
                      ],
                    ),
                  ),

                  if (c.wifiStatsForDevice(d.mac) != null) ...[
                    const SizedBox(height: 12),
                    _DeviceWifiSignalCard(stats: c.wifiStatsForDevice(d.mac)!),
                  ],

                  if (d.isRandomizedMac) ...[
                    const SizedBox(height: 12),
                    AthirCard(
                      color: AthirColors.surfaceElevated,
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 18,
                            color: AthirColors.textMuted,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              AthirStrings.tr(
                                'الهواتف الحديثة تستخدم MAC عشوائي للخصوصية، فقد يكون جهازاً تعرفه.',
                                'Modern phones use a random MAC for privacy, so this may be a device you know.',
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                color: AthirColors.textMuted,
                                height: 1.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 16),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(
                    onPressed: _saveNameAndTrust,
                    child: Text(
                      AthirStrings.tr(
                        'هذا جهازي · احفظ الاسم',
                        'My device · Save name',
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (!isWired)
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => BlockConfirmScreen(
                            controller: c,
                            device: d,
                          ),
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        foregroundColor: AthirColors.danger,
                        backgroundColor: AthirColors.dangerBg,
                        side: BorderSide(color: AthirColors.dangerBorder),
                      ),
                      child: Text(
                        AthirStrings.tr('احظر الجهاز', 'Block device'),
                      ),
                    )
                  else
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          AthirStrings.tr(
                            'الأجهزة السلكية لا تُحظر عبر فلتر الواي فاي.',
                            'Wired devices cannot be blocked via Wi-Fi MAC filter.',
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            color: AthirColors.textMuted,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.isMono = false,
  });

  final String label;
  final String value;
  final bool isMono;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: AthirColors.textMuted,
            ),
          ),
          const Spacer(),
          Directionality(
            textDirection: isMono ? TextDirection.ltr : TextDirection.rtl,
            child: Text(
              value,
              style: isMono
                  ? AthirTheme.mono(size: 13, weight: FontWeight.w500)
                  : TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AthirColors.textPrimary,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Screen 09 · Block Confirm (حظر هذا الجهاز؟).
class BlockConfirmScreen extends StatefulWidget {
  const BlockConfirmScreen({
    super.key,
    required this.controller,
    required this.device,
  });

  final RouterController controller;
  final ConnectedDevice device;

  @override
  State<BlockConfirmScreen> createState() => _BlockConfirmScreenState();
}

class _BlockConfirmScreenState extends State<BlockConfirmScreen> {
  bool _submitting = false;

  Future<void> _confirmBlock() async {
    setState(() => _submitting = true);
    final name = widget.controller.displayNameForDevice(widget.device);
    final ok = await widget.controller.setMacBlocked(
      widget.device.mac,
      block: true,
      deviceName: name == 'جهاز غير معروف' ? null : name,
    );
    if (!mounted) return;
    setState(() => _submitting = false);

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AthirStrings.tr(
              'تم حظر الجهاز من الواي فاي.',
              'Device blocked from Wi-Fi.',
            ),
          ),
        ),
      );
      Navigator.of(context).popUntil((route) => route.isFirst);
    } else {
      final err = widget.controller.lastError;
      if (err != null && err.isReportableServerError) {
        await ErrorReportScreen.open(
          context,
          error: err,
          action: 'blockMac',
          firmwareVersion: widget.controller.snapshot?.vitals.softwareVersion,
        );
        return;
      }
      final friendly = err != null ? friendlyErrorFor(err.code, statusCode: err.statusCode) : null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendly?.title ??
                AthirStrings.tr('تعذر حظر الجهاز.', 'Failed to block device.'),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.controller.displayNameForDevice(widget.device);

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AthirBackBar(parentLabel: AthirStrings.tr('الأجهزة', 'Devices')),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      AthirStrings.tr('حظر هذا الجهاز؟', 'Block this device?'),
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: AthirColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 18),
                    AthirCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AthirColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              widget.device.mac,
                              style: AthirTheme.mono(
                                size: 13,
                                color: AthirColors.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      AthirStrings.tr(
                        '• سيفقد الجهاز الاتصال بالواي فاي فوراً.',
                        '• The device will lose Wi-Fi access immediately.',
                      ),
                      style: TextStyle(
                        fontSize: 14,
                        color: AthirColors.textMuted,
                        height: 1.7,
                      ),
                    ),
                    Text(
                      AthirStrings.tr(
                        '• تقدر ترفع الحظر في أي وقت من قائمة المحظورة.',
                        '• You can unblock it anytime from the Blocked list.',
                      ),
                      style: TextStyle(
                        fontSize: 14,
                        color: AthirColors.textMuted,
                        height: 1.7,
                      ),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: _submitting ? null : _confirmBlock,
                      style: FilledButton.styleFrom(
                        backgroundColor: AthirColors.danger,
                        foregroundColor: Colors.white,
                      ),
                      child: _submitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              AthirStrings.tr('احظر الجهاز', 'Block device'),
                            ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed:
                          _submitting ? null : () => Navigator.of(context).pop(),
                      child: Text(AthirStrings.tr('إلغاء', 'Cancel')),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Screen 10 · Blocked List (الأجهزة المحظورة).
class BlockedListScreen extends StatelessWidget {
  const BlockedListScreen({super.key, required this.controller});

  final RouterController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final entries = controller.snapshot?.macFilter.entries ?? const [];

        return Scaffold(
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AthirBackBar(parentLabel: AthirStrings.tr('الأجهزة', 'Devices')),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    children: [
                      Text(
                        AthirStrings.tr('الأجهزة المحظورة', 'Blocked devices'),
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: AthirColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        AthirStrings.tr(
                          'هذه الأجهزة لا تستطيع الاتصال بالواي فاي.',
                          'These devices cannot connect to Wi-Fi.',
                        ),
                        style: TextStyle(
                          fontSize: 14,
                          color: AthirColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (entries.isEmpty)
                        AthirCard(
                          padding: const EdgeInsets.all(24),
                          child: Center(
                            child: Text(
                              AthirStrings.tr(
                                'لا توجد أجهزة محظورة حالياً.',
                                'No blocked devices right now.',
                              ),
                              style: TextStyle(
                                fontSize: 14,
                                color: AthirColors.textMuted,
                              ),
                            ),
                          ),
                        )
                      else ...[
                        AthirCard(
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: [
                              for (var i = 0; i < entries.length; i++) ...[
                                if (i > 0) const Divider(height: 1),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 14,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              controller.displayNameForBlockedMac(
                                                entries[i],
                                              ),
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: AthirColors.textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Directionality(
                                              textDirection: TextDirection.ltr,
                                              child: Text(
                                                entries[i],
                                                style: AthirTheme.mono(
                                                  size: 12,
                                                  color: AthirColors.textMuted,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      OutlinedButton(
                                        onPressed: controller.isBusy
                                            ? null
                                            : () async {
                                                final ok = await controller
                                                    .setMacBlocked(
                                                  entries[i],
                                                  block: false,
                                                );
                                                if (!context.mounted) return;
                                                if (ok) {
                                                  ScaffoldMessenger.of(context)
                                                      .showSnackBar(
                                                    SnackBar(
                                                      content: Text(
                                                        AthirStrings.tr(
                                                          'تم رفع الحظر عن الجهاز.',
                                                          'Device unblocked.',
                                                        ),
                                                      ),
                                                    ),
                                                  );
                                                  return;
                                                }
                                                final err = controller.lastError;
                                                if (err != null &&
                                                    err.isReportableServerError) {
                                                  await ErrorReportScreen.open(
                                                    context,
                                                    error: err,
                                                    action: 'unblockMac',
                                                    firmwareVersion: controller
                                                        .snapshot
                                                        ?.vitals
                                                        .softwareVersion,
                                                  );
                                                  return;
                                                }
                                                final friendly = err != null
                                                    ? friendlyErrorFor(
                                                        err.code,
                                                        statusCode:
                                                            err.statusCode,
                                                      )
                                                    : null;
                                                ScaffoldMessenger.of(context)
                                                    .showSnackBar(
                                                  SnackBar(
                                                    content: Text(
                                                      friendly?.title ??
                                                          AthirStrings.tr(
                                                            'تعذر رفع الحظر.',
                                                            'Failed to unblock.',
                                                          ),
                                                    ),
                                                  ),
                                                );
                                              },
                                        style: OutlinedButton.styleFrom(
                                          minimumSize: const Size(0, 36),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                          ),
                                        ),
                                        child: Text(
                                          AthirStrings.tr(
                                            'رفع الحظر',
                                            'Unblock',
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Builder(
                          builder: (_) {
                            final firstMeta = controller.metaStore
                                .getBlockedMeta(entries.first);
                            final timeHint = firstMeta != null
                                ? '${AthirStrings.relativeTime(firstMeta.blockedAt, isBlocked: true)}. '
                                : '';
                            return Text(
                              '$timeHint${AthirStrings.tr('لو ظهر اسم تعرفه، ارفع الحظر عنه.', 'If you recognize a device, unblock it.')}',
                              style: TextStyle(
                                fontSize: 12,
                                color: AthirColors.textMuted,
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DeviceWifiSignalCard extends StatelessWidget {
  const _DeviceWifiSignalCard({required this.stats});

  final DeviceWifiStats stats;

  String _formatUptime(int seconds) {
    if (seconds < 60) {
      return AthirStrings.tr('$seconds ثانية', '${seconds}s');
    }
    final mins = seconds ~/ 60;
    if (mins < 60) {
      return AthirStrings.tr('$mins دقيقة', '${mins}m');
    }
    final hrs = mins ~/ 60;
    final remMins = mins % 60;
    if (hrs < 24) {
      return AthirStrings.tr('$hrs س $remMins د', '${hrs}h ${remMins}m');
    }
    final days = hrs ~/ 24;
    final remHrs = hrs % 24;
    return AthirStrings.tr('$days يوم $remHrs س', '${days}d ${remHrs}h');
  }

  @override
  Widget build(BuildContext context) {
    final signalColor = stats.isSignalStrong
        ? AthirColors.success
        : (stats.isSignalFair ? AthirColors.warning : AthirColors.danger);
    final signalLabel = stats.isSignalStrong
        ? AthirStrings.tr('إشارة ممتازة', 'Strong signal')
        : (stats.isSignalFair
            ? AthirStrings.tr('إشارة جيدة', 'Fair signal')
            : AthirStrings.tr('إشارة ضعيفة', 'Weak signal'));

    return AthirCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.network_wifi_rounded, size: 18, color: signalColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AthirStrings.tr('إشارة وسرعة الربط', 'Wi-Fi link & signal'),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AthirColors.textPrimary,
                  ),
                ),
              ),
              AthirPill(label: signalLabel, color: signalColor, dot: true),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: AthirColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AthirStrings.tr('سرعة الاستقبال (Rx)', 'Rx Link Rate'),
                        style: TextStyle(fontSize: 11, color: AthirColors.textMuted),
                      ),
                      const SizedBox(height: 4),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          '${stats.rxRateMbps} Mbps',
                          style: AthirTheme.mono(
                            size: 15,
                            weight: FontWeight.w700,
                            color: AthirColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: AthirColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AthirStrings.tr('سرعة الإرسال (Tx)', 'Tx Link Rate'),
                        style: TextStyle(fontSize: 11, color: AthirColors.textMuted),
                      ),
                      const SizedBox(height: 4),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          '${stats.txRateMbps} Mbps',
                          style: AthirTheme.mono(
                            size: 15,
                            weight: FontWeight.w700,
                            color: AthirColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _DetailRow(
            label: AthirStrings.tr('قوة الإشارة (RSSI)', 'Signal (RSSI)'),
            value: '\u200E${stats.rssiDbm} dBm',
          ),
          if (stats.snrDb != null) ...[
            const Divider(height: 16),
            _DetailRow(
              label: AthirStrings.tr('نسبة الإشارة (SNR)', 'SNR'),
              value: '\u200E${stats.snrDb} dB',
            ),
          ],
          const Divider(height: 16),
          _DetailRow(
            label: AthirStrings.tr('مدة الاتصال', 'Connected for'),
            value: _formatUptime(stats.uptimeSeconds),
          ),
          if (stats.workingMode.isNotEmpty) ...[
            const Divider(height: 16),
            _DetailRow(
              label: AthirStrings.tr('نمط الواي فاي', 'Wi-Fi mode'),
              value: stats.workingMode.toUpperCase(),
            ),
          ],
        ],
      ),
    );
  }
}

/// Device History screen showing previously seen devices (offline) sorted by last seen.
class DeviceHistoryScreen extends StatelessWidget {
  const DeviceHistoryScreen({super.key, required this.controller});

  final RouterController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final activeMacs =
            controller.activeDevices.map((d) => d.mac.toUpperCase()).toSet();
        final routerOffline = (controller.snapshot?.devices ?? const [])
            .where((d) => !d.active && !activeMacs.contains(d.mac.toUpperCase()))
            .toList();
        final routerOfflineMacs =
            routerOffline.map((d) => d.mac.toUpperCase()).toSet();
        final localPast = controller.metaStore.getHistorySorted(
          excludeMacs: {...activeMacs, ...routerOfflineMacs},
        );
        final isEmpty = routerOffline.isEmpty && localPast.isEmpty;

        return Scaffold(
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AthirBackBar(
                  parentLabel: AthirStrings.tr('الأجهزة', 'Devices'),
                  trailing: localPast.isEmpty
                      ? null
                      : TextButton(
                          onPressed: controller.clearDeviceHistory,
                          child: Text(
                            AthirStrings.tr('مسح السجل', 'Clear'),
                            style: TextStyle(color: AthirColors.danger),
                          ),
                        ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    children: [
                      Text(
                        AthirStrings.tr('سجل الأجهزة', 'Device history'),
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: AthirColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        AthirStrings.tr(
                          'الأجهزة غير المتصلة حالياً من الراوتر وسجل التطبيق.',
                          'Offline devices reported by the router and local history.',
                        ),
                        style: TextStyle(
                          fontSize: 14,
                          color: AthirColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (isEmpty)
                        AthirCard(
                          padding: const EdgeInsets.all(24),
                          child: Center(
                            child: Text(
                              AthirStrings.tr(
                                'لا توجد أجهزة سابقة مسجّلة حتى الآن.',
                                'No offline history recorded yet.',
                              ),
                              style: TextStyle(
                                fontSize: 14,
                                color: AthirColors.textMuted,
                              ),
                            ),
                          ),
                        ),
                      if (routerOffline.isNotEmpty) ...[
                        AthirSectionHeader(
                          title: AthirStrings.tr(
                            'غير متصلة (من الراوتر)',
                            'Offline (from router)',
                          ),
                          count: routerOffline.length,
                          badgeColor: AthirColors.textMuted,
                        ),
                        const SizedBox(height: 10),
                        AthirCard(
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: [
                              for (var i = 0; i < routerOffline.length; i++) ...[
                                if (i > 0) const Divider(height: 1),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 14,
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 38,
                                        height: 38,
                                        decoration: BoxDecoration(
                                          color: AthirColors.surfaceElevated,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Icon(
                                          Icons.router_outlined,
                                          size: 19,
                                          color: AthirColors.textMuted,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              controller.displayNameForDevice(
                                                routerOffline[i],
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: AthirColors.textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${AthirStrings.connectionTypeLabel(routerOffline[i].connectionType)}${routerOffline[i].ip.isNotEmpty ? ' · ${routerOffline[i].ip}' : ''}',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: AthirColors.textMuted,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Directionality(
                                              textDirection: TextDirection.ltr,
                                              child: Text(
                                                routerOffline[i].mac,
                                                style: AthirTheme.mono(
                                                  size: 11,
                                                  color: AthirColors.textMuted,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      AthirPill(
                                        label: AthirStrings.tr(
                                          'أوفلاين',
                                          'Offline',
                                        ),
                                        color: AthirColors.textMuted,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],
                      if (localPast.isNotEmpty) ...[
                        AthirSectionHeader(
                          title: AthirStrings.tr(
                            'سجل التطبيق المحلي',
                            'Local app history',
                          ),
                          count: localPast.length,
                          badgeColor: AthirColors.accent,
                        ),
                        const SizedBox(height: 10),
                        AthirCard(
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: [
                              for (var i = 0; i < localPast.length; i++) ...[
                                if (i > 0) const Divider(height: 1),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 14,
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 38,
                                        height: 38,
                                        decoration: BoxDecoration(
                                          color: AthirColors.surfaceElevated,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Icon(
                                          Icons.history_rounded,
                                          size: 19,
                                          color: AthirColors.textMuted,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              controller.displayNameForHistory(
                                                localPast[i],
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: AthirColors.textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${AthirStrings.connectionTypeLabel(localPast[i].lastConnectionType)} · ${AthirStrings.relativeTime(localPast[i].lastSeenAt)}',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: AthirColors.textMuted,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Directionality(
                                              textDirection: TextDirection.ltr,
                                              child: Text(
                                                localPast[i].mac,
                                                style: AthirTheme.mono(
                                                  size: 11,
                                                  color: AthirColors.textMuted,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
