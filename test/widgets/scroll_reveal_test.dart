import 'package:driver_scorecard/core/widgets/appear.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _opacity(WidgetTester tester, String text) {
  final fade = tester.widget<FadeTransition>(
    find
        .ancestor(of: find.text(text), matching: find.byType(FadeTransition))
        .first,
  );
  return fade.opacity.value;
}

void main() {
  Future<ScrollController> pump(WidgetTester tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            controller: controller,
            children: [
              for (var i = 0; i < 30; i++)
                ScrollReveal(
                  child: SizedBox(height: 200, child: Text('card $i')),
                ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    return controller;
  }

  testWidgets('cards on screen at the start show on the first frame', (
    tester,
  ) async {
    await pump(tester);
    expect(_opacity(tester, 'card 0'), 1);
    expect(_opacity(tester, 'card 1'), 1);
  });

  testWidgets('a card that one jump brings into view is revealed', (
    tester,
  ) async {
    final controller = await pump(tester);
    // One big jump: no in-between scroll positions.
    controller.jumpTo(2000);
    await tester.pumpAndSettle();
    expect(_opacity(tester, 'card 11'), 1);
  });

  testWidgets('a card scrolled into view by a drag is revealed', (
    tester,
  ) async {
    await pump(tester);
    await tester.drag(find.byType(ListView), const Offset(0, -1100));
    await tester.pumpAndSettle();
    expect(_opacity(tester, 'card 7'), 1);
  });
}
