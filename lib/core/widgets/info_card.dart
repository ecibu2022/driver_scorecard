import 'package:flutter/material.dart';

/// The one card style used across the app, modelled on a LinkedIn
/// analytics card: a flat surface with a thin border, a header (optional
/// icon, title, muted subtitle), the content, and an optional full-width
/// "Show all …  →" footer under a divider.
class InfoCard extends StatelessWidget {
  const InfoCard({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onHeaderTap,
    required this.child,
    this.footerLabel,
    this.onFooter,
    this.padContent = true,
  });

  final String title;
  final String? subtitle;

  /// Usually an [InfoCardIcon].
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onHeaderTap;
  final Widget child;

  final String? footerLabel;
  final VoidCallback? onFooter;

  /// Off when the content draws its own edge-to-edge rows.
  final bool padContent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 12)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      subtitle!,
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                  ),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (onHeaderTap == null)
            header
          else
            InkWell(onTap: onHeaderTap, child: header),
          if (padContent)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: child,
            )
          else
            child,
          if (footerLabel != null) ...[
            const Divider(),
            InkWell(
              onTap: onFooter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          footerLabel!,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: muted,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(Icons.arrow_forward, size: 18, color: muted),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A small rounded square holding an icon, for [InfoCard.leading].
class InfoCardIcon extends StatelessWidget {
  const InfoCardIcon(this.icon, {super.key});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: scheme.primaryContainer,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 22, color: scheme.onPrimaryContainer),
      ),
    );
  }
}
