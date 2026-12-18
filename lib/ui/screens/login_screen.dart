import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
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
          const SnackBar(content: Text('تعذر التحقق من بصمة الإصبع.')),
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
                    // Brand header
                    const Row(
                      children: [
                        AthirLogo(size: 46),
                        SizedBox(width: 12),
                        Text(
                          AthirStrings.appName,
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            color: AthirColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'اتصل بالراوتر',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: AthirColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'أدخل بيانات الدخول لصفحة إدارة الراوتر على شبكتك.',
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
                            const Icon(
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
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: AthirColors.danger,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    errCopy.subtitle,
                                    style: const TextStyle(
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
                        const Text(
                          'عنوان البوابة (Gateway IP)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AthirColors.textMuted,
                          ),
                        ),
                        const Spacer(),
                        if (c.gatewayAutoDetected)
                          const AthirPill(
                            label: 'اكتُشف تلقائياً',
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
                        decoration: const InputDecoration(
                          prefixIcon: Icon(
                            Icons.language_rounded,
                            size: 20,
                            color: AthirColors.textMuted,
                          ),
                          hintText: '192.168.100.1',
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'أدخل عنوان الراوتر'
                            : null,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Username
                    const Text(
                      'اسم المستخدم',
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
                        decoration: const InputDecoration(
                          prefixIcon: Icon(
                            Icons.person_outline_rounded,
                            size: 20,
                            color: AthirColors.textMuted,
                          ),
                          hintText: 'root',
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'أدخل اسم المستخدم'
                            : null,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Password
                    const Text(
                      'كلمة السر',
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
                          prefixIcon: const Icon(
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
                            ? 'أدخل كلمة السر'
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
                                const Text(
                                  'احفظ كلمة السر للمرة القادمة',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AthirColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  c.biometricAvailable
                                      ? 'محمية ببصمة الإصبع على هذا الهاتف.'
                                      : 'محمية ومشفّرة على هذا الهاتف.',
                                  style: const TextStyle(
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
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: AthirColors.onAccent,
                              ),
                            )
                          : Text(
                              isLockout
                                  ? 'متابعة المحاولة'
                                  : (hasError ? 'حاول مرة أخرى' : 'اتصال'),
                            ),
                    ),
                    const SizedBox(height: 20),

                    const Center(
                      child: Text(
                        'يدعم راوتر Huawei HG8145V5',
                        style: TextStyle(
                          fontSize: 12,
                          color: AthirColors.textMuted,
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
}
