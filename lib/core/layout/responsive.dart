import 'package:flutter/widgets.dart';

/// Material 3 window size classes, by available width.
enum WindowSize {
  compact, // phones in portrait
  medium, // large phones in landscape, small tablets
  expanded; // tablets, desktops

  static WindowSize of(double width) {
    if (width >= 840) return expanded;
    if (width >= 600) return medium;
    return compact;
  }

  /// How many card columns fit.
  int get columns => switch (this) {
    compact => 1,
    medium => 2,
    expanded => 3,
  };

  EdgeInsets get pagePadding => switch (this) {
    compact => const EdgeInsets.fromLTRB(16, 16, 16, 24),
    medium => const EdgeInsets.fromLTRB(24, 20, 24, 32),
    expanded => const EdgeInsets.fromLTRB(32, 24, 32, 40),
  };

  double get gap => this == compact ? 12 : 16;
}

/// Centres [child] and caps its width so lines stay readable on big screens.
class MaxWidth extends StatelessWidget {
  const MaxWidth({super.key, required this.child, this.maxWidth = 1200});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}

/// Lays children out in [columns] columns, filling each column top to bottom
/// in turn, so cards of different heights pack without gaps.
class ColumnMasonry extends StatelessWidget {
  const ColumnMasonry({
    super.key,
    required this.columns,
    required this.children,
    this.gap = 12,
  });

  final int columns;
  final double gap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (columns <= 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) SizedBox(height: gap),
            children[i],
          ],
        ],
      );
    }
    final lanes = List.generate(columns, (_) => <Widget>[]);
    for (var i = 0; i < children.length; i++) {
      lanes[i % columns].add(children[i]);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var c = 0; c < columns; c++) ...[
          if (c > 0) SizedBox(width: gap),
          Expanded(
            child: ColumnMasonry(columns: 1, gap: gap, children: lanes[c]),
          ),
        ],
      ],
    );
  }
}
