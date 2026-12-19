import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/l10n/router_error_text.dart';
import 'error_report_screen.dart';
import '../../core/services/update_checker_service.dart';
import '../../core/theme/app_theme.dart';
import '../../state/router_controller.dart';
import '../widgets/brand_widgets.dart';

/// Screen 13 · Settings (الإعدادات) — Router info + quick refresh + software/uptime + AR/EN switcher.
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
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(successMsg)),
      );
      return;
    }
    final err = controller.lastError;
    if (err != null && err.isReportableServerError) {
      await ErrorReportScreen.open(
        context,
        error: err,
        action: 'updateSetting',
        firmwareVersion: controller.snapshot?.vitals.softwareVersion,
      );
      return;
    }
    final friendly = err != null ? friendlyErrorFor(err.code, statusCode: err.statusCode) : null;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          friendly?.title ??
              AthirStrings.tr(
                'تعذر تحديث الإعداد.',
                'Failed to update setting.',
              ),
        ),
      ),
    );
  }

  Future<void> _checkForUpdates(BuildContext context) async {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        content: Text(
          AthirStrings.tr(
            'جارٍ التحقق من وجود تحديثات…',
            'Checking for updates…',
          ),
        ),
      ),
    );

    final info = await UpdateCheckerService().checkLatest();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    if (info == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AthirStrings.tr(
              'تعذر الاتصال بـ GitHub حالياً. تأكد من الإنترنت.',
              'Could not reach GitHub right now. Check your internet connection.',
            ),
          ),
        ),
      );
      return;
    }

    if (!info.hasUpdate) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AthirStrings.tr(
              'أنت تستخدم أحدث إصدار (v${info.currentVersion}).',
              'You are on the latest version (v${info.currentVersion}).',
            ),
          ),
        ),
      );
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          AthirStrings.tr(
            'يتوفر تحديث جديد v${info.latestVersion}',
            'Update available: v${info.latestVersion}',
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AthirStrings.tr(
                'الإصدار الحالي: v${info.currentVersion}',
                'Current version: v${info.currentVersion}',
              ),
              style: TextStyle(fontSize: 12, color: AthirColors.textMuted),
            ),
            if (info.releaseNotes.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                info.releaseNotes,
                maxLines: 6,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: AthirColors.textPrimary),
              ),
            ],
            const SizedBox(height: 12),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                info.downloadUrl,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AthirTheme.mono(size: 11, color: AthirColors.accent),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(AthirStrings.tr('لاحقاً', 'Later')),
          ),
          FilledButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: info.downloadUrl));
              if (!ctx.mounted) return;
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    AthirStrings.tr(
                      'تم نسخ رابط التحميل. افتحه في المتصفح للتحديث.',
                      'Download link copied. Open it in your browser to update.',
                    ),
                  ),
                ),
              );
            },
            style: FilledButton.styleFrom(minimumSize: const Size(120, 40)),
            child: Text(AthirStrings.tr('نسخ الرابط', 'Copy link')),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmReboot(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          AthirStrings.tr('إعادة تشغيل الراوتر؟', 'Reboot router?'),
        ),
        content: Text(
          AthirStrings.tr(
            'سينقطع الإنترنت والواي فاي عن جميع الأجهزة لمدة دقيقة تقريباً حتى يعود الراوتر للعمل.',
            'Internet and Wi-Fi will disconnect for about a minute while the router restarts.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(AthirStrings.tr('إلغاء', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              minimumSize: const Size(96, 40),
              backgroundColor: AthirColors.warning,
              foregroundColor: Colors.black,
            ),
            child: Text(AthirStrings.tr('إعادة التشغيل', 'Reboot')),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final ok = await controller.rebootRouter();
    if (!context.mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AthirStrings.tr(
              'تم إرسال أمر إعادة التشغيل — انتظر دقيقة حتى يعود الراوتر للعمل.',
              'Reboot command sent — wait about a minute for the router to restart.',
            ),
          ),
        ),
      );
      return;
    }
    final err = controller.lastError;
    if (err != null && err.isReportableServerError) {
      await ErrorReportScreen.open(
        context,
        error: err,
        action: 'rebootRouter',
        firmwareVersion: controller.snapshot?.vitals.softwareVersion,
      );
      return;
    }
    final friendly = err != null ? friendlyErrorFor(err.code, statusCode: err.statusCode) : null;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          friendly?.title ??
              AthirStrings.tr(
                'تعذر إعادة تشغيل الراوتر.',
                'Failed to reboot router.',
              ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final snap = controller.snapshot;
    if (snap == null) return const SizedBox.shrink();

    final host = controller.savedCredentials?.normalizedHost ?? '192.168.100.1';
    final vitals = snap.vitals;
    final model =
        vitals.model.isNotEmpty ? vitals.model : 'Huawei HG8145V5';
    final swVersion = vitals.softwareVersion.trim();
    final hwVersion = vitals.hardwareVersion.trim();
    final uptime = vitals.uptimeText.trim();
    final isEn = controller.locale.languageCode == 'en';
    final isDark = controller.isDark;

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
                      Text(
                        AthirStrings.tr('الإعدادات', 'Settings'),
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: AthirColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        AthirStrings.tr(
                          'الراوتر والأمان والتطبيق.',
                          'Router, security, and app preferences.',
                        ),
                        style: TextStyle(
                          fontSize: 14,
                          color: AthirColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Upgraded Router Info Card with quick refresh + software/uptime
                      AthirCard(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: AthirColors.surfaceElevated,
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                    child: Icon(
                                      Icons.router_rounded,
                                      color: AthirColors.accent,
                                      size: 22,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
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
                                          '${AthirStrings.tr('متصل', 'Connected')} · $host',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: AthirColors.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: AthirStrings.tr(
                                      'تحديث معلومات الراوتر',
                                      'Refresh router info',
                                    ),
                                    onPressed: controller.isBusy
                                        ? null
                                        : controller.refreshSettings,
                                    icon: controller.isBusy
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : Icon(
                                            Icons.refresh_rounded,
                                            size: 20,
                                            color: AthirColors.accent,
                                          ),
                                  ),
                                ],
                              ),
                            ),
                            if (swVersion.isNotEmpty) ...[
                              const Divider(height: 1),
                              _RouterInfoRow(
                                label: AthirStrings.tr(
                                  'إصدار السوفتوير',
                                  'Software version',
                                ),
                                value: swVersion,
                              ),
                            ],
                            if (hwVersion.isNotEmpty) ...[
                              const Divider(height: 1),
                              _RouterInfoRow(
                                label: AthirStrings.tr(
                                  'إصدار الهاردوير',
                                  'Hardware version',
                                ),
                                value: hwVersion,
                              ),
                            ],
                            if (uptime.isNotEmpty) ...[
                              const Divider(height: 1),
                              _RouterInfoRow(
                                label: AthirStrings.tr(
                                  'وقت التشغيل (Uptime)',
                                  'Uptime',
                                ),
                                value: uptime,
                              ),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(height: 22),
                      AthirSectionHeader(
                        title: AthirStrings.tr(
                          'أمان الراوتر',
                          'Router security',
                        ),
                      ),
                      const SizedBox(height: 10),

                      AthirCard(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            _SettingSwitchRow(
                              title: AthirStrings.tr(
                                'مزامنة الوقت التلقائية',
                                'Automatic time sync (NTP)',
                              ),
                              value: snap.security.ntpEnabled,
                              disabled: controller.isBusy,
                              onChanged: (v) => _handleToggle(
                                context,
                                () => controller.toggleNtp(v),
                                v
                                    ? AthirStrings.tr(
                                        'تم تفعيل مزامنة الوقت التلقائية.',
                                        'Automatic time sync enabled.',
                                      )
                                    : AthirStrings.tr(
                                        'تم إيقاف مزامنة الوقت التلقائية.',
                                        'Automatic time sync disabled.',
                                      ),
                              ),
                            ),
                            const Divider(height: 1),
                            _SettingSwitchRow(
                              title: AthirStrings.tr(
                                'الجدار الناري (Firewall)',
                                'Firewall',
                              ),
                              value: snap.security.isFirewallOptimal,
                              disabled: controller.isBusy,
                              onChanged: (v) => _handleToggle(
                                context,
                                () => controller.toggleFirewall(v),
                                v
                                    ? AthirStrings.tr(
                                        'تم تفعيل الجدار الناري.',
                                        'Firewall enabled.',
                                      )
                                    : AthirStrings.tr(
                                        'تم إيقاف الجدار الناري.',
                                        'Firewall disabled.',
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 22),
                      AthirSectionHeader(
                        title: AthirStrings.tr('التطبيق', 'App'),
                      ),
                      const SizedBox(height: 10),

                      // AR / EN Language switcher & Theme switcher
                      AthirCard(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.language_rounded,
                                    size: 19,
                                    color: AthirColors.textMuted,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      AthirStrings.tr('اللغة', 'Language'),
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: AthirColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      color: AthirColors.bg,
                                      borderRadius: BorderRadius.circular(10),
                                      border:
                                          Border.all(color: AthirColors.border),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        _LangPill(
                                          label: 'العربية',
                                          selected: !isEn,
                                          onTap: () => controller
                                              .setLocale(const Locale('ar')),
                                        ),
                                        _LangPill(
                                          label: 'EN',
                                          selected: isEn,
                                          onTap: () => controller
                                              .setLocale(const Locale('en')),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Divider(height: 1),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    isDark
                                        ? Icons.dark_mode_outlined
                                        : Icons.light_mode_outlined,
                                    size: 19,
                                    color: AthirColors.textMuted,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      AthirStrings.tr('المظهر', 'Appearance'),
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: AthirColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      color: AthirColors.bg,
                                      borderRadius: BorderRadius.circular(10),
                                      border:
                                          Border.all(color: AthirColors.border),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        _LangPill(
                                          label: AthirStrings.tr(
                                            'داكن',
                                            'Dark',
                                          ),
                                          selected: isDark,
                                          onTap: () => controller
                                              .setThemeMode(ThemeMode.dark),
                                        ),
                                        _LangPill(
                                          label: AthirStrings.tr(
                                            'فاتح',
                                            'Light',
                                          ),
                                          selected: !isDark,
                                          onTap: () => controller
                                              .setThemeMode(ThemeMode.light),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Divider(height: 1),
                            InkWell(
                              onTap: () => _checkForUpdates(context),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 14,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.system_update_rounded,
                                      size: 19,
                                      color: AthirColors.textMuted,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        AthirStrings.tr(
                                          'التحقق من وجود تحديثات',
                                          'Check for updates',
                                        ),
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                          color: AthirColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      'v${UpdateCheckerService.currentVersion}',
                                      style: AthirTheme.mono(
                                        size: 12,
                                        color: AthirColors.textMuted,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      size: 18,
                                      color: AthirColors.textMuted,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const Spacer(),
                      const SizedBox(height: 22),

                      OutlinedButton.icon(
                        onPressed: controller.isBusy
                            ? null
                            : () => _confirmReboot(context),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(46),
                          foregroundColor: AthirColors.warning,
                          side: BorderSide(
                            color: AthirColors.warning.withValues(alpha: 0.5),
                          ),
                        ),
                        icon: const Icon(Icons.restart_alt_rounded, size: 19),
                        label: Text(
                          AthirStrings.tr(
                            'إعادة تشغيل الراوتر',
                            'Reboot router',
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      OutlinedButton.icon(
                        onPressed: controller.isBusy ? null : controller.logout,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          foregroundColor: AthirColors.danger,
                          backgroundColor: AthirColors.dangerBg,
                          side: BorderSide(color: AthirColors.dangerBorder),
                        ),
                        icon: const Icon(Icons.logout_rounded, size: 18),
                        label: Text(
                          AthirStrings.tr(
                            'تسجيل الخروج من الراوتر',
                            'Disconnect from router',
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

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

class _RouterInfoRow extends StatelessWidget {
  const _RouterInfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: AthirColors.textMuted,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: AthirTheme.mono(
                  size: 12,
                  weight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LangPill extends StatelessWidget {
  const _LangPill({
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AthirColors.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected ? AthirColors.onAccent : AthirColors.textMuted,
          ),
        ),
      ),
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
              style: TextStyle(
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
