import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../state/router_controller.dart';
import '../widgets/brand_widgets.dart';

/// Screen 13 · Settings (الإعدادات) — DoS removed, logout + credit anchored cleanly at bottom.
class SettingsTab extends StatelessWidget {
  const SettingsTab({super.key, required this.controller});

  final RouterController controller;

  Future<void> _handleToggle(
    BuildContext context,
    Future<bool> Function() action,
    String successMsg,
  ) async {
    final ok = await action();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? successMsg
              : (controller.errorMessage ?? 'تعذر تحديث الإعداد.'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final snap = controller.snapshot;
    if (snap == null) return const SizedBox.shrink();

    final host = controller.savedCredentials?.normalizedHost ?? '192.168.100.1';
    final model = snap.vitals.model.isNotEmpty
        ? snap.vitals.model
        : 'Huawei HG8145V5';

    return CustomScrollView(
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const AthirTopBar(),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'الإعدادات',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: AthirColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'الراوتر والأمان والتطبيق.',
                        style: TextStyle(
                          fontSize: 14,
                          color: AthirColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 22),

                      // Router status card
                      AthirCard(
                        padding: const EdgeInsets.all(18),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AthirColors.surfaceElevated,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: const Icon(
                                Icons.router_rounded,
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
                                    model,
                                    style: AthirTheme.mono(
                                      size: 14,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'متصل · $host',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AthirColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const AthirPill(
                              label: 'متصل',
                              color: AthirColors.success,
                              dot: true,
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 26),
                      const AthirSectionHeader(title: 'أمان الراوتر'),
                      const SizedBox(height: 12),

                      AthirCard(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            _SettingSwitchRow(
                              title: 'مزامنة الوقت التلقائية',
                              value: snap.security.ntpEnabled,
                              disabled: controller.isBusy,
                              onChanged: (v) => _handleToggle(
                                context,
                                () => controller.toggleNtp(v),
                                v
                                    ? 'تم تفعيل مزامنة الوقت التلقائية.'
                                    : 'تم إيقاف مزامنة الوقت التلقائية.',
                              ),
                            ),
                            const Divider(height: 1),
                            _SettingSwitchRow(
                              title: 'الجدار الناري (Firewall)',
                              value: snap.security.isFirewallOptimal,
                              disabled: controller.isBusy,
                              onChanged: (v) => _handleToggle(
                                context,
                                () => controller.toggleFirewall(v),
                                v
                                    ? 'تم تفعيل الجدار الناري.'
                                    : 'تم إيقاف الجدار الناري.',
                              ),
                            ),
                          ],
                        ),
                      ),

                      const Spacer(),
                      const SizedBox(height: 28),

                      OutlinedButton.icon(
                        onPressed: controller.isBusy ? null : controller.logout,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          foregroundColor: AthirColors.danger,
                          backgroundColor: AthirColors.dangerBg,
                          side: const BorderSide(color: AthirColors.dangerBorder),
                        ),
                        icon: const Icon(Icons.logout_rounded, size: 18),
                        label: const Text('تسجيل الخروج من الراوتر'),
                      ),

                      const SizedBox(height: 18),

                      // Subtle English developer credit in footer
                      Center(
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            AthirStrings.appVersionCredit,
                            style: AthirTheme.mono(
                              size: 12,
                              color:
                                  AthirColors.textMuted.withValues(alpha: 0.7),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SettingSwitchRow extends StatelessWidget {
  const _SettingSwitchRow({
    required this.title,
    required this.value,
    required this.disabled,
    required this.onChanged,
  });

  final String title;
  final bool value;
  final bool disabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AthirColors.textPrimary,
              ),
            ),
          ),
          Switch(
            value: value,
            onChanged: disabled ? null : onChanged,
          ),
        ],
      ),
    );
  }
}
