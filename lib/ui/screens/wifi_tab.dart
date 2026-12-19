import 'dart:math';

import 'package:material_ui/material_ui.dart';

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
      _maxDevices = snap.band5.maxAssociatedDevices.clamp(1, 32);
    } else {
      final cfg = _scope == WifiBandScope.band5 ? snap.band5 : snap.band24;
      _ssidController.text = cfg.ssid;
      _passController.text = cfg.wpaKey ?? '';
      _isolation = cfg.isolation;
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
      return (label: 'ضعيفة (أقل من 8 أحرف)', color: AthirColors.danger, progress: 0.25);
    }
    var score = 0;
    if (p.length >= 10) score++;
    if (p.length >= 12) score++;
    if (RegExp(r'[A-Z]').hasMatch(p) && RegExp(r'[a-z]').hasMatch(p)) score++;
    if (RegExp(r'[0-9]').hasMatch(p)) score++;
    if (score >= 3) {
      return (label: 'قوية', color: AthirColors.success, progress: 1.0);
    }
    return (label: 'متوسطة', color: AthirColors.warning, progress: 0.62);
  }

  Future<void> _save() async {
    final ssid = _ssidController.text.trim();
    final pass = _passController.text;

    if (_scope != WifiBandScope.all && ssid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أدخل اسم الشبكة أولاً.')),
      );
      return;
    }

    if (pass.isNotEmpty && pass.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('كلمة السر يجب أن تكون 8 أحرف على الأقل.')),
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
                  ? 'تم حفظ الإعدادات للشبكتين (2.4 و 5 جيجا).'
                  : 'تم حفظ إعدادات الواي فاي بنجاح.')
              : (widget.controller.errorMessage ?? 'تعذر حفظ إعدادات الواي فاي.'),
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
                      const Text(
                        'شبكة الواي فاي',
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
                      const Text(
                        'اسم الشبكة (SSID)',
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
                                ? 'اتركه فارغاً للإبقاء على اسم كل شبكة'
                                : 'Athir_5G',
                          ),
                        ),
                      ),
                      if (isAll && !sameSsid) ...[
                        const SizedBox(height: 6),
                        Text(
                          'الأسماء الحالية مختلفة (${snap.band5.ssid} · ${snap.band24.ssid}). اكتب اسماً جديداً فقط إذا أردت توحيدهما.',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AthirColors.textMuted,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),

                      // Password + Suggest button
                      Row(
                        children: [
                          const Text(
                            'كلمة السر',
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
                            label: const Text(
                              'اقترح كلمة سر',
                              style: TextStyle(fontSize: 12),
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
                                ? 'اكتب كلمة سر جديدة لتوحيد الشبكتين'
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

                      // AP Isolation & Max devices card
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
                                  const Expanded(
                                    child: Text(
                                      'عزل الأجهزة (AP Isolation)',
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
                                  const Expanded(
                                    child: Text(
                                      'أقصى عدد أجهزة',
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
                                'تغيير الاسم أو كلمة السر يفصل كل الأجهزة، ومنها هذا الهاتف، ثم تعيد الاتصال.',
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
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AthirColors.onAccent,
                                ),
                              )
                            : Text(
                                isAll ? 'حفظ للشبكتين' : 'حفظ التغييرات',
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
                        label: const Text('شارك بـ QR'),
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
