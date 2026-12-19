import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';

/// Athir geometric concentric signal logo rendered natively via CustomPainter.
class AthirLogo extends StatelessWidget {
  const AthirLogo({
    super.key,
    this.size = 44,
    this.color,
  });

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _AthirLogoPainter(color: color ?? AthirColors.accent),
    );
  }
}

class _AthirLogoPainter extends CustomPainter {
  const _AthirLogoPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 120.0;
    final center = Offset(60 * s, 60 * s);

    // Center dot (r=12)
    final dotPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 12 * s, dotPaint);

    // Inner arc (r=29, stroke=6, start=-150 deg, sweep=247 deg)
    final innerPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6 * s
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 29 * s),
      -150 * math.pi / 180,
      247 * math.pi / 180,
      false,
      innerPaint,
    );

    // Outer arc (r=45, stroke=5, opacity=0.55, start=-165 deg, sweep=191 deg)
    final outerPaint = Paint()
      ..color = color.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5 * s
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 45 * s),
      -165 * math.pi / 180,
      191 * math.pi / 180,
      false,
      outerPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _AthirLogoPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Top brand header matching Athir screens: logo + "أثير" + optional trailing status/action.
class AthirTopBar extends StatelessWidget {
  const AthirTopBar({
    super.key,
    this.trailing,
    this.subtitle,
  });

  final Widget? trailing;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        children: [
          const AthirLogo(size: 28),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AthirStrings.appName,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AthirColors.textPrimary,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: TextStyle(
                    fontSize: 12,
                    color: AthirColors.textMuted,
                  ),
                ),
            ],
          ),
          const Spacer(),
          ?trailing,
        ],
      ),
    );
  }
}

/// Secondary screen back bar with Arabic parent label.
class AthirBackBar extends StatelessWidget {
  const AthirBackBar({
    super.key,
    required this.parentLabel,
    this.trailing,
  });

  final String parentLabel;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          TextButton.icon(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 16),
            label: Text(
              parentLabel,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AthirColors.textMuted,
              ),
            ),
            style: TextButton.styleFrom(
              foregroundColor: AthirColors.textMuted,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            ),
          ),
          const Spacer(),
          ?trailing,
        ],
      ),
    );
  }
}

/// Standard dark obsidian surface card.
class AthirCard extends StatelessWidget {
  const AthirCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.borderColor,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? AthirColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor ?? AthirColors.border, width: 1),
      ),
      child: child,
    );

    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: content,
      ),
    );
  }
}

/// Section header with title and optional count badge.
class AthirSectionHeader extends StatelessWidget {
  const AthirSectionHeader({
    super.key,
    required this.title,
    this.count,
    this.badgeColor,
    this.trailing,
  });

  final String title;
  final int? count;
  final Color? badgeColor;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = badgeColor ?? AthirColors.textMuted;
    return Row(
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AthirColors.textMuted,
          ),
        ),
        if (count != null) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: c.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '$count',
              style: AthirTheme.mono(size: 11, weight: FontWeight.w600, color: c),
            ),
          ),
        ],
        const Spacer(),
        ?trailing,
      ],
    );
  }
}

/// Compact semantic badge pill.
class AthirPill extends StatelessWidget {
  const AthirPill({
    super.key,
    required this.label,
    required this.color,
    this.backgroundColor,
    this.dot = false,
  });

  final String label;
  final Color color;
  final Color? backgroundColor;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor ?? color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

enum WifiBandScope { all, band5, band24 }

/// 3-way segmented band switcher (الكل / 5 جيجا / 2.4 جيجا).
class AthirBandScopeToggle extends StatelessWidget {
  const AthirBandScopeToggle({
    super.key,
    required this.scope,
    required this.onChanged,
    this.showAll = true,
  });

  final WifiBandScope scope;
  final ValueChanged<WifiBandScope> onChanged;
  final bool showAll;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AthirColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AthirColors.border),
      ),
      child: Row(
        children: [
          if (showAll)
            Expanded(
              child: _SegmentItem(
                label: AthirStrings.tr('الكل', 'All'),
                selected: scope == WifiBandScope.all,
                onTap: () => onChanged(WifiBandScope.all),
              ),
            ),
          Expanded(
            child: _SegmentItem(
              label: AthirStrings.tr('5 جيجا', '5 GHz'),
              selected: scope == WifiBandScope.band5,
              onTap: () => onChanged(WifiBandScope.band5),
            ),
          ),
          Expanded(
            child: _SegmentItem(
              label: AthirStrings.tr('2.4 جيجا', '2.4 GHz'),
              selected: scope == WifiBandScope.band24,
              onTap: () => onChanged(WifiBandScope.band24),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentItem extends StatelessWidget {
  const _SegmentItem({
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
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AthirColors.surfaceElevated : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          border: selected ? Border.all(color: AthirColors.border) : null,
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? AthirColors.textPrimary : AthirColors.textMuted,
          ),
        ),
      ),
    );
  }
}
