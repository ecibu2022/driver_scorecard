import 'package:flutter/material.dart';

/// Fades and slides its child up the first time it scrolls into view.
///
/// Anything on screen from the start is shown at once, on the first frame,
/// with no animation: the app should feel instant. Runs once per widget;
/// skipped when the phone asks for fewer animations.
class ScrollReveal extends StatefulWidget {
  const ScrollReveal({super.key, required this.child, this.order = 0});

  final Widget child;

  /// Kept for callers; cards on screen from the start no longer stagger.
  final int order;

  @override
  State<ScrollReveal> createState() => _ScrollRevealState();
}

class _ScrollRevealState extends State<ScrollReveal>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    // Visible until proven off screen, so the first frame is complete.
    value: 1,
  );
  late final _curve = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
  ScrollPosition? _position;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _detach();
      _c.value = 1;
      _started = true;
      return;
    }
    final position = Scrollable.maybeOf(context)?.position;
    if (position != _position) {
      _detach();
      _position = position?..addListener(_onScroll);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _check(initial: true));
  }

  void _detach() {
    _position?.removeListener(_onScroll);
    _position = null;
  }

  bool _checkQueued = false;

  /// Check after the frame is laid out: during the scroll notification the
  /// card's position is still last frame's, and a card that comes into view
  /// on the final scroll tick would otherwise stay hidden.
  void _onScroll() {
    if (_checkQueued) return;
    _checkQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkQueued = false;
      _check();
    });
  }

  void _check({bool initial = false}) {
    if (_started || !mounted) return;
    final box = context.findRenderObject();
    final scrollable = Scrollable.maybeOf(context);
    final viewport = scrollable?.context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    if (viewport is! RenderBox || !viewport.attached) {
      _show();
      return;
    }
    final top = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
    final visible =
        top < viewport.size.height - 24 && top + box.size.height > 0;
    if (initial) {
      // On screen at the start: already shown. Below the fold: hide it
      // (nobody sees that) and reveal it when it scrolls in.
      if (visible) {
        _show();
      } else {
        _c.value = 0;
      }
    } else if (visible) {
      _started = true;
      _detach();
      _c.forward();
    }
  }

  void _show() {
    _started = true;
    _detach();
    _c.value = 1;
  }

  @override
  void dispose() {
    _detach();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _curve,
      child: AnimatedBuilder(
        animation: _curve,
        // Its own layer: the card is painted once and only moved while it
        // animates, and scrolling does not repaint it.
        child: RepaintBoundary(child: widget.child),
        builder: (_, child) => Transform.translate(
          offset: Offset(0, (1 - _curve.value) * 20),
          child: Transform.scale(
            scale: 0.98 + 0.02 * _curve.value,
            child: child,
          ),
        ),
      ),
    );
  }
}
