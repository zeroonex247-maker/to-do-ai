import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

class ProgressRing extends StatelessWidget {
  final double progress;
  final double size;
  final double strokeWidth;
  final Color? activeColor;
  final Widget? child;

  const ProgressRing({
    super.key,
    required this.progress,
    this.size = 44,
    this.strokeWidth = 4.5,
    this.activeColor,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RingPainter(
          progress: progress.clamp(0, 1),
          strokeWidth: strokeWidth,
          trackColor: p.borderSubtle,
          activeColor: activeColor ?? p.accent,
        ),
        child: Center(child: child),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final double strokeWidth;
  final Color trackColor;
  final Color activeColor;

  _RingPainter({
    required this.progress,
    required this.strokeWidth,
    required this.trackColor,
    required this.activeColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (min(size.width, size.height) - strokeWidth) / 2;
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final activePaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = strokeWidth;

    canvas.drawCircle(center, radius, trackPaint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -pi / 2,
      2 * pi * progress,
      false,
      activePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.trackColor != trackColor;
}

class EditorialCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;

  const EditorialCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: color ?? p.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.borderSubtle),
          ),
          child: child,
        ),
      ),
    );
  }
}

class HeatmapGrid extends StatelessWidget {
  final List<HeatmapDay> days;
  final ValueChanged<HeatmapDay>? onSelect;

  const HeatmapGrid({super.key, required this.days, this.onSelect});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final columns = (days.length / 7).ceil();

    Color cellColor(int level) {
      return switch (level) {
        -1 => p.freeze.withValues(alpha: 0.72),
        1 => p.heat1,
        2 => p.heat2,
        3 => p.heat3,
        4 => p.heat4,
        _ => p.heat0,
      };
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      reverse: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: List.generate(columns, (col) {
          return Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Column(
              children: List.generate(7, (row) {
                final idx = col * 7 + row;
                if (idx >= days.length) {
                  return const SizedBox(width: 15, height: 15);
                }
                final day = days[idx];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: GestureDetector(
                    onTap: onSelect != null ? () => onSelect!(day) : null,
                    child: Container(
                      width: 15,
                      height: 15,
                      decoration: BoxDecoration(
                        color: cellColor(day.level),
                        borderRadius: BorderRadius.circular(4),
                        border: day.frozen
                            ? Border.all(color: p.freeze, width: 1.2)
                            : null,
                      ),
                    ),
                  ),
                );
              }),
            ),
          );
        }),
      ),
    );
  }
}

class WeeklyBarChart extends StatelessWidget {
  final List<WeeklyBar> bars;
  final int dailyGoal;

  const WeeklyBarChart({
    super.key,
    required this.bars,
    required this.dailyGoal,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final maxCount = max(
      dailyGoal,
      bars.fold<int>(0, (prev, b) => max(prev, b.count)),
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: bars.map((b) {
        final ratio = maxCount == 0 ? 0.0 : (b.count / maxCount).clamp(0.08, 1.0);
        final barColor = b.frozen
            ? p.freeze
            : b.goalMet
                ? p.low
                : b.count > 0
                    ? p.accent
                    : p.heat0;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  b.frozen ? '❄' : '${b.count}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: p.inkSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 68,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: FractionallySizedBox(
                      heightFactor: b.count == 0 && !b.frozen ? 0.12 : ratio,
                      child: Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: barColor,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  b.day,
                  style: TextStyle(
                    fontSize: 11,
                    color: p.inkTertiary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: p.inkPrimary,
                  letterSpacing: -0.2,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: TextStyle(fontSize: 12.5, color: p.inkSecondary),
                ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}
