import 'package:flutter/material.dart';

import '../network/api_failure.dart';
import '../theme/status_colors.dart';

/// A one-line notice above the content, with an optional action.
class InfoBanner extends StatelessWidget {
  const InfoBanner({
    super.key,
    required this.icon,
    required this.text,
    this.warning = false,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String text;

  /// Amber instead of grey, for something the driver should act on.
  final bool warning;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// The banner for a failed refresh while saved data is on screen.
  /// Returns null when there is nothing to say.
  static InfoBanner? forFailure({
    required ApiFailure? failure,
    required bool sessionEnded,
    required VoidCallback onRetry,
    required VoidCallback onSignIn,
    String? savedNote,
  }) {
    if (sessionEnded || failure is SessionExpiredFailure) {
      return InfoBanner(
        icon: Icons.lock_clock,
        warning: true,
        text: 'Your session has ended. You are seeing saved data.',
        actionLabel: 'Sign in',
        onAction: onSignIn,
      );
    }
    if (failure == null) return null;
    final offline = failure is OfflineFailure || failure is TimeoutFailure;
    return InfoBanner(
      icon: offline ? Icons.cloud_off : Icons.warning_amber,
      text: offline && savedNote != null
          ? '${failure is OfflineFailure ? 'Offline' : 'Slow network'}. '
                '$savedNote'
          : failure.message,
      actionLabel: failure.isTransient ? 'Retry' : null,
      onAction: failure.isTransient ? onRetry : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = StatusColors.of(context);
    final fg = warning ? s.middle : s.neutral;
    final bg = warning ? s.middleBg : s.neutralBg;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
        constraints: const BoxConstraints(minHeight: 52),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, color: fg, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  text,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: fg, fontWeight: FontWeight.w600),
                ),
              ),
            ),
            if (actionLabel != null)
              TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(foregroundColor: fg),
                child: Text(
                  actionLabel!,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
