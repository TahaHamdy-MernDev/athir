import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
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
      onRefresh: c.refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          Row(
            children: [
              const Text(
                'الأجهزة',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AthirColors.textPrimary,
                ),
              ),
              const Spacer(),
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
                  blockedCount > 0 ? 'المحظورة ($blockedCount)' : 'المحظورة',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Search box
          TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              prefixIcon: Icon(
                Icons.search_rounded,
                size: 20,
                color: AthirColors.textMuted,
              ),
              hintText: 'ابحث بالاسم أو MAC أو IP',
            ),
          ),
          const SizedBox(height: 12),

          // Filter pills
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _FilterChip(
                  label: 'الكل ${active.length}',
                  selected: _filter == _DeviceFilter.all,
                  onTap: () => setState(() => _filter = _DeviceFilter.all),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: '5 جيجا',
                  selected: _filter == _DeviceFilter.wifi5,
                  onTap: () => setState(() => _filter = _DeviceFilter.wifi5),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: '2.4 جيجا',
                  selected: _filter == _DeviceFilter.wifi24,
                  onTap: () => setState(() => _filter = _DeviceFilter.wifi24),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: 'سلكي',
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
              title: 'جديد',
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
                          child: const Icon(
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
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: AthirColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${AthirStrings.connectionTypeLabel(device.connectionType)}${device.isRandomizedMac ? ' · MAC عشوائي' : ' · ${device.ip}'}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AthirColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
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
                                side: const BorderSide(
                                  color: AthirColors.dangerBorder,
                                ),
                                backgroundColor: AthirColors.dangerBg,
                              ),
                              child: const Text('احظر'),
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
                              side: const BorderSide(color: AthirColors.accent),
                            ),
                            child: const Text('أعرفه'),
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
            title: 'متصلة الآن',
            count: knownOnes.length,
            badgeColor: AthirColors.accent,
          ),
          const SizedBox(height: 10),
          if (knownOnes.isEmpty)
            const AthirCard(
              padding: EdgeInsets.all(20),
              child: Center(
                child: Text(
                  'لا توجد أجهزة مطابقة للبحث.',
                  style: TextStyle(fontSize: 13, color: AthirColors.textMuted),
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
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AthirColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${AthirStrings.connectionTypeLabel(device.connectionType)} · ${device.ip}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AthirColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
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
      const SnackBar(content: Text('تم حفظ اسم الجهاز واعتماده.')),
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
            const AthirBackBar(parentLabel: 'الأجهزة'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                children: [
                  Text(
                    c.displayNameForDevice(d),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: AthirColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AthirStrings.relativeTimeArabic(firstSeen),
                    style: const TextStyle(
                      fontSize: 13,
                      color: AthirColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 20),

                  const Text(
                    'اسم الجهاز (يُحفظ في التطبيق فقط)',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AthirColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      hintText: 'أضف اسماً',
                    ),
                  ),
                  const SizedBox(height: 18),

                  AthirCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        _DetailRow(
                          label: 'الشبكة',
                          value: AthirStrings.connectionTypeLabel(d.connectionType),
                        ),
                        const Divider(height: 1),
                        _DetailRow(
                          label: 'عنوان IP',
                          value: d.ip,
                          isMono: true,
                        ),
                        const Divider(height: 1),
                        _DetailRow(
                          label: 'عنوان MAC',
                          value: d.mac,
                          isMono: true,
                        ),
                        const Divider(height: 1),
                        _DetailRow(
                          label: 'نوع MAC',
                          value: d.isRandomizedMac
                              ? 'عشوائي (Random)'
                              : 'ثابت (Hardware)',
                        ),
                      ],
                    ),
                  ),

                  if (d.isRandomizedMac) ...[
                    const SizedBox(height: 12),
                    const AthirCard(
                      color: AthirColors.surfaceElevated,
                      padding: EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 18,
                            color: AthirColors.textMuted,
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'الهواتف الحديثة تستخدم MAC عشوائي للخصوصية، فقد يكون جهازاً تعرفه.',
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
                    child: const Text('هذا جهازي · احفظ الاسم'),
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
                        side: const BorderSide(color: AthirColors.dangerBorder),
                      ),
                      child: const Text('احظر الجهاز'),
                    )
                  else
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: Text(
                          'الأجهزة السلكية لا تُحظر عبر فلتر الواي فاي.',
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
            style: const TextStyle(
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
                  : const TextStyle(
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
        const SnackBar(content: Text('تم حظر الجهاز من الواي فاي.')),
      );
      Navigator.of(context).popUntil((route) => route.isFirst);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.controller.errorMessage ?? 'تعذر حظر الجهاز.',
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
            const AthirBackBar(parentLabel: 'الأجهزة'),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'حظر هذا الجهاز؟',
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
                            style: const TextStyle(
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
                    const Text(
                      '• سيفقد الجهاز الاتصال بالواي فاي فوراً.',
                      style: TextStyle(
                        fontSize: 14,
                        color: AthirColors.textMuted,
                        height: 1.7,
                      ),
                    ),
                    const Text(
                      '• تقدر ترفع الحظر في أي وقت من قائمة المحظورة.',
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
                          : const Text('احظر الجهاز'),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed:
                          _submitting ? null : () => Navigator.of(context).pop(),
                      child: const Text('إلغاء'),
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
                const AthirBackBar(parentLabel: 'الأجهزة'),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    children: [
                      const Text(
                        'الأجهزة المحظورة',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: AthirColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'هذه الأجهزة لا تستطيع الاتصال بالواي فاي.',
                        style: TextStyle(
                          fontSize: 14,
                          color: AthirColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (entries.isEmpty)
                        const AthirCard(
                          padding: EdgeInsets.all(24),
                          child: Center(
                            child: Text(
                              'لا توجد أجهزة محظورة حالياً.',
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
                                              style: const TextStyle(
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
                                                ScaffoldMessenger.of(context)
                                                    .showSnackBar(
                                                  SnackBar(
                                                    content: Text(
                                                      ok
                                                          ? 'تم رفع الحظر عن الجهاز.'
                                                          : (controller
                                                                  .errorMessage ??
                                                              'تعذر رفع الحظر.'),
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
                                        child: const Text('رفع الحظر'),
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
                                ? '${AthirStrings.relativeTimeArabic(firstMeta.blockedAt, isBlocked: true)}. '
                                : '';
                            return Text(
                              '$timeHintلو ظهر اسم تعرفه، ارفع الحظر عنه.',
                              style: const TextStyle(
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
