import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../router/router_models.dart';
import '../../state/router_controller.dart';
import '../widgets/brand_widgets.dart';
import 'security_audit_screen.dart';
import 'share_qr_screen.dart';
import 'speed_test_screen.dart';

/// Screen 03 · Overview (الرئيسية) with Fiber Range Gauge Card + full reference ranges in sheet.
class OverviewTab extends StatelessWidget {
  const OverviewTab({
    super.key,
    required this.controller,
    required this.onOpenDevicesTab,
  });

  final RouterController controller;
  final VoidCallback onOpenDevicesTab;

  void _openApplying(BuildContext context, List<AuditFixId> ids) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ApplyingFixesScreen(
          controller: controller,
          fixIds: ids,
        ),
      ),
    );
  }

  ({String label, Color color, String hint}) _evalRx(double? rx) {
    if (rx == null) {
      return (
        label: AthirStrings.tr('غير متاح', 'Unavailable'),
        color: AthirColors.textMuted,
        hint: AthirStrings.tr(
          'تعذر قراءة إشارة الفايبر',
          'Could not read fiber signal',
        ),
      );
    }
    if (rx <= -12.0 && rx >= -25.0) {
      return (
        label: AthirStrings.tr('ممتاز', 'Optimal'),
        color: AthirColors.success,
        hint: AthirStrings.tr('إشارة قوية ومستقرة', 'Strong & stable signal'),
      );
    }
    if ((rx < -25.0 && rx >= -27.0) || (rx > -12.0 && rx <= -8.0)) {
      return (
        label: AthirStrings.tr('قريب من الحد', 'Borderline'),
        color: AthirColors.warning,
        hint: AthirStrings.tr(
          'الإشارة أضعف من المثالي',
          'Signal weaker than ideal',
        ),
      );
    }
    return (
      label: AthirStrings.tr('ضعيف', 'Weak'),
      color: AthirColors.danger,
      hint: AthirStrings.tr(
        'تحتاج مراجعة كابل الفايبر',
        'Check fiber cable connection',
      ),
    );
  }

  void _showLineDetailsSheet(BuildContext context, RouterSnapshot snap) {
    final opt = snap.optical;
    final vitals = snap.vitals;
    final rxInfo = _evalRx(opt.rxPowerDbm);
    final txOk = opt.isTxHealthy;
    final tempOk = opt.isTempHealthy;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AthirColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: AthirColors.border),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AthirColors.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Text(
                    AthirStrings.tr(
                      'تفاصيل خط الفايبر والراوتر',
                      'Fiber line & router details',
                    ),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AthirColors.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  AthirPill(
                    label: rxInfo.label,
                    color: rxInfo.color,
                    dot: true,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              AthirCard(
                color: AthirColors.bg,
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _SheetRow(
                      label: AthirStrings.tr(
                        'حالة الاتصال (ONT)',
                        'ONT status',
                      ),
                      normalRange: AthirStrings.tr(
                        'الطبيعي: O5 (متصل ومستقر)',
                        'Normal: O5 (connected & stable)',
                      ),
                      value: opt.ontStatus,
                      valueColor: opt.ontStatus.toUpperCase().contains('O5')
                          ? AthirColors.success
                          : AthirColors.warning,
                    ),
                    const Divider(height: 1),
                    _SheetRow(
                      label: AthirStrings.tr(
                        'قوة الاستقبال (RX)',
                        'RX power',
                      ),
                      normalRange: AthirStrings.tr(
                        'الطبيعي: -12 إلى -25 dBm',
                        'Normal: -12 to -25 dBm',
                      ),
                      value: opt.rxPowerDbm != null
                          ? '${opt.rxPowerDbm!.toStringAsFixed(2)} dBm'
                          : '—',
                      valueColor: rxInfo.color,
                    ),
                    const Divider(height: 1),
                    _SheetRow(
                      label: AthirStrings.tr(
                        'قوة الإرسال (TX)',
                        'TX power',
                      ),
                      normalRange: AthirStrings.tr(
                        'الطبيعي: 0.5 إلى 5.0 dBm',
                        'Normal: 0.5 to 5.0 dBm',
                      ),
                      value: opt.txPowerDbm != null
                          ? '${opt.txPowerDbm!.toStringAsFixed(2)} dBm'
                          : '—',
                      valueColor: opt.txPowerDbm == null
                          ? AthirColors.textMuted
                          : (txOk ? AthirColors.success : AthirColors.warning),
                    ),
                    const Divider(height: 1),
                    _SheetRow(
                      label: AthirStrings.tr(
                        'حرارة الفايبر',
                        'Fiber temperature',
                      ),
                      normalRange: AthirStrings.tr(
                        'الطبيعي: أقل من 65°C',
                        'Normal: below 65°C',
                      ),
                      value: opt.temperatureC != null
                          ? '${opt.temperatureC!.toStringAsFixed(1)}°C'
                          : '—',
                      valueColor: opt.temperatureC == null
                          ? AthirColors.textMuted
                          : (tempOk ? AthirColors.success : AthirColors.danger),
                    ),
                    if (opt.voltageMv != null) ...[
                      const Divider(height: 1),
                      _SheetRow(
                        label: AthirStrings.tr(
                          'الجهد (Voltage)',
                          'Voltage',
                        ),
                        normalRange: AthirStrings.tr(
                          'الطبيعي: 3000 إلى 3600 mV',
                          'Normal: 3000 to 3600 mV',
                        ),
                        value: '${opt.voltageMv!.toStringAsFixed(0)} mV',
                        valueColor: (opt.voltageMv! >= 3000 &&
                                opt.voltageMv! <= 3600)
                            ? AthirColors.success
                            : AthirColors.warning,
                      ),
                    ],
                    if (opt.biasCurrentMa != null) ...[
                      const Divider(height: 1),
                      _SheetRow(
                        label: AthirStrings.tr(
                          'تيار الليزر (Bias)',
                          'Laser bias current',
                        ),
                        normalRange: AthirStrings.tr(
                          'الطبيعي: 5 إلى 70 mA',
                          'Normal: 5 to 70 mA',
                        ),
                        value: '${opt.biasCurrentMa!.toStringAsFixed(1)} mA',
                        valueColor: (opt.biasCurrentMa! >= 5 &&
                                opt.biasCurrentMa! <= 70)
                            ? AthirColors.success
                            : AthirColors.warning,
                      ),
                    ],
                    if (vitals.cpuPercent != null ||
                        vitals.memoryPercent != null) ...[
                      const Divider(height: 1),
                      _SheetRow(
                        label: AthirStrings.tr(
                          'المعالج / الذاكرة',
                          'CPU / Memory',
                        ),
                        normalRange: AthirStrings.tr(
                          'الطبيعي: أقل من 80%',
                          'Normal: below 80%',
                        ),
                        value:
                            'CPU ${vitals.cpuPercent ?? '—'}% · RAM ${vitals.memoryPercent ?? '—'}%',
                        valueColor: AthirColors.textPrimary,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final snap = controller.snapshot;
    if (snap == null) return const SizedBox.shrink();

    final score = controller.securityScore;
    final pending = controller.pendingAuditItems;
    final activeCount = controller.activeDevices.length;
    final newCount = controller.newDevices.length;
    final primarySsid =
        snap.band5.ssid.isNotEmpty ? snap.band5.ssid : snap.band24.ssid;
    final scoreColor = score >= 80
        ? AthirColors.success
        : (score >= 60 ? AthirColors.warning : AthirColors.danger);

    final opt = snap.optical;
    final rxInfo = _evalRx(opt.rxPowerDbm);
    final tempColor = opt.temperatureC == null
        ? AthirColors.textMuted
        : (opt.isTempHealthy ? AthirColors.success : AthirColors.danger);
    final txColor = opt.txPowerDbm == null
        ? AthirColors.textMuted
        : (opt.isTxHealthy ? AthirColors.success : AthirColors.warning);

    return RefreshIndicator(
      color: AthirColors.accent,
      backgroundColor: AthirColors.surface,
      onRefresh: controller.refresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AthirTopBar(
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AthirPill(
                        label: AthirStrings.tr('متصل بالراوتر', 'Connected'),
                        color: AthirColors.success,
                        dot: true,
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: AthirStrings.tr('تحديث', 'Refresh'),
                        onPressed: controller.isBusy ? null : controller.refresh,
                        icon: controller.isBusy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Icon(
                                Icons.refresh_rounded,
                                size: 20,
                                color: AthirColors.textMuted,
                              ),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 1. Hero Security Score Card
                        AthirCard(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  SecurityAuditScreen(controller: controller),
                            ),
                          ),
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    pending.isEmpty
                                        ? Icons.verified_user_rounded
                                        : Icons.shield_outlined,
                                    color: scoreColor,
                                    size: 22,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    pending.isEmpty
                                        ? AthirStrings.tr(
                                            'شبكتك آمنة',
                                            'Your network is secure',
                                          )
                                        : AthirStrings.tr(
                                            'شبكتك تحتاج انتباهك',
                                            'Needs your attention',
                                          ),
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: AthirColors.textPrimary,
                                    ),
                                  ),
                                  const Spacer(),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: AthirColors.textMuted,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    AthirStrings.tr('الدرجة', 'Score'),
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: AthirColors.textMuted,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    '$score',
                                    style: AthirTheme.mono(
                                      size: 36,
                                      weight: FontWeight.w700,
                                      color: scoreColor,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '/ 100',
                                    style: AthirTheme.mono(
                                      size: 14,
                                      color: AthirColors.textMuted,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    AthirStrings.tr(
                                      '· آخر فحص الآن',
                                      '· Just checked',
                                    ),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AthirColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: score / 100,
                                  minHeight: 7,
                                  backgroundColor: AthirColors.surfaceElevated,
                                  valueColor:
                                      AlwaysStoppedAnimation<Color>(scoreColor),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),

                        // 2. Fiber Line Health Card — Range Gauge Bar (Design #1)
                        AthirCard(
                          onTap: () => _showLineDetailsSheet(context, snap),
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: rxInfo.color,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    AthirStrings.tr('حالة خط الفايبر', 'Fiber line health'),
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: AthirColors.textPrimary,
                                    ),
                                  ),
                                  const Spacer(),
                                  AthirPill(
                                    label: rxInfo.label,
                                    color: rxInfo.color,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    AthirStrings.tr(
                                      'قوة الاستقبال (RX)',
                                      'RX power',
                                    ),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AthirColors.textMuted,
                                    ),
                                  ),
                                  const Spacer(),
                                  Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      opt.rxPowerDbm != null
                                          ? '${opt.rxPowerDbm!.toStringAsFixed(1)} dBm'
                                          : '—',
                                      style: AthirTheme.mono(
                                        size: 20,
                                        weight: FontWeight.w700,
                                        color: rxInfo.color,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),

                              // Visual Range Gauge Bar (-30 to -8 dBm)
                              _FiberRangeGauge(rxDbm: opt.rxPowerDbm),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Text(
                                    AthirStrings.tr('الطبيعي: ', 'Normal: '),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AthirColors.textMuted,
                                    ),
                                  ),
                                  Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      '-12 .. -25 dBm',
                                      style: AthirTheme.mono(
                                        size: 11,
                                        color: AthirColors.textMuted,
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    rxInfo.hint,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      color: rxInfo.color,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              const Divider(height: 1),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: _MiniPillMetric(
                                      label: AthirStrings.tr('الإرسال TX', 'TX power'),
                                      value: opt.txPowerDbm != null
                                          ? '${opt.txPowerDbm!.toStringAsFixed(1)} dBm'
                                          : '—',
                                      valueColor: txColor,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _MiniPillMetric(
                                      label: AthirStrings.tr('الحرارة', 'Temp'),
                                      value: opt.temperatureC != null
                                          ? '${opt.temperatureC!.toStringAsFixed(0)}°C'
                                          : '—',
                                      valueColor: tempColor,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        // 3. Pending issues section
                        if (pending.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          AthirSectionHeader(
                            title: AthirStrings.tr(
                              'يحتاج انتباهك',
                              'Needs attention',
                            ),
                            count: pending.length,
                            badgeColor: AthirColors.warning,
                            trailing: TextButton(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => SecurityAuditScreen(
                                    controller: controller,
                                  ),
                                ),
                              ),
                              child: Text(
                                AthirStrings.tr('فحص الأمان', 'Security audit'),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          for (final item in pending) ...[
                            AthirCard(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 14,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: AthirColors.warningSoft,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      Icons.warning_amber_rounded,
                                      color: AthirColors.warning,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          AthirStrings.auditTitle(item.id),
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: AthirColors.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          AthirStrings.auditIssueDescription(
                                            item.id,
                                          ),
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: AthirColors.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  OutlinedButton(
                                    onPressed: controller.isBusy
                                        ? null
                                        : () => _openApplying(context, [item.id]),
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(64, 36),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                      side: BorderSide(
                                        color: AthirColors.accent,
                                      ),
                                      foregroundColor: AthirColors.accent,
                                    ),
                                    child: Text(
                                      AthirStrings.tr('أصلح', 'Fix'),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                        ],

                        const SizedBox(height: 16),

                        // 3.5 Live WAN Traffic Monitor Card (zero quota usage)
                        if (snap.wanStats != null) ...[
                          _LiveWanTrafficCard(
                            controller: controller,
                            wanStats: snap.wanStats!,
                          ),
                          const SizedBox(height: 14),
                        ],

                        // 4. Quick access cards
                        AthirCard(
                          onTap: onOpenDevicesTab,
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: AthirColors.surfaceElevated,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  Icons.devices_rounded,
                                  color: AthirColors.accent,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AthirStrings.tr(
                                        '$activeCount أجهزة متصلة',
                                        '$activeCount connected devices',
                                      ),
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: AthirColors.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      newCount > 0
                                          ? AthirStrings.tr(
                                              newCount == 1
                                                  ? 'جهاز واحد جديد'
                                                  : '$newCount أجهزة جديدة',
                                              newCount == 1
                                                  ? '1 new device'
                                                  : '$newCount new devices',
                                            )
                                          : AthirStrings.tr(
                                              'كل الأجهزة معروفة',
                                              'All devices recognized',
                                            ),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AthirColors.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (newCount > 0) ...[
                                AthirPill(
                                  label: AthirStrings.tr('جديد', 'New'),
                                  color: AthirColors.warning,
                                ),
                                const SizedBox(width: 6),
                              ],
                              Icon(
                                Icons.chevron_right_rounded,
                                color: AthirColors.textMuted,
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 10),

                        AthirCard(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  ShareQrScreen(controller: controller),
                            ),
                          ),
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: AthirColors.surfaceElevated,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  Icons.qr_code_2_rounded,
                                  color: AthirColors.accent,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      primarySsid.isEmpty
                                          ? AthirStrings.tr(
                                              'شبكة الواي فاي',
                                              'Wi-Fi network',
                                            )
                                          : primarySsid,
                                      style: AthirTheme.mono(
                                        size: 14,
                                        weight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      AthirStrings.tr(
                                        'شارك الشبكة بـ QR',
                                        'Share Wi-Fi via QR',
                                      ),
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
                        ),

                        const SizedBox(height: 10),

                        AthirCard(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const SpeedTestScreen(),
                            ),
                          ),
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: AthirColors.surfaceElevated,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  Icons.speed_rounded,
                                  color: AthirColors.accent,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AthirStrings.tr(
                                        'اختبار سرعة الإنترنت',
                                        'Internet speed test',
                                      ),
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: AthirColors.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      AthirStrings.tr(
                                        'قياس التحميل والرفع والـ Ping',
                                        'Measure download, upload & ping',
                                      ),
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
                        ),

                        if (pending.isNotEmpty) ...[
                          const Spacer(),
                          const SizedBox(height: 20),
                          FilledButton(
                            onPressed: controller.isBusy
                                ? null
                                : () => _openApplying(
                                      context,
                                      pending.map((e) => e.id).toList(),
                                    ),
                            child: Text(
                              AthirStrings.tr(
                                'أصلح الكل (${pending.length})',
                                'Fix all (${pending.length})',
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Custom-painted fiber RX range gauge (-30 to -8 dBm) — no LayoutBuilder so safe in all slivers!
class _FiberRangeGauge extends StatelessWidget {
  const _FiberRangeGauge({required this.rxDbm});

  final double? rxDbm;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 16,
      width: double.infinity,
      child: CustomPaint(
        painter: _FiberGaugePainter(rxDbm: rxDbm),
      ),
    );
  }
}

class _FiberGaugePainter extends CustomPainter {
  const _FiberGaugePainter({required this.rxDbm});

  final double? rxDbm;

  @override
  void paint(Canvas canvas, Size size) {
    final trackHeight = 8.0;
    final top = (size.height - trackHeight) / 2;
    final fullRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, top, size.width, trackHeight),
      const Radius.circular(999),
    );

    canvas.save();
    canvas.clipRRect(fullRect);

    // Segments across [-30 .. -8] (span = 22 dBm):
    // -30..-27 (3/22 = 13.6%): Danger
    // -27..-25 (2/22 = 9.1%): Warning
    // -25..-12 (13/22 = 59.1%): Success
    // -12..-8  (4/22 = 18.2%): Warning
    final segments = [
      (0.0, 0.136, AthirColors.danger.withValues(alpha: 0.75)),
      (0.136, 0.227, AthirColors.warning.withValues(alpha: 0.8)),
      (0.227, 0.818, AthirColors.success.withValues(alpha: 0.88)),
      (0.818, 1.0, AthirColors.warning.withValues(alpha: 0.8)),
    ];
    for (final seg in segments) {
      final paint = Paint()..color = seg.$3;
      canvas.drawRect(
        Rect.fromLTRB(
          seg.$1 * size.width,
          top,
          seg.$2 * size.width,
          top + trackHeight,
        ),
        paint,
      );
    }
    canvas.restore();

    // Marker dot if reading is available
    if (rxDbm != null) {
      final norm = ((rxDbm! - (-30.0)) / 22.0).clamp(0.03, 0.97);
      final cx = norm * size.width;
      final cy = size.height / 2;

      canvas.drawCircle(
        Offset(cx, cy),
        7.0,
        Paint()..color = AthirColors.bg,
      );
      canvas.drawCircle(
        Offset(cx, cy),
        5.0,
        Paint()..color = AthirColors.textPrimary,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FiberGaugePainter oldDelegate) =>
      oldDelegate.rxDbm != rxDbm;
}

class _MiniPillMetric extends StatelessWidget {
  const _MiniPillMetric({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: AthirColors.bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AthirColors.border),
      ),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: AthirColors.textMuted,
            ),
          ),
          const Spacer(),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              value,
              style: AthirTheme.mono(
                size: 12,
                weight: FontWeight.w600,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveWanTrafficCard extends StatelessWidget {
  const _LiveWanTrafficCard({
    required this.controller,
    required this.wanStats,
  });

  final RouterController controller;
  final WanTrafficStats wanStats;

  static String _formatBytes(int bytes) {
    if (bytes >= 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
    }
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    if (bytes >= 1024) {
      return '${(bytes / 1024).toStringAsFixed(0)} KB';
    }
    return '$bytes B';
  }

  static String _formatRate(double mbps) {
    if (mbps <= 0.001) return '0.0';
    if (mbps < 1.0) return mbps.toStringAsFixed(2);
    return mbps.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    final isLive = controller.isLiveWanMonitoring;
    final downMbps = controller.liveWanDownMbps;
    final upMbps = controller.liveWanUpMbps;

    return AthirCard(
      padding: const EdgeInsets.all(16),
      borderColor: isLive ? AthirColors.accent.withValues(alpha: 0.45) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.swap_vert_rounded,
                size: 18,
                color: AthirColors.accent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AthirStrings.tr('سحب الإنترنت على الراوتر', 'Router live traffic'),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AthirColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isLive
                          ? AthirStrings.tr(
                              'السحب اللحظي الآن (كل ثانيتين)',
                              'Live throughput (every 2s)',
                            )
                          : AthirStrings.tr(
                              'الإجمالي منذ اتصال الراوتر',
                              'Total since router connected',
                            ),
                      style: TextStyle(
                        fontSize: 11,
                        color: AthirColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: () {
                  if (isLive) {
                    controller.stopLiveWanMonitor();
                  } else {
                    controller.startLiveWanMonitor();
                  }
                },
                borderRadius: BorderRadius.circular(999),
                child: AthirPill(
                  label: isLive
                      ? AthirStrings.tr('مباشر · إيقاف', 'Live · Stop')
                      : AthirStrings.tr('مراقبة حية', 'Live monitor'),
                  color: isLive ? AthirColors.success : AthirColors.accent,
                  dot: isLive,
                ),
              ),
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
                      Row(
                        children: [
                          Icon(Icons.south_rounded, size: 14, color: AthirColors.accent),
                          const SizedBox(width: 4),
                          Text(
                            AthirStrings.tr('التحميل', 'Download'),
                            style: TextStyle(fontSize: 11, color: AthirColors.textMuted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          isLive
                              ? '${_formatRate(downMbps)} Mbps'
                              : _formatBytes(wanStats.rxBytes),
                          style: AthirTheme.mono(
                            size: 15,
                            weight: FontWeight.w700,
                            color: AthirColors.textPrimary,
                          ),
                        ),
                      ),
                      if (isLive) ...[
                        const SizedBox(height: 2),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            _formatBytes(wanStats.rxBytes),
                            style: AthirTheme.mono(size: 11, color: AthirColors.textMuted),
                          ),
                        ),
                      ],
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
                      Row(
                        children: [
                          const Icon(Icons.north_rounded, size: 14, color: Color(0xFF60A5FA)),
                          const SizedBox(width: 4),
                          Text(
                            AthirStrings.tr('الرفع', 'Upload'),
                            style: TextStyle(fontSize: 11, color: AthirColors.textMuted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          isLive
                              ? '${_formatRate(upMbps)} Mbps'
                              : _formatBytes(wanStats.txBytes),
                          style: AthirTheme.mono(
                            size: 15,
                            weight: FontWeight.w700,
                            color: AthirColors.textPrimary,
                          ),
                        ),
                      ),
                      if (isLive) ...[
                        const SizedBox(height: 2),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            _formatBytes(wanStats.txBytes),
                            style: AthirTheme.mono(size: 11, color: AthirColors.textMuted),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SheetRow extends StatelessWidget {
  const _SheetRow({
    required this.label,
    required this.normalRange,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String normalRange;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AthirColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  normalRange,
                  style: TextStyle(
                    fontSize: 11,
                    color: AthirColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              value,
              style: AthirTheme.mono(
                size: 13,
                weight: FontWeight.w600,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
