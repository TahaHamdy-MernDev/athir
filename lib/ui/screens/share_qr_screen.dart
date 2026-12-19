import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../router/router_models.dart';
import '../../state/router_controller.dart';
import '../widgets/brand_widgets.dart';

/// Screen 12 · Share QR (شارك الواي فاي) — responsive QR + All/5G/2.4G tabs.
/// Uses Column + Expanded (never SliverFillRemaining) because QrImageView uses LayoutBuilder internally.
class ShareQrScreen extends StatefulWidget {
  const ShareQrScreen({
    super.key,
    required this.controller,
    this.initialScope = WifiBandScope.band5,
  });

  final RouterController controller;
  final WifiBandScope initialScope;

  @override
  State<ShareQrScreen> createState() => _ShareQrScreenState();
}

class _ShareQrScreenState extends State<ShareQrScreen> {
  final GlobalKey _qrKey = GlobalKey();
  late WifiBandScope _scope;
  bool _sharing = false;

  @override
  void initState() {
    super.initState();
    _scope = widget.initialScope;
  }

  String _escapeWifiField(String value) {
    return value
        .replaceAll(r'\', r'\\')
        .replaceAll(';', r'\;')
        .replaceAll(',', r'\,')
        .replaceAll(':', r'\:');
  }

  String _buildPayload(WifiBandConfig cfg) {
    return 'WIFI:T:WPA;S:${_escapeWifiField(cfg.ssid)};P:${_escapeWifiField(cfg.wpaKey ?? '')};;';
  }

  Future<void> _shareQrImage(String caption) async {
    setState(() => _sharing = true);
    try {
      final boundary =
          _qrKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;
      final bytes = byteData.buffer.asUint8List();

      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              bytes,
              mimeType: 'image/png',
              name: 'athir-wifi-qr.png',
            ),
          ],
          text: caption,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AthirStrings.tr(
              'تعذر مشاركة صورة الرمز.',
              'Failed to share QR image.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Future<void> _copyPassword(RouterSnapshot snap) async {
    String textToCopy;
    if (_scope == WifiBandScope.all) {
      final p5 = snap.band5.wpaKey ?? '';
      final p24 = snap.band24.wpaKey ?? '';
      if (p5.isEmpty && p24.isEmpty) {
        textToCopy = '';
      } else if (p5 == p24) {
        textToCopy = p5;
      } else {
        textToCopy =
            '5G (${snap.band5.ssid}): $p5\n2.4G (${snap.band24.ssid}): $p24';
      }
    } else {
      final cfg = _scope == WifiBandScope.band5 ? snap.band5 : snap.band24;
      textToCopy = cfg.wpaKey ?? '';
    }

    if (textToCopy.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AthirStrings.tr(
              'كلمة السر غير متاحة من الراوتر حالياً.',
              'Password is not available from the router right now.',
            ),
          ),
        ),
      );
      return;
    }
    await Clipboard.setData(ClipboardData(text: textToCopy));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AthirStrings.tr('تم نسخ كلمة السر.', 'Password copied.')),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final snap = widget.controller.snapshot;
    if (snap == null) {
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              AthirBackBar(parentLabel: AthirStrings.tr('الواي فاي', 'Wi-Fi')),
              Expanded(
                child: Center(
                  child: Text(
                    AthirStrings.tr(
                      'غير متصل بالراوتر حالياً.',
                      'Not connected to the router.',
                    ),
                    style: TextStyle(color: AthirColors.textMuted),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final unified = snap.band5.ssid == snap.band24.ssid &&
        (snap.band5.wpaKey ?? '') == (snap.band24.wpaKey ?? '');
    final showDual = _scope == WifiBandScope.all && !unified;

    final singleCfg =
        _scope == WifiBandScope.band24 ? snap.band24 : snap.band5;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final bigQrSize = (screenWidth - 96).clamp(245.0, 295.0);
    final dualQrSize = ((screenWidth - 116) / 2).clamp(132.0, 168.0);

    final shareCaption = showDual
        ? AthirStrings.tr(
            'شبكات الواي فاي: ${snap.band5.ssid} / ${snap.band24.ssid}',
            'Wi-Fi networks: ${snap.band5.ssid} / ${snap.band24.ssid}',
          )
        : AthirStrings.tr(
            'شبكة الواي فاي: ${singleCfg.ssid}',
            'Wi-Fi network: ${singleCfg.ssid}',
          );

    final missingPassword = showDual
        ? ((snap.band5.wpaKey ?? '').isEmpty &&
            (snap.band24.wpaKey ?? '').isEmpty)
        : (singleCfg.wpaKey ?? '').isEmpty;

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AthirBackBar(parentLabel: AthirStrings.tr('الواي فاي', 'Wi-Fi')),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    AthirStrings.tr('شارك الواي فاي', 'Share Wi-Fi'),
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: AthirColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AthirStrings.tr(
                      'وجّه كاميرا الهاتف الآخر نحو الرمز.',
                      'Point another phone camera at the QR code.',
                    ),
                    style: TextStyle(
                      fontSize: 14,
                      color: AthirColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 18),
                  AthirBandScopeToggle(
                    scope: _scope,
                    onChanged: (v) => setState(() => _scope = v),
                  ),
                ],
              ),
            ),

            // Centered scrollable QR area (safe with QrImageView's internal LayoutBuilder)
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 20,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      RepaintBoundary(
                        key: _qrKey,
                        child: Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: showDual
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _QrTile(
                                      bandLabel:
                                          AthirStrings.tr('5 جيجا', '5 GHz'),
                                      ssid: snap.band5.ssid,
                                      payload: _buildPayload(snap.band5),
                                      size: dualQrSize,
                                    ),
                                    const SizedBox(width: 14),
                                    _QrTile(
                                      bandLabel: AthirStrings.tr(
                                        '2.4 جيجا',
                                        '2.4 GHz',
                                      ),
                                      ssid: snap.band24.ssid,
                                      payload: _buildPayload(snap.band24),
                                      size: dualQrSize,
                                    ),
                                  ],
                                )
                              : Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    QrImageView(
                                      data: _buildPayload(singleCfg),
                                      version: QrVersions.auto,
                                      size: bigQrSize,
                                      padding: const EdgeInsets.all(4),
                                      backgroundColor: Colors.white,
                                      eyeStyle: const QrEyeStyle(
                                        eyeShape: QrEyeShape.square,
                                        color: Color(0xFF0F1114),
                                      ),
                                      dataModuleStyle: const QrDataModuleStyle(
                                        dataModuleShape:
                                            QrDataModuleShape.square,
                                        color: Color(0xFF0F1114),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      singleCfg.ssid.isEmpty
                                          ? 'Wi-Fi'
                                          : singleCfg.ssid,
                                      style: AthirTheme.mono(
                                        size: 16,
                                        weight: FontWeight.w700,
                                        color: const Color(0xFF0F1114),
                                      ),
                                    ),
                                    if (_scope == WifiBandScope.all &&
                                        unified) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        AthirStrings.tr(
                                          'موحّدة · 2.4 و 5 جيجا',
                                          'Unified · 2.4 & 5 GHz',
                                        ),
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AthirColors.accent,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                        ),
                      ),
                      if (missingPassword) ...[
                        const SizedBox(height: 14),
                        Text(
                          AthirStrings.tr(
                            'ملاحظة: لم يُرجع الراوتر كلمة السر الحالية، تأكد من إضافتها من شاشة الواي فاي إن لزم الأمر.',
                            'Note: router did not return the current password. Update it in Wi-Fi settings if needed.',
                          ),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: AthirColors.warning,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),

            // Pinned bottom CTAs
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton.icon(
                    onPressed:
                        _sharing ? null : () => _shareQrImage(shareCaption),
                    icon: const Icon(Icons.share_rounded, size: 18),
                    label: Text(AthirStrings.tr('شارك الرمز', 'Share QR')),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => _copyPassword(snap),
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: Text(
                      AthirStrings.tr('انسخ كلمة السر', 'Copy password'),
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

class _QrTile extends StatelessWidget {
  const _QrTile({
    required this.bandLabel,
    required this.ssid,
    required this.payload,
    required this.size,
  });

  final String bandLabel;
  final String ssid;
  final String payload;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          bandLabel,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AthirColors.accent,
          ),
        ),
        const SizedBox(height: 6),
        QrImageView(
          data: payload,
          version: QrVersions.auto,
          size: size,
          padding: const EdgeInsets.all(2),
          backgroundColor: Colors.white,
          eyeStyle: const QrEyeStyle(
            eyeShape: QrEyeShape.square,
            color: Color(0xFF0F1114),
          ),
          dataModuleStyle: const QrDataModuleStyle(
            dataModuleShape: QrDataModuleShape.square,
            color: Color(0xFF0F1114),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: size,
          child: Text(
            ssid.isEmpty ? 'Wi-Fi' : ssid,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AthirTheme.mono(
              size: 12,
              weight: FontWeight.w700,
              color: const Color(0xFF0F1114),
            ),
          ),
        ),
      ],
    );
  }
}
