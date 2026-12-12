import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:driver_scorecard/core/network/connection_monitor.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeConnectivity implements Connectivity {
  final events = StreamController<List<ConnectivityResult>>.broadcast();
  List<ConnectivityResult> now = [ConnectivityResult.wifi];

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged => events.stream;

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => now;
}

void main() {
  test('a stale "still connected" event is corrected by the re-check', () {
    fakeAsync((async) {
      final fake = _FakeConnectivity();
      final seen = <bool>[];
      final sub = ConnectionMonitor(fake).changes.listen(seen.add);

      // Airplane mode: the system has no network, but the event it sends
      // still names the Wi-Fi that is going away.
      fake.now = [ConnectivityResult.none];
      fake.events.add([ConnectivityResult.wifi]);
      async.flushMicrotasks();
      expect(seen, [true]);

      async.elapse(const Duration(seconds: 2));
      expect(seen, [true, false]);

      // Back online: the event is right, the re-check adds nothing new.
      fake.now = [ConnectivityResult.wifi];
      fake.events.add([ConnectivityResult.wifi]);
      async.elapse(const Duration(seconds: 2));
      expect(seen, [true, false, true]);

      sub.cancel();
    });
  });

  test('cancelling stops the pending re-check', () {
    fakeAsync((async) {
      final fake = _FakeConnectivity();
      final seen = <bool>[];
      final sub = ConnectionMonitor(fake).changes.listen(seen.add);
      fake.events.add([ConnectivityResult.wifi]);
      async.flushMicrotasks();
      sub.cancel();
      async.elapse(const Duration(seconds: 2));
      expect(seen, [true]);
      expect(async.pendingTimers, isEmpty);
    });
  });
}
