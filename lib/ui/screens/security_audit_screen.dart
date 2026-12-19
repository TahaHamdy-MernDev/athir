import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../router/router_models.dart';
import '../../state/router_controller.dart';
import '../widgets/brand_widgets.dart';
import 'share_qr_screen.dart';

/// Screen 04 · Security Audit (فحص الأمان).
class SecurityAuditScreen extends StatelessWidget {
  const SecurityAuditScreen({super.key, required this.controller});

  final RouterController controller;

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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final items = controller.auditItems;
        final pending = items.where((i) => !i.passed).toList();
        final passed = items.where((i) => i.passed).toList();

        return Scaffold(
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AthirBackBar(parentLabel: AthirStrings.tr('الرئيسية', 'Home')),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    children: [
                      Text(
                        AthirStrings.tr('فحص الأمان', 'Security audit'),
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: AthirColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        AthirStrings.tr(
                          '${passed.length} من ${items.length} فحوصات سليمة.',
                          '${passed.length} of ${items.length} checks passed.',
                        ),
                        style: TextStyle(
                          fontSize: 14,
                          color: AthirColors.textMuted,
                        ),
                      ),
                      if (pending.isNotEmpty) ...[
                        const SizedBox(height: 22),
                        AthirSectionHeader(
                          title: AthirStrings.tr(
                            'يحتاج انتباهك',
                            'Needs attention',
                          ),
                          count: pending.length,
                          badgeColor: AthirColors.warning,
                        ),
                        const SizedBox(height: 10),
                        for (final item in pending) ...[
                          AthirCard(
                            padding: const EdgeInsets.all(14),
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
                                    crossAxisAlignment: CrossAxisAlignment.start,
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
                                  child: Text(AthirStrings.tr('أصلح', 'Fix')),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                      ],
                      if (passed.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        AthirSectionHeader(
                          title: AthirStrings.tr('سليمة', 'Passed'),
                          count: passed.length,
                          badgeColor: AthirColors.success,
                        ),
                        const SizedBox(height: 10),
                        AthirCard(
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: [
                              for (var i = 0; i < passed.length; i++) ...[
                                if (i > 0) const Divider(height: 1),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 14,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.check_circle_rounded,
                                        color: AthirColors.success,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          AthirStrings.auditTitle(passed[i].id),
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w500,
                                            color: AthirColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                      AthirPill(
                                        label: AthirStrings.auditPassedStatus(
                                          passed[i].id,
                                        ),
                                        color: AthirColors.success,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                      if (pending.isNotEmpty) ...[
                        const SizedBox(height: 24),
                      ],
                    ],
                  ),
                ),
                if (pending.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                    child: FilledButton(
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
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Screen 05 · Applying Fixes (جارٍ تطبيق الإصلاحات).
class ApplyingFixesScreen extends StatefulWidget {
  const ApplyingFixesScreen({
    super.key,
    required this.controller,
    required this.fixIds,
  });

  final RouterController controller;
  final List<AuditFixId> fixIds;

  @override
  State<ApplyingFixesScreen> createState() => _ApplyingFixesScreenState();
}

class _ApplyingFixesScreenState extends State<ApplyingFixesScreen> {
  List<AuditFixStep> _steps = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  Future<void> _run() async {
    final res = await widget.controller.applyFixesWithProgress(
      widget.fixIds,
      labelForFix: AthirStrings.auditApplyingLabel,
      onProgress: (steps) {
        if (mounted) setState(() => _steps = steps);
      },
    );

    if (!mounted) return;
    if (res.success) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => FixResultScreen(
            controller: widget.controller,
            beforeScore: res.beforeScore,
            afterScore: res.afterScore,
            appliedFixes: res.applied,
          ),
        ),
      );
    } else {
      setState(() {
        _error = widget.controller.errorMessage ??
            AthirStrings.tr(
              'تعذر تطبيق بعض الإصلاحات.',
              'Failed to apply some fixes.',
            );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _error != null,
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 36),
                const Center(child: AthirLogo(size: 52)),
                const SizedBox(height: 24),
                Text(
                  AthirStrings.tr(
                    'جارٍ تطبيق الإصلاحات',
                    'Applying fixes',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AthirColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  AthirStrings.tr(
                    'قد ينقطع الواي فاي لثوانٍ. لا تغلق التطبيق.',
                    'Wi-Fi may disconnect briefly. Keep the app open.',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: AthirColors.textMuted,
                  ),
                ),
                const SizedBox(height: 28),
                AthirCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (var i = 0; i < _steps.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 15,
                          ),
                          child: Row(
                            children: [
                              _stepIcon(_steps[i].status),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _steps[i].label,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: AthirColors.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _stepStatusText(_steps[i].status),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _stepStatusColor(_steps[i].status),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 20),
                  AthirCard(
                    color: AthirColors.dangerBg,
                    borderColor: AthirColors.dangerBorder,
                    child: Text(
                      _error!,
                      style: TextStyle(
                        fontSize: 13,
                        color: AthirColors.danger,
                      ),
                    ),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(AthirStrings.tr('العودة', 'Back')),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _stepIcon(FixStepStatus status) {
    return switch (status) {
      FixStepStatus.done => Icon(
          Icons.check_circle_rounded,
          color: AthirColors.success,
          size: 20,
        ),
      FixStepStatus.running => SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AthirColors.accent,
          ),
        ),
      FixStepStatus.failed => Icon(
          Icons.error_rounded,
          color: AthirColors.danger,
          size: 20,
        ),
      FixStepStatus.waiting => Icon(
          Icons.radio_button_unchecked_rounded,
          color: AthirColors.textMuted,
          size: 20,
        ),
    };
  }

  String _stepStatusText(FixStepStatus status) {
    return switch (status) {
      FixStepStatus.done => AthirStrings.tr('تم', 'Done'),
      FixStepStatus.running => AthirStrings.tr('جارٍ…', 'Running…'),
      FixStepStatus.failed => AthirStrings.tr('فشل', 'Failed'),
      FixStepStatus.waiting => AthirStrings.tr('بالانتظار', 'Waiting'),
    };
  }

  Color _stepStatusColor(FixStepStatus status) {
    return switch (status) {
      FixStepStatus.done => AthirColors.success,
      FixStepStatus.running => AthirColors.accent,
      FixStepStatus.failed => AthirColors.danger,
      FixStepStatus.waiting => AthirColors.textMuted,
    };
  }
}

/// Screen 06 · Result (تم إصلاح التحذيرات).
class FixResultScreen extends StatelessWidget {
  const FixResultScreen({
    super.key,
    required this.controller,
    required this.beforeScore,
    required this.afterScore,
    required this.appliedFixes,
  });

  final RouterController controller;
  final int beforeScore;
  final int afterScore;
  final List<AuditFixId> appliedFixes;

  @override
  Widget build(BuildContext context) {
    final count = appliedFixes.length;
    final title = AthirStrings.tr(
      count == 1
          ? 'تم إصلاح التحذير'
          : (count == 2 ? 'تم إصلاح التحذيرين' : 'تم إصلاح $count تحذيرات'),
      count == 1 ? '1 issue fixed' : '$count issues fixed',
    );

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 28),
              Center(
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AthirColors.successSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.check_rounded,
                    color: AthirColors.success,
                    size: 34,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AthirColors.textPrimary,
                ),
              ),
              const SizedBox(height: 18),
              AthirCard(
                padding: const EdgeInsets.all(18),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      AthirStrings.tr('الدرجة الآن', 'Score now'),
                      style: TextStyle(
                        fontSize: 14,
                        color: AthirColors.textMuted,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '$afterScore',
                      style: AthirTheme.mono(
                        size: 34,
                        weight: FontWeight.w700,
                        color: AthirColors.success,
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
                        '(كانت $beforeScore)',
                        '(was $beforeScore)',
                      ),
                      style: TextStyle(
                        fontSize: 13,
                        color: AthirColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              AthirCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < appliedFixes.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                AthirStrings.auditResultLabel(appliedFixes[i]),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: AthirColors.textPrimary,
                                ),
                              ),
                            ),
                            AthirPill(
                              label: AthirStrings.auditPassedStatus(
                                appliedFixes[i],
                              ),
                              color: AthirColors.success,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Spacer(),
              FilledButton(
                onPressed: () =>
                    Navigator.of(context).popUntil((route) => route.isFirst),
                child: Text(AthirStrings.tr('تم', 'Done')),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute<void>(
                    builder: (_) => ShareQrScreen(controller: controller),
                  ),
                ),
                icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                label: Text(
                  AthirStrings.tr('شارك الواي فاي بـ QR', 'Share Wi-Fi QR'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
