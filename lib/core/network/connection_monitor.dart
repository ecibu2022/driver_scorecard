import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Whether the phone has a network connection (Wi-Fi, mobile data, …),
/// as the operating system reports it.
///
/// "Connected" is not proof the server can be reached; requests still handle
/// that themselves. This drives the "You are offline" / "Connection
/// restored" alert and the automatic refresh when the connection returns.
class ConnectionMonitor {
  ConnectionMonitor([
    Connectivity? connectivity,
    this.recheckAfter = const Duration(milliseconds: 1500),
  ]) : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  /// How long after each change to ask the system again.
  ///
  /// On Android the change event sent as a network drops can still describe
  /// the network that is going away (seen with airplane mode), and no
  /// further event follows. Asking again once things settle catches it.
  final Duration recheckAfter;

  /// True when online, false when offline; only changes are sent.
  Stream<bool> get changes {
    StreamSubscription<List<ConnectivityResult>>? sub;
    Timer? recheck;
    late final StreamController<bool> out;
    out = StreamController<bool>(
      onListen: () {
        sub = _connectivity.onConnectivityChanged.listen(
          (results) {
            out.add(_online(results));
            recheck?.cancel();
            recheck = Timer(recheckAfter, () async {
              final online = await current();
              if (!out.isClosed) out.add(online);
            });
          },
          onError: out.addError,
          onDone: out.close,
        );
      },
      onCancel: () {
        recheck?.cancel();
        return sub?.cancel();
      },
    );
    return out.stream.distinct();
  }

  Future<bool> current() async {
    try {
      return _online(await _connectivity.checkConnectivity());
    } catch (_) {
      return true; // unknown: don't claim to be offline
    }
  }

  static bool _online(List<ConnectivityResult> results) =>
      results.any((r) => r != ConnectivityResult.none);
}
