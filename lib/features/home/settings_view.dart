import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/layout/responsive.dart';
import '../../core/settings/theme_cubit.dart';
import '../../core/theme/brand_colors.dart';
import '../../core/widgets/info_card.dart';

class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    final size = WindowSize.of(MediaQuery.sizeOf(context).width);
    final mode = context.watch<ThemeCubit>().state;

    return ListView(
      padding: size.pagePadding,
      children: [
        MaxWidth(
          maxWidth: 640,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InfoCard(
                title: 'Appearance',
                subtitle:
                    'Dark mode is easier on the eyes at night and saves '
                    'battery on many phones.',
                leading: const InfoCardIcon(Icons.palette_outlined),
                padContent: false,
                child: Column(
                  children: [
                    for (final m in [
                      ThemeMode.system,
                      ThemeMode.light,
                      ThemeMode.dark,
                    ]) ...[
                      const Divider(),
                      _ThemeOption(
                        mode: m,
                        selected: mode == m,
                        onTap: () => context.read<ThemeCubit>().set(m),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One row of the theme list: a small preview, the name, what it does, and
/// a check on the chosen one.
class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.mode,
    required this.selected,
    required this.onTap,
  });

  final ThemeMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (label, hint) = switch (mode) {
      ThemeMode.system => ('Default', 'Follows your phone'),
      ThemeMode.light => ('Light', 'Always light'),
      ThemeMode.dark => ('Dark', 'Always dark'),
    };
    return Semantics(
      selected: selected,
      button: true,
      label: '$label theme. $hint',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              _Preview(mode: mode),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: selected
                            ? FontWeight.w800
                            : FontWeight.w600,
                      ),
                    ),
                    Text(
                      hint,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: Icon(
                  selected ? Icons.check_circle : Icons.circle_outlined,
                  key: ValueKey(selected),
                  color: selected ? scheme.primary : scheme.outline,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A thumbnail of the app in that theme (split for Default).
class _Preview extends StatelessWidget {
  const _Preview({required this.mode});

  final ThemeMode mode;

  @override
  Widget build(BuildContext context) {
    Widget half(bool dark) {
      final bg = dark ? const Color(0xFF0F0C11) : const Color(0xFFF4F2EE);
      final card = dark ? const Color(0xFF2A2430) : Colors.white;
      return ColoredBox(
        color: bg,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 10,
              color: dark ? const Color(0xFF3A1B50) : BrandColors.purple,
            ),
            Padding(
              padding: const EdgeInsets.all(4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < 2; i++)
                    Container(
                      height: 9,
                      margin: const EdgeInsets.only(bottom: 3),
                      decoration: BoxDecoration(
                        color: card,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final outline = Theme.of(context).colorScheme.outlineVariant;
    return ExcludeSemantics(
      child: Container(
        width: 64,
        height: 46,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: outline),
        ),
        clipBehavior: Clip.antiAlias,
        child: switch (mode) {
          ThemeMode.light => half(false),
          ThemeMode.dark => half(true),
          ThemeMode.system => Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: half(false)),
              Expanded(child: half(true)),
            ],
          ),
        },
      ),
    );
  }
}
