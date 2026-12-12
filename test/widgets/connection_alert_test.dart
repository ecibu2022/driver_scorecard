import 'dart:async';

import 'package:driver_scorecard/core/widgets/connection_alert.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late StreamController<bool> changes;

  setUp(() => changes = StreamController<bool>());
  tearDown(() => changes.close());

  Future<void> pump(WidgetTester tester, {bool startOnline = true}) =>
      tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => ConnectionAlert(
            changes: changes.stream,
            current: () async => startOnline,
            child: child!,
          ),
          home: const Scaffold(body: Text('content')),
        ),
      );

  testWidgets('nothing shows while online', (tester) async {
    await pump(tester);
    await tester.pump();
    expect(find.text('You are offline'), findsNothing);
    expect(find.text('Connection restored'), findsNothing);
  });

  testWidgets('offline at launch says so', (tester) async {
    await pump(tester, startOnline: false);
    await tester.pumpAndSettle();
    expect(find.text('You are offline'), findsOneWidget);
  });

  testWidgets('offline, then restored, then gone', (tester) async {
    await pump(tester);
    changes.add(false);
    await tester.pumpAndSettle();
    expect(find.text('You are offline'), findsOneWidget);
    expect(find.text('content'), findsOneWidget, reason: 'nothing covered');

    changes.add(true);
    await tester.pumpAndSettle();
    expect(find.text('You are offline'), findsNothing);
    expect(find.text('Connection restored'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Connection restored'), findsNothing);
  });

  testWidgets('fits at text ×2 on a small phone', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 568),
          textScaler: TextScaler.linear(2),
        ),
        child: MaterialApp(
          builder: (context, child) => ConnectionAlert(
            changes: changes.stream,
            current: () async => false,
            child: child!,
          ),
          home: const Scaffold(body: Text('content')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
