import 'dart:convert';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/l10n/router_error_text.dart';
import '../../core/theme/app_theme.dart';
import '../../router/router_errors.dart';
import '../../router/router_models.dart';
import '../../state/router_controller.dart';
import '../widgets/brand_widgets.dart';
import 'error_report_screen.dart';
import 'share_qr_screen.dart';

/// Screen 11 · Wi-Fi Settings (شبكة الواي فاي) — with All/5G/2.4G tabs & password generator.
class WifiTab extends StatefulWidget {
  const WifiTab({super.key, required this.controller});

  final RouterController controller;

  @override
  State<WifiTab> createState() => _WifiTabState();
}

class _WifiTabState extends State<WifiTab> {
  static const _upper = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
  static const _lower = 'abcdefghijkmnpqrstuvwxyz';
  static const _digits = '23456789';
  static const _allChars = '$_upper$_lower$_digits';

  WifiBandScope _scope = WifiBandScope.all;
  bool _obscurePassword = true;
  bool _isolation = false;
  bool _hideSsid = false;
  bool _enable24 = true;
  bool _enable5 = true;
  int _maxDevices = 5;
  int _initialMaxDevices = 5;

  final TextEditingController _ssidController = TextEditingController();
  final TextEditingController _passController = TextEditingController();
  String _syncedKey = '';
  String _initialPass = '';
  String? _stepStatus;

  void _syncFromSnapshot(RouterSnapshot snap) {
    final key = '${_scope.name}_${snap.fetchedAt.millisecondsSinceEpoch}';
    if (_syncedKey == key) return;
    _syncedKey = key;

    _enable24 = snap.band24.enabled;
    _enable5 = snap.band5.enabled;

    if (_scope == WifiBandScope.all) {
      final sameSsid = snap.band5.ssid == snap.band24.ssid;
      final samePass = (snap.band5.wpaKey ?? '') == (snap.band24.wpaKey ?? '');
      _ssidController.text = sameSsid ? snap.band5.ssid : snap.band24.ssid;
      _passController.text = samePass ? (snap.band5.wpaKey ?? '') : '';
      _initialPass = _passController.text;
      _isolation = snap.band5.isolation && snap.band24.isolation;
      _hideSsid = !snap.band5.broadcastEnabled && !snap.band24.broadcastEnabled;
      _maxDevices = snap.band24.maxAssociatedDevices.clamp(1, 32);
      _initialMaxDevices = _maxDevices;
    } else {
      final cfg = _scope == WifiBandScope.band5 ? snap.band5 : snap.band24;
      _ssidController.text = cfg.ssid;
      _passController.text = cfg.wpaKey ?? '';
      _initialPass = _passController.text;
      _isolation = cfg.isolation;
      _hideSsid = !cfg.broadcastEnabled;
      _maxDevices = cfg.maxAssociatedDevices.clamp(1, 32);
      _initialMaxDevices = _maxDevices;
    }
  }

  @override
  void dispose() {
    _ssidController.dispose();
    _passController.dispose();
    super.dispose();
  }

  void _generatePassword() {
    final rng = Random.secure();
    final chars = <String>[
      _upper[rng.nextInt(_upper.length)],
      _lower[rng.nextInt(_lower.length)],
      _digits[rng.nextInt(_digits.length)],
      for (var i = 0; i < 9; i++) _allChars[rng.nextInt(_allChars.length)],
    ]..shuffle(rng);

    setState(() {
      _passController.text = chars.join();
      _obscurePassword = false;
    });
  }

  ({String label, Color color, double progress})? _evaluateStrength(String p) {
    if (p.isEmpty) return null;
    if (p.length < 8) {
      return (
        label: AthirStrings.tr('ضعيفة (أقل من 8 أحرف)', 'Weak (< 8 chars)'),
        color: AthirColors.danger,
        progress: 0.25,
      );
    }
    var score = 0;
    if (p.length >= 10) score++;
    if (p.length >= 12) score++;
    if (RegExp(r'[A-Z]').hasMatch(p) && RegExp(r'[a-z]').hasMatch(p)) score++;
    if (RegExp(r'[0-9]').hasMatch(p)) score++;
    if (score >= 3) {
      return (
        label: AthirStrings.tr('قوية', 'Strong'),
        color: AthirColors.success,
        progress: 1.0,
      );
    }
    return (
      label: AthirStrings.tr('متوسطة', 'Medium'),
      color: AthirColors.warning,
      progress: 0.62,
    );
  }

  String? _validateSsid(String ssid) {
    if (ssid.isEmpty) {
      return AthirStrings.tr('أدخل اسم الشبكة أولاً.', 'Enter network name first.');
    }
    if (!RegExp(r'^[\x20-\x7E]+$').hasMatch(ssid)) {
      return AthirStrings.tr(
        'اسم الشبكة يجب أن يحتوي على حروف إنجليزية وأرقام ورموز بسيطة فقط (بدون عربي).',
        'Network name must use ASCII characters only (no Arabic).',
      );
    }
    if (utf8.encode(ssid).length > 32) {
      return AthirStrings.tr(
        'اسم الشبكة يجب ألا يتجاوز 32 بايت.',
        'Network name must be 32 bytes or fewer.',
      );
    }
    return null;
  }

  String? _validatePassword(String pass) {
    if (pass.isEmpty) return null;
    final isHex64 = RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(pass);
    if (isHex64) return null;
    if (pass.length < 8 || pass.length > 63) {
      return AthirStrings.tr(
        'كلمة السر يجب أن تكون بين 8 و 63 حرفاً (أو 64 حرف hex).',
        'Password must be 8–63 characters (or 64 hex characters).',
      );
    }
    if (!RegExp(r'^[\x20-\x7E]+$').hasMatch(pass)) {
      return AthirStrings.tr(
        'كلمة السر يجب أن تحتوي على حروف إنجليزية وأرقام ورموز قياسية فقط.',
        'Password must use printable ASCII characters only.',
      );
    }
    return null;
  }

  Future<void> _save() async {
    final ssid = _ssidController.text.trim();
    final pass = _passController.text;

    final ssidErr = _validateSsid(ssid);
    if (ssidErr != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ssidErr)));
      return;
    }

    final passChanged = pass.isNotEmpty && pass != _initialPass;
    if (passChanged) {
      final passErr = _validatePassword(pass);
      if (passErr != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(passErr)));
        return;
      }
    }

    final isAll = _scope == WifiBandScope.all;
    if (isAll && !_enable24 && !_enable5) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AthirStrings.tr(
              'لا يمكن إيقاف الشبكتين (2.4 و 5 جيجا) معاً حتى لا تفقد الاتصال بالراوتر.',
              'Cannot disable both 2.4 GHz and 5 GHz radios at the same time.',
            ),
          ),
        ),
      );
      return;
    }

    setState(() => _stepStatus = AthirStrings.tr(
      isAll
          ? 'جاري حفظ الشبكتين معاً في طلب واحد…'
          : 'جاري التحقق من جاهزية الراوتر وحفظ الإعدادات…',
      isAll
          ? 'Saving both bands in a single request…'
          : 'Checking router readiness and saving settings…',
    ));

    final WifiSaveOutcome outcome;
    if (isAll) {
      outcome = await widget.controller.updateWifiBothBandsAtomic(
        ssid: ssid,
        broadcastEnabled: !_hideSsid,
        enable24: _enable24,
        enable5: _enable5,
        wpaKey: passChanged ? pass : null,
      );
    } else {
      final targetBand =
          _scope == WifiBandScope.band5 ? WifiBand.band5 : WifiBand.band24;
      final maxChanged = _maxDevices != _initialMaxDevices;
      outcome = await widget.controller.updateWifiBand(
        targetBand,
        WifiPatch(
          ssid: ssid,
          wpaKey: passChanged ? pass : null,
          isolation: _isolation,
          broadcastEnabled: !_hideSsid,
          // Only send maxAssociatedDevices when the user explicitly changed it.
          maxAssociatedDevices: maxChanged ? _maxDevices : null,
        ),
      );
    }

    if (!mounted) return;
    setState(() => _stepStatus = null);

    if (outcome == WifiSaveOutcome.confirmed) {
      _initialPass = pass;
      _initialMaxDevices = _maxDevices;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAll
                ? AthirStrings.tr(
                    'تم حفظ إعدادات الشبكتين (2.4 و 5 جيجا) معاً وتأكيدها.',
                    'Both 2.4 GHz and 5 GHz settings saved and verified.',
                  )
                : AthirStrings.tr(
                    'تم حفظ إعدادات الواي فاي وتأكيدها من الراوتر.',
                    'Wi-Fi settings saved and verified.',
                  ),
          ),
        ),
      );
      return;
    }

    if (outcome == WifiSaveOutcome.sentUnverified) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 6),
          content: Text(
            AthirStrings.tr(
              'تم إرسال الإعدادات ولكن انقطع الاتصال قبل التأكد. اتصل بالشبكة وحدّث للتحقق.',
              'Settings were sent, but connection dropped before verification. Reconnect and refresh to verify.',
            ),
          ),
        ),
      );
      return;
    }

    final err = widget.controller.lastError;
    if (err != null && err.isReportableServerError) {
      await ErrorReportScreen.open(
        context,
        error: err,
        action: 'saveWifi(${_scope.name})',
        firmwareVersion: widget.controller.snapshot?.vitals.softwareVersion,
        onRetry: _save,
      );
      return;
    }

    final friendly = err != null ? friendlyErrorFor(err.code, statusCode: err.statusCode) : null;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          friendly?.title ??
              AthirStrings.tr(
                'تعذر حفظ إعدادات الواي فاي.',
                'Failed to save Wi-Fi settings.',
              ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final snap = c.snapshot;
    if (snap == null) return const SizedBox.shrink();

    _syncFromSnapshot(snap);
    final isAll = _scope == WifiBandScope.all;
    final sameSsid = snap.band5.ssid == snap.band24.ssid;
    final samePass = (snap.band5.wpaKey ?? '') == (snap.band24.wpaKey ?? '');
    final strength = _evaluateStrength(_passController.text);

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
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        AthirStrings.tr('شبكة الواي فاي', 'Wi-Fi settings'),
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: AthirColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 16),

                      AthirBandScopeToggle(
                        scope: _scope,
                        showAll: true,
                        onChanged: (v) {
                          setState(() {
                            _scope = v;
                            _syncedKey = '';
                          });
                        },
                      ),
                      const SizedBox(height: 18),

                      if (isAll) ...[
                        AthirCard(
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        AthirStrings.tr(
                                          'تشغيل شبكة 2.4 جيجا',
                                          'Enable 2.4 GHz Wi-Fi',
                                        ),
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                          color: AthirColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    Switch(
                                      value: _enable24,
                                      onChanged: (v) =>
                                          setState(() => _enable24 = v),
                                    ),
                                  ],
                                ),
                              ),
                              const Divider(height: 1),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        AthirStrings.tr(
                                          'تشغيل شبكة 5 جيجا',
                                          'Enable 5 GHz Wi-Fi',
                                        ),
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                          color: AthirColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    Switch(
                                      value: _enable5,
                                      onChanged: (v) =>
                                          setState(() => _enable5 = v),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // SSID
                      Text(
                        AthirStrings.tr('اسم الشبكة (SSID)', 'Network name (SSID)'),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: AthirColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: TextField(
                          controller: _ssidController,
                          style: AthirTheme.mono(size: 14),
                          decoration: InputDecoration(
                            hintText: isAll && !sameSsid
                                ? AthirStrings.tr(
                                    'اتركه فارغاً للإبقاء على اسم كل شبكة',
                                    'Leave empty to keep each band name',
                                  )
                                : 'Athir_5G',
                          ),
                        ),
                      ),
                      if (isAll && !sameSsid) ...[
                        const SizedBox(height: 6),
                        Text(
                          AthirStrings.tr(
                            'الأسماء الحالية مختلفة (${snap.band5.ssid} · ${snap.band24.ssid}). اكتب اسماً جديداً فقط إذا أردت توحيدهما.',
                            'Current names differ (${snap.band5.ssid} · ${snap.band24.ssid}). Enter a name only to unify them.',
                          ),
                          style: TextStyle(
                            fontSize: 11,
                            color: AthirColors.textMuted,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),

                      // Password + Suggest button
                      Row(
                        children: [
                          Text(
                            AthirStrings.tr('كلمة السر', 'Password'),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: AthirColors.textMuted,
                            ),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: _generatePassword,
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            icon: const Icon(
                              Icons.auto_awesome_rounded,
                              size: 15,
                            ),
                            label: Text(
                              AthirStrings.tr('اقترح كلمة سر', 'Suggest'),
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: TextField(
                          controller: _passController,
                          obscureText: _obscurePassword,
                          onChanged: (_) => setState(() {}),
                          style: AthirTheme.mono(size: 14),
                          decoration: InputDecoration(
                            hintText: isAll && !samePass
                                ? AthirStrings.tr(
                                    'اكتب كلمة سر جديدة لتوحيد الشبكتين',
                                    'Enter a new password to unify both bands',
                                  )
                                : '••••••••••',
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
                          ),
                        ),
                      ),
                      if (strength != null) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: strength.progress,
                                  minHeight: 4,
                                  backgroundColor: AthirColors.surfaceElevated,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    strength.color,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              strength.label,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: strength.color,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 18),

                      // Hide SSID, AP Isolation & Max devices card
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
                                  Expanded(
                                    child: Text(
                                      AthirStrings.tr(
                                        'إخفاء اسم الشبكة',
                                        'Hide network name (SSID)',
                                      ),
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: AthirColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  Switch(
                                    value: _hideSsid,
                                    onChanged: (v) =>
                                        setState(() => _hideSsid = v),
                                  ),
                                ],
                              ),
                            ),
                            if (!isAll) ...[
                              const Divider(height: 1),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        AthirStrings.tr(
                                          'عزل الأجهزة (AP Isolation)',
                                          'AP Isolation',
                                        ),
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                          color: AthirColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    Switch(
                                      value: _isolation,
                                      onChanged: (v) =>
                                          setState(() => _isolation = v),
                                    ),
                                  ],
                                ),
                              ),
                              const Divider(height: 1),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        AthirStrings.tr(
                                          'أقصى عدد أجهزة',
                                          'Max connected devices',
                                        ),
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                          color: AthirColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    _StepperButton(
                                      icon: Icons.remove_rounded,
                                      onTap: _maxDevices > 1
                                          ? () => setState(() => _maxDevices--)
                                          : null,
                                    ),
                                    SizedBox(
                                      width: 44,
                                      child: Center(
                                        child: Text(
                                          '$_maxDevices',
                                          style: AthirTheme.mono(
                                            size: 15,
                                            weight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                    _StepperButton(
                                      icon: Icons.add_rounded,
                                      onTap: _maxDevices < 32
                                          ? () => setState(() => _maxDevices++)
                                          : null,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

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
                                  'تغيير الاسم أو كلمة السر يفصل كل الأجهزة، ومنها هذا الهاتف، ثم تعيد الاتصال.',
                                  'Changing the name or password disconnects all devices briefly, including this phone.',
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

                      const Spacer(),
                      const SizedBox(height: 22),

                      if (_stepStatus != null) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            _stepStatus!,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AthirColors.accent,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],

                      FilledButton(
                        onPressed: c.isBusy ? null : _save,
                        child: c.isBusy
                            ? SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AthirColors.onAccent,
                                ),
                              )
                            : Text(
                                isAll
                                    ? AthirStrings.tr(
                                        'حفظ للشبكتين معاً',
                                        'Save both bands',
                                      )
                                    : AthirStrings.tr(
                                        'حفظ التغييرات',
                                        'Save changes',
                                      ),
                              ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ShareQrScreen(
                              controller: c,
                              initialScope: _scope,
                            ),
                          ),
                        ),
                        icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                        label: Text(
                          AthirStrings.tr('شارك بـ QR', 'Share QR'),
                        ),
                      ),
                      const SizedBox(height: 18),
                      _BandwidthSaverCard(controller: c),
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

class _BandwidthSaverCard extends StatefulWidget {
  const _BandwidthSaverCard({required this.controller});

  final RouterController controller;

  @override
  State<_BandwidthSaverCard> createState() => _BandwidthSaverCardState();
}

class _BandwidthSaverCardState extends State<_BandwidthSaverCard> {
  late String _standard;
  late int _power;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final b24 = widget.controller.snapshot?.band24;
    _standard = _normalizeStandard(b24?.standard ?? '11bgn');
    _power = b24?.transmitPower ?? 100;
  }

  String _normalizeStandard(String raw) {
    final s = raw.toLowerCase();
    if (s == '11b' || s == '802.11b') return '11b';
    if (s == '11g' || s == '802.11g') return '11g';
    if (s == '11bg' || s == '802.11b/g') return '11bg';
    return '11bgn';
  }

  Future<void> _apply() async {
    setState(() => _saving = true);
    final ok = await widget.controller.apply2gBandwidthSaver(
      standard: _standard,
      transmitPower: _power,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? AthirStrings.tr(
                  'تم تحديث وضع توفير الباقة لشبكة 2.4G بنجاح.',
                  '2.4 GHz bandwidth saver updated successfully.',
                )
              : (widget.controller.errorMessage ??
                  AthirStrings.tr(
                    'تعذر تطبيق وضع التوفير.',
                    'Failed to apply bandwidth saver.',
                  )),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final modes = <({String id, String label, String sub})>[
      (
        id: '11b',
        label: AthirStrings.tr('اقتصادي', 'Saver'),
        sub: '802.11b (~5M)',
      ),
      (
        id: '11g',
        label: AthirStrings.tr('متوسط', 'Medium'),
        sub: '802.11g',
      ),
      (
        id: '11bgn',
        label: AthirStrings.tr('كامل', 'Full'),
        sub: '802.11b/g/n',
      ),
    ];
    const powers = [20, 40, 60, 80, 100];

    return AthirCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.eco_rounded, size: 18, color: AthirColors.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AthirStrings.tr('وضع توفير الباقة (2.4G)', 'Bandwidth saver (2.4G)'),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AthirColors.textPrimary,
                  ),
                ),
              ),
              AthirPill(
                label: _standard == '11b'
                    ? AthirStrings.tr('موفّر', 'Eco')
                    : _standard.toUpperCase(),
                color: _standard == '11b'
                    ? AthirColors.success
                    : AthirColors.textMuted,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            AthirStrings.tr(
              'تقليل معيار البث على 2.4G يخفض السرعة القصوى لتوفير الباقة بدون التأثير على شبكة 5G.',
              'Lowering 2.4 GHz mode caps speed to save data quota without affecting 5 GHz.',
            ),
            style: TextStyle(fontSize: 12, color: AthirColors.textMuted, height: 1.4),
          ),
          const SizedBox(height: 12),
          Row(
            children: modes.map((m) {
              final selected = _standard == m.id;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: InkWell(
                    onTap: () => setState(() => _standard = m.id),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                      decoration: BoxDecoration(
                        color: selected
                            ? AthirColors.accent.withValues(alpha: 0.14)
                            : AthirColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: selected ? AthirColors.accent : AthirColors.border,
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(
                            m.label,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: selected
                                  ? AthirColors.accent
                                  : AthirColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              m.sub,
                              style: AthirTheme.mono(
                                size: 10,
                                color: AthirColors.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          Text(
            AthirStrings.tr('قوة إشارة البث (TX Power)', 'Transmit power (TX Power)'),
            style: TextStyle(fontSize: 12, color: AthirColors.textMuted),
          ),
          const SizedBox(height: 8),
          Row(
            children: powers.map((p) {
              final selected = _power == p;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: InkWell(
                    onTap: () => setState(() => _power = p),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected
                            ? AthirColors.accent.withValues(alpha: 0.14)
                            : AthirColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: selected ? AthirColors.accent : AthirColors.border,
                        ),
                      ),
                      child: Text(
                        '$p%',
                        style: AthirTheme.mono(
                          size: 12,
                          weight: selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected
                              ? AthirColors.accent
                              : AthirColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          OutlinedButton(
            onPressed: (_saving || widget.controller.isBusy) ? null : _apply,
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    AthirStrings.tr(
                      'تطبيق وضع توفير الباقة',
                      'Apply bandwidth saver',
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({required this.icon, this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: AthirColors.surfaceElevated,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AthirColors.border),
        ),
        child: Icon(
          icon,
          size: 18,
          color: onTap == null ? AthirColors.border : AthirColors.textPrimary,
        ),
      ),
    );
  }
}
