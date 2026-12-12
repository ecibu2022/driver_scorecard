import 'dart:async';

import 'package:flutter/material.dart';

enum _Shown { none, offline, restored }

/// A slim bar along the bottom of every screen: "You are offline" while the
/// phone has no connection, then "Connection restored" for a moment when it
/// comes back.
///
/// It takes its own space under the content (and the phone's navigation
/// bar inset), so it never covers anything.
class ConnectionAlert extends StatefulWidget {
  const ConnectionAlert({
    super.key,
    required this.changes,
    required this.current,
    required this.child,
    this.restoredFor = const Duration(seconds: 3),
  });

  /// True when online, false when offline.
  final Stream<bool> changes;
  final Future<bool> Function() current;
  final Widget child;
  final Duration restoredFor;

  @override
  State<ConnectionAlert> createState() => _ConnectionAlertState();
}

class _ConnectionAlertState extends State<ConnectionAlert> {
  _Shown _shown = _Shown.none;
  StreamSubscription<bool>? _sub;
  Timer? _hide;

  @override
  void initState() {
    super.initState();
    widget.current().then((online) {
      if (mounted && !online) setState(() => _shown = _Shown.offline);
    });
    _sub = widget.changes.listen(_onChange, onError: (Object _) {});
  }

  void _onChange(bool online) {
    _hide?.cancel();
    if (!online) {
      setState(() => _shown = _Shown.offline);
    } else if (_shown == _Shown.offline) {
      setState(() => _shown = _Shown.restored);
      _hide = Timer(widget.restoredFor, () {
        if (mounted) setState(() => _shown = _Shown.none);
      });
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _hide?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visible = _shown != _Shown.none;
    return Column(
      children: [
        Expanded(
          // The bar takes over the bottom inset while it shows.
          child: MediaQuery.removePadding(
            context: context,
            removeBottom: visible,
            child: widget.child,
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          child: visible
              ? _Bar(offline: _shown == _Shown.offline)
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.offline});

  final bool offline;

  @override
  Widget build(BuildContext context) {
    // Fixed colours, the same in light and dark: white text on both is
    // above 4.5:1 contrast.
    final bg = offline ? const Color(0xFF2B2630) : const Color(0xFF1B7F3B);
    final text = offline ? 'You are offline' : 'Connection restored';
    return Semantics(
      liveRegion: true,
      container: true,
      label: text,
      excludeSemantics: true,
      child: Material(
        color: bg,
        child: SafeArea(
          top: false,
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 36),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  offline ? Icons.cloud_off_rounded : Icons.cloud_done_rounded,
                  size: 18,
                  color: Colors.white,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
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
