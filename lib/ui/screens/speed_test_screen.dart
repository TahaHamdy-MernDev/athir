import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/services/speed_test_service.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/brand_widgets.dart';

/// Active Internet Speed Test screen (Ping, Jitter, Download, Upload)
/// powered by Cloudflare Speed endpoints with strict byte & time caps.
class SpeedTestScreen extends StatefulWidget {
  const SpeedTestScreen({
    super.key,
    this.service,
  });

  final SpeedTestService? service;

  @override
  State<SpeedTestScreen> createState() => _SpeedTestScreenState();
}

class _SpeedTestScreenState extends State<SpeedTestScreen> {
  late final SpeedTestService _service = widget.service ?? SpeedTestService();
  SpeedTestCancelToken? _cancelToken;
  SpeedTestSnapshot _snap = const SpeedTestSnapshot(phase: SpeedTestPhase.idle);

  bool get _isRunning =>
      _snap.phase == SpeedTestPhase.ping ||
      _snap.phase == SpeedTestPhase.download ||
      _snap.phase == SpeedTestPhase.upload;

  @override
  void dispose() {
    _cancelToken?.cancel();
    super.dispose();
  }

  Future<void> _startTest() async {
    if (_isRunning) return;
    _cancelToken?.cancel();
    final token = SpeedTestCancelToken();
    _cancelToken = token;

    setState(() {
      _snap = const SpeedTestSnapshot(phase: SpeedTestPhase.ping, progress: 0.02);
    });

    await _service.run(
      cancelToken: token,
      onUpdate: (next) {
        if (!mounted) return;
        setState(() => _snap = next);
      },
    );
  }

  void _cancelTest() {
    _cancelToken?.cancel();
  }

  String _phaseLabel(SpeedTestPhase p) {
    switch (p) {
      case SpeedTestPhase.idle:
        return AthirStrings.tr('جاهز لقياس السرعة', 'Ready to test');
      case SpeedTestPhase.ping:
        return AthirStrings.tr('جاري قياس الاستجابة (Ping)...', 'Measuring ping...');
      case SpeedTestPhase.download:
        return AthirStrings.tr('جاري قياس سرعة التحميل...', 'Testing download...');
      case SpeedTestPhase.upload:
        return AthirStrings.tr('جاري قياس سرعة الرفع...', 'Testing upload...');
      case SpeedTestPhase.done:
        return AthirStrings.tr('اكتمل الاختبار', 'Test complete');
      case SpeedTestPhase.cancelled:
        return AthirStrings.tr('تم إيقاف الاختبار', 'Test cancelled');
      case SpeedTestPhase.failed:
        return AthirStrings.tr('تعذر إتمام الاختبار', 'Test failed');
    }
  }

  Color _phaseColor(SpeedTestPhase p) {
    switch (p) {
      case SpeedTestPhase.upload:
        return const Color(0xFF60A5FA); // crisp sky-blue for upload
      case SpeedTestPhase.failed:
        return AthirColors.danger;
      case SpeedTestPhase.cancelled:
        return AthirColors.warning;
      case SpeedTestPhase.done:
        return AthirColors.success;
      default:
        return AthirColors.accent;
    }
  }

  String _qualityText(double? dlMbps) {
    if (dlMbps == null) return '';
    if (dlMbps >= 100) {
      return AthirStrings.tr('سرعة فائقة — ممتازة للـ 4K والألعاب والتحميل', 'Ultra-fast — great for 4K, gaming & downloads');
    }
    if (dlMbps >= 35) {
      return AthirStrings.tr('سرعة ممتازة — مستقرة للبث والأجهزة المتعددة', 'Great speed — smooth streaming & multi-device');
    }
    if (dlMbps >= 15) {
      return AthirStrings.tr('سرعة جيدة — مناسبة للتصفح والفيديو HD', 'Good speed — suitable for browsing & HD video');
    }
    return AthirStrings.tr('سرعة منخفضة — تحقق من الشبكة أو الأجهزة المتصلة', 'Low speed — check network or connected devices');
  }

  double _gaugeFraction(double mbps) {
    if (mbps <= 0) return 0;
    // Smooth logarithmic-feel scale: 0..250 Mbps
    final normalized = math.log(1 + mbps / 8.0) / math.log(1 + 250.0 / 8.0);
    return normalized.clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final phaseColor = _phaseColor(_snap.phase);
    final displayMbps = _snap.phase == SpeedTestPhase.upload
        ? (_snap.uploadMbps ?? _snap.liveMbps)
        : (_snap.phase == SpeedTestPhase.done
            ? (_snap.downloadMbps ?? 0)
            : _snap.liveMbps);

    final gaugeValue = _snap.phase == SpeedTestPhase.idle
        ? 0.0
        : (_snap.phase == SpeedTestPhase.ping
            ? 0.08
            : _gaugeFraction(displayMbps));

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AthirBackBar(
              parentLabel: AthirStrings.tr('الرئيسية', 'Home'),
              trailing: AthirPill(
                label: 'Cloudflare',
                color: AthirColors.textMuted,
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                children: [
                  Text(
                    AthirStrings.tr('اختبار سرعة الإنترنت', 'Internet Speed Test'),
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: AthirColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AthirStrings.tr(
                      'قياس فعلي للتحميل والرفع والاستجابة من جهازك الحالي.',
                      'Measures real download, upload & latency from this device.',
                    ),
                    style: TextStyle(
                      fontSize: 13,
                      color: AthirColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Gauge Hero Card
                  AthirCard(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                    child: Column(
                      children: [
                        AthirPill(
                          label: _phaseLabel(_snap.phase),
                          color: phaseColor,
                          dot: _isRunning,
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          height: 185,
                          width: 240,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween<double>(end: gaugeValue),
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            builder: (context, animVal, _) {
                              return Stack(
                                alignment: Alignment.center,
                                children: [
                                  CustomPaint(
                                    size: const Size(230, 180),
                                    painter: _SpeedGaugePainter(
                                      fraction: animVal,
                                      activeColor: phaseColor,
                                      trackColor: AthirColors.surfaceElevated,
                                    ),
                                  ),
                                  Positioned(
                                    bottom: 24,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Directionality(
                                          textDirection: TextDirection.ltr,
                                          child: Text(
                                            _snap.phase == SpeedTestPhase.idle
                                                ? '--'
                                                : displayMbps.toStringAsFixed(1),
                                            style: AthirTheme.mono(
                                              size: 42,
                                              weight: FontWeight.w700,
                                              color: AthirColors.textPrimary,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          'Mbps',
                                          style: AthirTheme.mono(
                                            size: 13,
                                            color: AthirColors.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 8),
                        // Linear phase progress bar
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: _snap.phase == SpeedTestPhase.idle
                                ? 0
                                : _snap.progress.clamp(0.0, 1.0),
                            minHeight: 5,
                            backgroundColor: AthirColors.surfaceElevated,
                            valueColor: AlwaysStoppedAnimation<Color>(phaseColor),
                          ),
                        ),
                        if (_snap.phase == SpeedTestPhase.done &&
                            _snap.downloadMbps != null) ...[
                          const SizedBox(height: 14),
                          Text(
                            _qualityText(_snap.downloadMbps),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: AthirColors.success,
                            ),
                          ),
                        ],
                        if (_snap.phase == SpeedTestPhase.failed) ...[
                          const SizedBox(height: 14),
                          Text(
                            AthirStrings.tr(
                              'تأكد من اتصالك بالإنترنت وحاول مرة أخرى.',
                              'Check your internet connection and try again.',
                            ),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: AthirColors.danger,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 3 Metric Cards: Download, Upload, Ping
                  Row(
                    children: [
                      Expanded(
                        child: _MetricTile(
                          icon: Icons.south_rounded,
                          iconColor: AthirColors.accent,
                          label: AthirStrings.tr('التحميل', 'Download'),
                          value: _snap.downloadMbps == null
                              ? '--'
                              : _snap.downloadMbps!.toStringAsFixed(1),
                          unit: 'Mbps',
                          highlight: _snap.phase == SpeedTestPhase.download,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _MetricTile(
                          icon: Icons.north_rounded,
                          iconColor: const Color(0xFF60A5FA),
                          label: AthirStrings.tr('الرفع', 'Upload'),
                          value: _snap.uploadMbps == null
                              ? '--'
                              : _snap.uploadMbps!.toStringAsFixed(1),
                          unit: 'Mbps',
                          highlight: _snap.phase == SpeedTestPhase.upload,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _MetricTile(
                          icon: Icons.speed_rounded,
                          iconColor: AthirColors.warning,
                          label: AthirStrings.tr('الاستجابة (Ping)', 'Ping'),
                          value: _snap.pingMs == null
                              ? '--'
                              : _snap.pingMs!.round().toString(),
                          unit: 'ms',
                          highlight: _snap.phase == SpeedTestPhase.ping,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _MetricTile(
                          icon: Icons.graphic_eq_rounded,
                          iconColor: AthirColors.textMuted,
                          label: AthirStrings.tr('التذبذب (Jitter)', 'Jitter'),
                          value: _snap.jitterMs == null
                              ? '--'
                              : _snap.jitterMs!.toStringAsFixed(1),
                          unit: 'ms',
                          highlight: false,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Pinned Primary Action Button
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: _isRunning
                  ? OutlinedButton.icon(
                      onPressed: _cancelTest,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        foregroundColor: AthirColors.danger,
                        side: BorderSide(
                          color: AthirColors.danger.withValues(alpha: 0.5),
                        ),
                      ),
                      icon: const Icon(Icons.stop_circle_outlined, size: 20),
                      label: Text(
                        AthirStrings.tr('إيقاف الاختبار', 'Stop test'),
                      ),
                    )
                  : FilledButton.icon(
                      onPressed: _startTest,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                      ),
                      icon: Icon(
                        _snap.phase == SpeedTestPhase.done
                            ? Icons.refresh_rounded
                            : Icons.play_arrow_rounded,
                        size: 22,
                      ),
                      label: Text(
                        _snap.phase == SpeedTestPhase.done
                            ? AthirStrings.tr('إعادة الاختبار', 'Run again')
                            : AthirStrings.tr(
                                'ابدأ اختبار السرعة',
                                'Start speed test',
                              ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.unit,
    required this.highlight,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final String unit;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return AthirCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      borderColor: highlight ? iconColor.withValues(alpha: 0.65) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: iconColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: AthirColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  value,
                  style: AthirTheme.mono(
                    size: 22,
                    weight: FontWeight.w700,
                    color: AthirColors.textPrimary,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  unit,
                  style: AthirTheme.mono(
                    size: 11,
                    color: AthirColors.textMuted,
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

class _SpeedGaugePainter extends CustomPainter {
  const _SpeedGaugePainter({
    required this.fraction,
    required this.activeColor,
    required this.trackColor,
  });

  final double fraction;
  final Color activeColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.72);
    final radius = math.min(size.width / 2, size.height * 0.68) - 14;
    const startAngle = math.pi * 0.85;
    const sweepTotal = math.pi * 1.30;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepTotal,
      false,
      trackPaint,
    );

    if (fraction > 0.005) {
      final activePaint = Paint()
        ..color = activeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepTotal * fraction.clamp(0.0, 1.0),
        false,
        activePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SpeedGaugePainter oldDelegate) =>
      oldDelegate.fraction != fraction ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.trackColor != trackColor;
}
