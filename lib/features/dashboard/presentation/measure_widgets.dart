import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/format/measure_format.dart';
import '../../../core/theme/status_colors.dart';
import '../../../core/widgets/status_pill.dart';
import '../data/models.dart';

enum StatusKind { good, middle, poor, neutral }

/// What a measure's status chip says, worked out from the API's own bands
/// first and the target second. The app has no thresholds of its own.
class MeasureStatus {
  const MeasureStatus(this.kind, this.icon, this.label);

  final StatusKind kind;
  final IconData icon;
  final String label;

  factory MeasureStatus.of(Measure m) {
    final band = m.band;
    switch (m.tone) {
      case BandTone.good:
        return MeasureStatus(
          StatusKind.good,
          Icons.check_circle,
          band!.displayName,
        );
      case BandTone.middle:
        return MeasureStatus(
          StatusKind.middle,
          Icons.remove_circle,
          band!.displayName,
        );
      case BandTone.poor:
        return MeasureStatus(StatusKind.poor, Icons.error, band!.displayName);
      case BandTone.none:
        if (band != null) {
          return MeasureStatus(
            StatusKind.neutral,
            Icons.circle_outlined,
            band.displayName,
          );
        }
        return switch (m.meetsTarget) {
          true => const MeasureStatus(
            StatusKind.good,
            Icons.check_circle,
            'Target met',
          ),
          false => const MeasureStatus(
            StatusKind.poor,
            Icons.error,
            'Target missed', // not "below": lower can be better
          ),
          null => const MeasureStatus(
            StatusKind.neutral,
            Icons.help_outline,
            'No target',
          ),
        };
    }
  }

  (Color fg, Color bg) colors(BuildContext context) {
    final c = StatusColors.of(context);
    return switch (kind) {
      StatusKind.good => (c.good, c.goodBg),
      StatusKind.middle => (c.middle, c.middleBg),
      StatusKind.poor => (c.poor, c.poorBg),
      StatusKind.neutral => (c.neutral, c.neutralBg),
    };
  }
}

/// A status chip that never relies on colour alone: colour + icon + word.
class BandChip extends StatelessWidget {
  const BandChip({super.key, required this.measure, this.onDark = false});

  final Measure measure;

  /// On the purple header: a white chip reads better than a tinted one.
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final status = MeasureStatus.of(measure);
    var (fg, bg) = status.colors(context);
    if (onDark) {
      fg = StatusColors.light.colorFor(status.kind);
      bg = Colors.white;
    }
    return StatusPill(
      label: status.label,
      icon: status.icon,
      foreground: fg,
      background: bg,
    );
  }
}

extension StatusKindColor on StatusColors {
  Color colorFor(StatusKind kind) => switch (kind) {
    StatusKind.good => good,
    StatusKind.middle => middle,
    StatusKind.poor => poor,
    StatusKind.neutral => neutral,
  };
}

/// The value as a filled bar, with a tick where the target sits. Works the
/// same whichever direction is better: the chip says whether it is good.
class TargetBar extends StatelessWidget {
  const TargetBar({super.key, required this.measure});

  final Measure measure;

  /// Whether a bar means anything for this measure.
  static bool applies(Measure m) {
    final v = m.value, t = m.target;
    if (v == null || t == null || v < 0 || t < 0) return false;
    if (m.unit == MeasureUnit.hourOfDay) return false; // a clock, not a scale
    return math.max(v, t) > 0;
  }

  @override
  Widget build(BuildContext context) {
    final m = measure;
    final v = m.value!.toDouble(), t = m.target!.toDouble();
    final scale = m.unit == MeasureUnit.percent
        ? math.max(1.0, math.max(v, t))
        : math.max(v, t) * 1.15;
    final (fg, _) = MeasureStatus.of(m).colors(context);
    final scheme = Theme.of(context).colorScheme;

    // Painted, not laid out: cheap to animate, and it has a fixed height,
    // so it works inside rows that size by their tallest child.
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        builder: (_, p, _) => CustomPaint(
          size: const Size(double.infinity, 14),
          painter: _TargetBarPainter(
            fill: (v / scale).clamp(0.0, 1.0) * p,
            target: (t / scale).clamp(0.0, 1.0),
            color: fg,
            track: scheme.surfaceContainerHighest,
            tick: scheme.onSurface,
          ),
        ),
      ),
    );
  }
}

class _TargetBarPainter extends CustomPainter {
  _TargetBarPainter({
    required this.fill,
    required this.target,
    required this.color,
    required this.track,
    required this.tick,
  });

  final double fill, target;
  final Color color, track, tick;

  @override
  void paint(Canvas canvas, Size size) {
    const h = 6.0;
    final y = (size.height - h) / 2;
    final r = const Radius.circular(3);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(0, y, size.width, h), r),
      Paint()..color = track,
    );
    if (fill > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(0, y, size.width * fill, h), r),
        Paint()..color = color,
      );
    }
    final x = (size.width * target - 1.5)
        .clamp(0.0, math.max(0.0, size.width - 3))
        .toDouble();
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, 0, 3, size.height),
        const Radius.circular(2),
      ),
      Paint()..color = tick,
    );
  }

  @override
  bool shouldRepaint(_TargetBarPainter old) =>
      old.fill != fill ||
      old.target != target ||
      old.color != color ||
      old.track != track ||
      old.tick != tick;
}

/// One measure, compact: name and target on the left, value and status on
/// the right, then a thin bar. Values, targets and bands as the API sends
/// them.
class MeasureTile extends StatelessWidget {
  const MeasureTile({super.key, required this.measure});

  final Measure measure;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final m = measure;
    final value = MeasureFormat.value(m.value, m.unit);
    final target = m.target == null
        ? null
        : MeasureFormat.value(m.target, m.unit);
    final aim = switch (m.direction) {
      Direction.higherIsBetter => 'higher is better',
      Direction.lowerIsBetter => 'lower is better',
      Direction.unknown => null,
    };
    final status = MeasureStatus.of(m);
    final notice = m.notice?.trim();
    final sub = [
      if (target != null) 'Target $target',
      if (target != null && aim != null) aim,
    ].join(' · ');

    return MergeSemantics(
      child: Semantics(
        label:
            '${m.label}: $value'
            '${target == null ? '' : ', target $target'}'
            ', ${status.label}',
        excludeSemantics: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: LayoutBuilder(
            builder: (context, c) {
              final half = c.maxWidth / 2;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              m.label,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (sub.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  sub,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: muted,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Flush right, and never more than half the row.
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: half),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              value,
                              textAlign: TextAlign.end,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                                height: 1.1,
                              ),
                            ),
                            const SizedBox(height: 4),
                            BandChip(measure: m),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (TargetBar.applies(m)) ...[
                    const SizedBox(height: 10),
                    TargetBar(measure: m),
                  ],
                  if (notice != null && notice.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.info_outline, size: 16, color: muted),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              notice,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: muted,
                              ),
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
      ),
    );
  }
}

/// An icon for each area, so the list can be scanned without reading.
IconData areaIcon(Area area) => switch (area) {
  Area.deliveries => Icons.inventory_2_outlined,
  Area.completion => Icons.flag_outlined,
  Area.fuel => Icons.local_gas_station_outlined,
  Area.safety => Icons.health_and_safety_outlined,
  Area.driving => Icons.route_outlined,
  Area.attendance => Icons.schedule_outlined,
  Area.allowance => Icons.payments_outlined,
  Area.unknown => Icons.category_outlined,
};
