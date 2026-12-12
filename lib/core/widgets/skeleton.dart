import 'package:flutter/material.dart';

/// A grey placeholder block that gently pulses while content loads. Shows
/// the shape of what is coming, which feels faster than a lone spinner.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.height = 16, this.width, this.radius = 8});

  final double height;
  final double? width;
  final double radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).colorScheme.surfaceContainerHighest;
    // Respect "remove animations" in the phone's accessibility settings.
    final still = MediaQuery.of(context).disableAnimations;
    return ExcludeSemantics(
      child: FadeTransition(
        opacity: still
            ? const AlwaysStoppedAnimation(1)
            : Tween(begin: 0.45, end: 1.0).animate(_controller),
        child: Container(
          height: widget.height,
          width: widget.width,
          decoration: BoxDecoration(
            color: base,
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        ),
      ),
    );
  }
}
