import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../router/router_driver.dart';
import '../../router/router_errors.dart';
import '../../router/router_models.dart';
import '../../state/router_controller.dart';
import '../widgets/brand_widgets.dart';

/// Covers Screen 01 (Connect) and Screen 02 (Connect · error).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.controller});

  final RouterController controller;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _hostController;
  late final TextEditingController _userController;
  late final TextEditingController _passController;

  bool _remember = true;
  bool _obscurePassword = true;
  bool _hasSavedPassword = false;

  @override
  void initState() {
    super.initState();
    final saved = widget.controller.savedCredentials;
    final initialHost = widget.controller.detectedGatewayIp ??
        (saved?.host.isNotEmpty == true ? saved!.host : '192.168.100.1');
    final initialUser =
        saved?.username.isNotEmpty == true ? saved!.username : 'root';
    final initialPass = saved?.password ?? '';

    _hostController = TextEditingController(text: initialHost);
    _userController = TextEditingController(text: initialUser);
    _passController = TextEditingController(text: initialPass);
    _remember = widget.controller.rememberCredentials;
    _hasSavedPassword = initialPass.isNotEmpty;
  }

  @override
  void dispose() {
    _hostController.dispose();
    _userController.dispose();
    _passController.dispose();
    super.dispose();
  }

  Future<void> _submit({bool overrideLockout = false}) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    // Require biometric verification when using saved credentials on a biometric-capable phone.
    if (_hasSavedPassword &&
        _remember &&
        widget.controller.biometricAvailable &&
        _passController.text == (widget.controller.savedCredentials?.password ?? '')) {
      final ok = await widget.controller.authenticateWithBiometrics();
      if (!ok) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AthirStrings.tr(
                'تعذر التحقق من بصمة الإصبع.',
                'Biometric verification failed.',
              ),
            ),
          ),
        );
        return;
      }
    }

    final creds = RouterCredentials(
      host: _hostController.text.trim(),
      username: _userController.text.trim(),
      password: _passController.text,
      useHttps: true,
    );

    await widget.controller.connect(
      creds,
      remember: _remember,
      forceOverrideLockoutGuard: overrideLockout,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final hasError = c.errorCode != null;
    final isLockout = c.errorCode == RouterErrorCode.lockoutGuard;
    final errCopy = AthirStrings.errorCopy(c.errorCode, c.errorMessage);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Brand header with quick Theme & Language toggles
                    Row(
                      children: [
                        const AthirLogo(size: 42),
                        const SizedBox(width: 10),
                        Text(
                          AthirStrings.appName,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: AthirColors.textPrimary,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: AthirStrings.tr(
                            'تبديل المظهر',
                            'Toggle theme',
                          ),
                          onPressed: () => c.setThemeMode(
                            c.isDark ? ThemeMode.light : ThemeMode.dark,
                          ),
                          icon: Icon(
                            c.isDark
                                ? Icons.light_mode_outlined
                                : Icons.dark_mode_outlined,
                            size: 20,
                            color: AthirColors.textMuted,
                          ),
                        ),
                        OutlinedButton(
                          onPressed: () => c.setLocale(
                            c.locale.languageCode == 'ar'
                                ? const Locale('en')
                                : const Locale('ar'),
                          ),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 34),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            side: BorderSide(color: AthirColors.border),
                          ),
                          child: Text(
                            c.locale.languageCode == 'ar' ? 'EN' : 'ع',
                            style: AthirTheme.mono(
                              size: 12,
                              weight: FontWeight.w600,
                              color: AthirColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text(
                      AthirStrings.tr('اتصل بالراوتر', 'Connect to router'),
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: AthirColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      AthirStrings.tr(
                        'أدخل بيانات الدخول لصفحة إدارة الراوتر على شبكتك.',
                        'Enter the admin credentials for your router on this network.',
                      ),
                      style: TextStyle(
                        fontSize: 14,
                        color: AthirColors.textMuted,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Error banner (Screen 02)
                    if (hasError) ...[
                      AthirCard(
                        color: AthirColors.dangerBg,
                        borderColor: AthirColors.dangerBorder,
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.error_outline_rounded,
                              color: AthirColors.danger,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    errCopy.title,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: AthirColors.danger,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    errCopy.subtitle,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: AthirColors.textMuted,
                                      height: 1.45,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],

                    // Gateway IP
                    Row(
                      children: [
                        Text(
                          AthirStrings.tr(
                            'عنوان البوابة (Gateway IP)',
                            'Gateway IP',
                          ),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AthirColors.textMuted,
                          ),
                        ),
                        const Spacer(),
                        if (c.gatewayAutoDetected)
                          AthirPill(
                            label: AthirStrings.tr(
                              'اكتُشف تلقائياً',
                              'Auto-detected',
                            ),
                            color: AthirColors.success,
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: TextFormField(
                        controller: _hostController,
                        style: AthirTheme.mono(size: 14),
                        keyboardType: TextInputType.url,
                        decoration: InputDecoration(
                          prefixIcon: Icon(
                            Icons.language_rounded,
                            size: 20,
                            color: AthirColors.textMuted,
                          ),
                          hintText: '192.168.100.1',
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? AthirStrings.tr(
                                'أدخل عنوان الراوتر',
                                'Enter router IP',
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Username
                    Text(
                      AthirStrings.tr('اسم المستخدم', 'Username'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AthirColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: TextFormField(
                        controller: _userController,
                        style: AthirTheme.mono(size: 14),
                        decoration: InputDecoration(
                          prefixIcon: Icon(
                            Icons.person_outline_rounded,
                            size: 20,
                            color: AthirColors.textMuted,
                          ),
                          hintText: 'root',
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? AthirStrings.tr(
                                'أدخل اسم المستخدم',
                                'Enter username',
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Password
                    Text(
                      AthirStrings.tr('كلمة السر', 'Password'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AthirColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: TextFormField(
                        controller: _passController,
                        obscureText: _obscurePassword,
                        style: AthirTheme.mono(size: 14),
                        decoration: InputDecoration(
                          prefixIcon: Icon(
                            Icons.lock_outline_rounded,
                            size: 20,
                            color: AthirColors.textMuted,
                          ),
                          suffixIcon: IconButton(
                            onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 20,
                              color: AthirColors.textMuted,
                            ),
                          ),
                          hintText: '••••••••••',
                        ),
                        validator: (v) => (v == null || v.isEmpty)
                            ? AthirStrings.tr(
                                'أدخل كلمة السر',
                                'Enter password',
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Remember toggle
                    AthirCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AthirStrings.tr(
                                    'احفظ كلمة السر للمرة القادمة',
                                    'Remember password',
                                  ),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AthirColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  c.biometricAvailable
                                      ? AthirStrings.tr(
                                          'محمية ببصمة الإصبع على هذا الهاتف.',
                                          'Protected by biometrics on this phone.',
                                        )
                                      : AthirStrings.tr(
                                          'محمية ومشفّرة على هذا الهاتف.',
                                          'Encrypted on this device.',
                                        ),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AthirColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: _remember,
                            onChanged: (v) => setState(() => _remember = v),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),

                    // Primary CTA
                    FilledButton(
                      onPressed: c.isBusy
                          ? null
                          : () => _submit(overrideLockout: isLockout),
                      child: c.isBusy
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: AthirColors.onAccent,
                              ),
                            )
                          : Text(
                              isLockout
                                  ? AthirStrings.tr(
                                      'متابعة المحاولة',
                                      'Continue anyway',
                                    )
                                  : (hasError
                                      ? AthirStrings.tr(
                                          'حاول مرة أخرى',
                                          'Try again',
                                        )
                                      : AthirStrings.tr('اتصال', 'Connect')),
                            ),
                    ),
                    const SizedBox(height: 20),

                    Center(
                      child: InkWell(
                        onTap: () => _showSupportedRoutersSheet(context),
                        borderRadius: BorderRadius.circular(999),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.router_outlined,
                                size: 15,
                                color: AthirColors.accent,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                AthirStrings.tr(
                                  'الراوترات المدعومة (${kSupportedRouterProfiles.length})',
                                  'Supported routers (${kSupportedRouterProfiles.length})',
                                ),
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  color: AthirColors.textMuted,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.expand_more_rounded,
                                size: 16,
                                color: AthirColors.textMuted,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showSupportedRoutersSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AthirColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: AthirColors.border),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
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
              Text(
                AthirStrings.tr('الراوترات المدعومة', 'Supported routers'),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AthirColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                AthirStrings.tr(
                  'يكتشف أثير موديل الراوتر تلقائياً عند تسجيل الدخول.',
                  'Athir auto-detects your router model on login.',
                ),
                style: TextStyle(
                  fontSize: 12.5,
                  color: AthirColors.textMuted,
                ),
              ),
              const SizedBox(height: 16),
              ...kSupportedRouterProfiles.map((p) {
                final badgeColor =
                    p.isStable ? AthirColors.success : AthirColors.warning;
                final badgeLabel = p.isStable
                    ? AthirStrings.tr('مستقر', 'Stable')
                    : AthirStrings.tr('تجريبي', 'Beta');
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AthirCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    color: AthirColors.surfaceElevated,
                    child: Row(
                      children: [
                        Icon(
                          Icons.router_rounded,
                          size: 20,
                          color: badgeColor,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.displayName,
                                style: AthirTheme.mono(
                                  size: 13.5,
                                  weight: FontWeight.w600,
                                  color: AthirColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                AthirStrings.tr(p.summaryAr, p.summaryEn),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: AthirColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        AthirPill(
                          label: badgeLabel,
                          color: badgeColor,
                          dot: true,
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}
