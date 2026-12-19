import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../router/router_models.dart';
import '../../state/router_controller.dart';
import '../widgets/brand_widgets.dart';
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
  int _maxDevices = 16;

  final TextEditingController _ssidController = TextEditingController();
  final TextEditingController _passController = TextEditingController();
  String _syncedKey = '';

  void _syncFromSnapshot(RouterSnapshot snap) {
    final key = '${_scope.name}_${snap.fetchedAt.millisecondsSinceEpoch}';
    if (_syncedKey == key) return;
    _syncedKey = key;

    if (_scope == WifiBandScope.all) {
      final sameSsid = snap.band5.ssid == snap.band24.ssid;
      final samePass = (snap.band5.wpaKey ?? '') == (snap.band24.wpaKey ?? '');
      _ssidController.text = sameSsid ? snap.band5.ssid : '';
      _passController.text = samePass ? (snap.band5.wpaKey ?? '') : '';
      _isolation = snap.band5.isolation && snap.band24.isolation;
      _hideSsid = !snap.band5.broadcastEnabled && !snap.band24.broadcastEnabled;
      _maxDevices = snap.band5.maxAssociatedDevices.clamp(1, 32);
    } else {
      final cfg = _scope == WifiBandScope.band5 ? snap.band5 : snap.band24;
      _ssidController.text = cfg.ssid;
      _passController.text = cfg.wpaKey ?? '';
      _isolation = cfg.isolation;
      _hideSsid = !cfg.broadcastEnabled;
      _maxDevices = cfg.maxAssociatedDevices.clamp(1, 32);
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

  Future<void> _save() async {
    final ssid = _ssidController.text.trim();
    final pass = _passController.text;

    if (_scope != WifiBandScope.all && ssid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AthirStrings.tr('أدخل اسم الشبكة أولاً.', 'Enter network name first.'),
          ),
        ),
      );
      return;
    }

    if (pass.isNotEmpty && pass.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AthirStrings.tr(
              'كلمة السر يجب أن تكون 8 أحرف على الأقل.',
              'Password must be at least 8 characters.',
            ),
          ),
        ),
      );
      return;
    }

    final bool ok;
    if (_scope == WifiBandScope.all) {
      ok = await widget.controller.updateWifiBothBands(
        WifiPatch(
          ssid: ssid.isNotEmpty ? ssid : null,
          wpaKey: pass.isNotEmpty ? pass : null,
          isolation: _isolation,
          broadcastEnabled: !_hideSsid,
          maxAssociatedDevices: _maxDevices,
        ),
      );
    } else {
      ok = await widget.controller.updateWifiBand(
        _scope == WifiBandScope.band5 ? WifiBand.band5 : WifiBand.band24,
        WifiPatch(
          ssid: ssid,
          wpaKey: pass.isNotEmpty ? pass : null,
          isolation: _isolation,
          broadcastEnabled: !_hideSsid,
          maxAssociatedDevices: _maxDevices,
        ),
      );
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? (_scope == WifiBandScope.all
                  ? AthirStrings.tr(
                      'تم حفظ الإعدادات للشبكتين (2.4 و 5 جيجا).',
                      'Saved settings for both 2.4 & 5 GHz bands.',
                    )
                  : AthirStrings.tr(
                      'تم حفظ إعدادات الواي فاي بنجاح.',
                      'Wi-Fi settings saved.',
                    ))
              : (widget.controller.errorMessage ??
                  AthirStrings.tr(
                    'تعذر حفظ إعدادات الواي فاي.',
                    'Failed to save Wi-Fi settings.',
                  )),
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
                        onChanged: (v) {
                          setState(() {
                            _scope = v;
                            _syncedKey = '';
                          });
                        },
                      ),
                      const SizedBox(height: 18),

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
                                        'حفظ للشبكتين',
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
