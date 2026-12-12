import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/models.dart';
import 'measure_widgets.dart';

/// Chart fills for each status. A fixed traffic-light set, the same in both
/// themes, and never used alone: every chart has a legend that pairs the
/// colour with the status icon, its word and the count.
Color chartColor(BuildContext context, StatusKind kind) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return switch (kind) {
    StatusKind.good => const Color(0xFF0AAC23),
    StatusKind.middle => const Color(0xFFFBB315),
    StatusKind.poor => const Color(0xFFDC3C3D),
    StatusKind.neutral =>
      dark ? const Color(0xFF5E5764) : const Color(0xFFC2C2C2),
  };
}

const statusWords = {
  StatusKind.good: 'On track',
  StatusKind.middle: 'Close',
  StatusKind.poor: 'Needs attention',
  StatusKind.neutral: 'No target',
};

const statusIcons = {
  StatusKind.good: Icons.check_circle,
  StatusKind.middle: Icons.remove_circle,
  StatusKind.poor: Icons.error,
  StatusKind.neutral: Icons.help,
};

/// Counts each measure's status, from the API's bands and targets.
Map<StatusKind, int> countStatuses(Iterable<Measure> measures) {
  final counts = {for (final k in StatusKind.values) k: 0};
  for (final m in measures) {
    final k = MeasureStatus.of(m).kind;
    counts[k] = counts[k]! + 1;
  }
  return counts;
}

/// A donut: the share of measures in each status, total in the middle.
class StatusDonut extends StatelessWidget {
  const StatusDonut({super.key, required this.counts, this.size = 132});

  final Map<StatusKind, int> counts;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = counts.values.fold(0, (a, b) => a + b);
    final segments = [
      for (final k in StatusKind.values)
        if (counts[k]! > 0) (counts[k]!, chartColor(context, k)),
    ];
    return Semantics(
      label:
          '$total measures: '
          '${[for (final k in StatusKind.values)
            if (counts[k]! > 0) '${counts[k]} ${statusWords[k]}'].join(', ')}',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
          builder: (context, t, child) => CustomPaint(
            painter: _DonutPainter(
              segments: segments,
              progress: t,
              track: theme.colorScheme.surfaceContainerHighest,
            ),
            child: child,
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$total',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    height: 1,
                  ),
                ),
                Text(
                  total == 1 ? 'measure' : 'measures',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({
    required this.segments,
    required this.progress,
    required this.track,
  });

  final List<(int, Color)> segments;
  final double progress;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 16.0;
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    final total = segments.fold(0, (a, s) => a + s.$1);
    if (total == 0) {
      canvas.drawArc(arcRect, 0, 2 * math.pi, false, paint..color = track);
      return;
    }
    // A 2px gap between segments, measured on the ring's centre line.
    final gap = segments.length > 1 ? 2 / (arcRect.width / 2) : 0.0;
    var start = -math.pi / 2;
    final sweepAll = 2 * math.pi * progress;
    for (final (count, color) in segments) {
      final sweep = sweepAll * count / total;
      final drawn = math.max(0.0, sweep - gap);
      if (drawn > 0) {
        canvas.drawArc(arcRect, start, drawn, false, paint..color = color);
      }
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.progress != progress ||
      old.segments != segments ||
      old.track != track;
}

/// One colour-and-word row per status: icon, word and count, so the
/// charts never rely on colour alone.
class StatusLegend extends StatelessWidget {
  const StatusLegend({super.key, required this.counts});

  final Map<StatusKind, int> counts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final kinds = [
      StatusKind.good,
      StatusKind.middle,
      StatusKind.poor,
      if (counts[StatusKind.neutral]! > 0) StatusKind.neutral,
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final k in kinds)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Icon(statusIcons[k], size: 18, color: chartColor(context, k)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(statusWords[k]!, style: glanceLabel(theme)),
                ),
                const SizedBox(width: 8),
                Text('${counts[k]}', style: glanceValue(theme)),
              ],
            ),
          ),
      ],
    );
  }
}

/// The one row style inside "At a glance": a semibold label on the left
/// and its value on the right, the same in every block.
TextStyle? glanceLabel(ThemeData theme) =>
    theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600);

TextStyle? glanceValue(ThemeData theme) =>
    theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700);

/// A stacked bar per area: how many of its measures are in each status.
class AreaStatusBars extends StatelessWidget {
  const AreaStatusBars({super.key, required this.areas, this.onOpenArea});

  final List<AreaPerformance> areas;
  final ValueChanged<Area>? onOpenArea;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rows = areas.where((a) => a.measures.isNotEmpty).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final a in rows)
          Builder(
            builder: (context) {
              final counts = countStatuses(a.measures);
              final good = counts[StatusKind.good]!;
              final n = a.measures.length;
              final row = Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 8,
                      children: [
                        Text(a.area.title, style: glanceLabel(theme)),
                        Text('$good of $n on track', style: glanceValue(theme)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    _StackedBar(counts: counts),
                  ],
                ),
              );
              return Semantics(
                label:
                    '${a.area.title}: '
                    '${[for (final k in StatusKind.values)
                      if (counts[k]! > 0) '${counts[k]} ${statusWords[k]}'].join(', ')}',
                button: onOpenArea != null,
                excludeSemantics: true,
                child: onOpenArea == null
                    ? row
                    : InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: () => onOpenArea!(a.area),
                        child: row,
                      ),
              );
            },
          ),
      ],
    );
  }
}

class _StackedBar extends StatelessWidget {
  const _StackedBar({required this.counts});

  final Map<StatusKind, int> counts;

  @override
  Widget build(BuildContext context) {
    final parts = [
      for (final k in StatusKind.values)
        if (counts[k]! > 0) (k, counts[k]!),
    ];
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      // Grows by scaling (paint only), not by changing its width.
      builder: (context, t, child) => Transform(
        alignment: Alignment.centerLeft,
        transform: Matrix4.diagonal3Values(t, 1, 1),
        child: child,
      ),
      child: Builder(
        builder: (context) => SizedBox(
          height: 12,
          child: Row(
            children: [
              for (var i = 0; i < parts.length; i++) ...[
                if (i > 0) const SizedBox(width: 2),
                Expanded(
                  flex: parts[i].$2,
                  child: Container(
                    decoration: BoxDecoration(
                      color: chartColor(context, parts[i].$1),
                      borderRadius: BorderRadius.horizontal(
                        left: Radius.circular(i == 0 ? 4 : 0),
                        right: Radius.circular(i == parts.length - 1 ? 4 : 0),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
