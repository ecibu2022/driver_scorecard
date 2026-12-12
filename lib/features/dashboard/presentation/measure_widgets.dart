import 'package:flutter/material.dart';

import '../../../core/format/measure_format.dart';
import '../../../core/theme/brand_colors.dart';
import '../data/models.dart';

/// A status chip that never relies on colour alone: colour + icon + word.
class BandChip extends StatelessWidget {
  const BandChip({super.key, required this.measure});

  final Measure measure;

  @override
  Widget build(BuildContext context) {
    final (fg, bg, icon, text) = _style(measure);
    return Semantics(
      label: 'Status: $text',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: 4),
            Text(
              text,
              style: TextStyle(color: fg, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  static (Color, Color, IconData, String) _style(Measure m) {
    final band = m.band;
    switch (m.tone) {
      case BandTone.good:
        return (
          BrandColors.success,
          BrandColors.successBg,
          Icons.check_circle,
          band!.displayName,
        );
      case BandTone.middle:
        return (
          BrandColors.warning,
          BrandColors.warningBg,
          Icons.remove_circle,
          band!.displayName,
        );
      case BandTone.poor:
        return (
          BrandColors.danger,
          BrandColors.dangerBg,
          Icons.error,
          band!.displayName,
        );
      case BandTone.none:
        if (band != null) {
          return (
            BrandColors.neutral,
            BrandColors.neutralBg,
            Icons.circle_outlined,
            band.displayName,
          );
        }
        return switch (m.meetsTarget) {
          true => (
            BrandColors.success,
            BrandColors.successBg,
            Icons.check_circle,
            'Target met',
          ),
          false => (
            BrandColors.danger,
            BrandColors.dangerBg,
            Icons.error,
            'Target not met',
          ),
          null => (
            BrandColors.neutral,
            BrandColors.neutralBg,
            Icons.help_outline,
            'No target',
          ),
        };
    }
  }
}

class MeasureTile extends StatelessWidget {
  const MeasureTile({super.key, required this.measure});

  final Measure measure;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = measure;
    final aim = switch (m.direction) {
      Direction.higherIsBetter => 'higher is better',
      Direction.lowerIsBetter => 'lower is better',
      Direction.unknown => null,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(m.label, style: theme.textTheme.titleSmall)),
              const SizedBox(width: 8),
              BandChip(measure: m),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            MeasureFormat.value(m.value, m.unit),
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          if (m.target != null)
            Text(
              'Target ${MeasureFormat.value(m.target, m.unit)}'
              '${aim == null ? '' : ' · $aim'}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: BrandColors.inkMuted,
              ),
            ),
          if (m.notice != null && m.notice!.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 16,
                    color: BrandColors.inkMuted,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      m.notice!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: BrandColors.inkMuted,
                      ),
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
