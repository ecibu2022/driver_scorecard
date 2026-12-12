import 'package:bloc_test/bloc_test.dart';
import 'package:driver_scorecard/core/network/api_failure.dart';
import 'package:driver_scorecard/core/settings/theme_cubit.dart';
import 'package:driver_scorecard/core/theme/app_theme.dart';
import 'package:driver_scorecard/features/auth/presentation/auth_cubit.dart';
import 'package:driver_scorecard/features/auth/presentation/login_page.dart';
import 'package:driver_scorecard/features/dashboard/data/models.dart';
import 'package:driver_scorecard/features/dashboard/presentation/dashboard_cubit.dart';
import 'package:driver_scorecard/features/dashboard/presentation/dashboard_page.dart';
import 'package:driver_scorecard/features/home/home_shell.dart';
import 'package:driver_scorecard/features/records/data/record_item.dart';
import 'package:driver_scorecard/features/records/data/records_repository.dart';
import 'package:driver_scorecard/features/records/presentation/records_cubit.dart';
import 'package:driver_scorecard/features/records/presentation/records_hub.dart';
import 'package:driver_scorecard/features/records/presentation/records_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../support/fixtures.dart';

class MockAuthCubit extends MockCubit<AuthState> implements AuthCubit {}

class MockDashboardCubit extends MockCubit<DashboardState>
    implements DashboardCubit {}

class MockRecordsCubit extends MockCubit<RecordsState>
    implements RecordsCubit {}

class MockRecordsRepository extends Mock implements RecordsRepository {}

// Logical sizes of real device classes, smallest to largest.
const _sizes = {
  'tiny phone (320×568)': Size(320, 568),
  'small phone': Size(320, 640),
  'common Android (360×640)': Size(360, 640),
  'phone': Size(390, 844),
  'large phone (412×915)': Size(412, 915),
  'foldable open (673×841)': Size(673, 841),
  'small phone landscape (640×360)': Size(640, 360),
  'phone landscape': Size(844, 390),
  'tablet': Size(800, 1280),
  'desktop': Size(1440, 900),
};

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  required Size size,
  double textScale = 1,
  ThemeData? theme,
  List<BlocProvider> providers = const [],
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MultiBlocProvider(
      providers: providers,
      child: MaterialApp(
        theme: theme ?? AppTheme.light(),
        home: MediaQuery(
          data: MediaQueryData(
            size: size,
            textScaler: TextScaler.linear(textScale),
          ),
          child: child,
        ),
      ),
    ),
  );
  await tester.pump(const Duration(seconds: 1)); // let bars animate in
}

void main() {
  late MockAuthCubit auth;
  late MockDashboardCubit dashboard;

  setUp(() {
    auth = MockAuthCubit();
    dashboard = MockDashboardCubit();
    when(() => auth.state)
        .thenReturn(const AuthState(status: AuthStatus.signedIn));
    when(() => dashboard.state)
        .thenReturn(DashboardState(snapshot: longNameSnapshot));
  });

  late ThemeCubit theme;
  setUp(() => theme = ThemeCubit(MemorySettingsStore()));

  List<BlocProvider> providers() => [
    BlocProvider<AuthCubit>.value(value: auth),
    BlocProvider<DashboardCubit>.value(value: dashboard),
    BlocProvider<ThemeCubit>.value(value: theme),
  ];

  group('dashboard lays out without overflow', () {
    for (final MapEntry(key: name, value: size) in _sizes.entries) {
      for (final scale in [1.0, 1.3, 2.0]) {
        testWidgets('$name, text ×$scale', (tester) async {
          await _pump(
            tester,
            const HomeShell(),
            size: size,
            textScale: scale,
            providers: providers(),
          );
          expect(tester.takeException(), isNull);
          expect(find.text('Overall score'), findsOneWidget);
          // Scroll to the end so every section below is built and checked.
          await tester.dragUntilVisible(
            find.text('Pull down to refresh'),
            find.byType(ListView),
            const Offset(0, -300),
          );
          await tester.pump(const Duration(seconds: 1));
          expect(tester.takeException(), isNull);
          expect(find.textContaining('Updated on this phone'), findsOneWidget);
        });
      }
    }

    testWidgets('dark theme', (tester) async {
      await _pump(
        tester,
        const HomeShell(),
        size: _sizes['phone']!,
        theme: AppTheme.dark(),
        providers: providers(),
      );
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('dashboard shows status in words, not colour alone', (
    tester,
  ) async {
    await _pump(
      tester,
      const HomeShell(),
      size: _sizes['tablet']!,
      providers: providers(),
    );
    // The API's band words.
    expect(find.text('Excellent'), findsWidgets);
    expect(find.text('Poor'), findsWidgets);
    // Penalty points: lower is better, so 4 against 6 meets the target.
    // Clock-in 07:45 against 07:30 (higher is better) also meets it.
    expect(find.text('Target met'), findsWidgets);
    // Fuel 3.4 against 3.8 km/L misses it, and says so in words.
    expect(find.text('Target missed'), findsOneWidget);
    expect(find.text('No target'), findsWidgets);
    expect(
      find.text('Banding not set for this vehicle class.'),
      findsOneWidget,
    );
  });

  testWidgets('dashboard: offline with saved data says so, with retry', (
    tester,
  ) async {
    when(() => dashboard.state).thenReturn(
      DashboardState(
        snapshot: longNameSnapshot,
        failure: const OfflineFailure(),
      ),
    );
    await _pump(
      tester,
      const HomeShell(),
      size: _sizes['phone']!,
      providers: providers(),
    );
    expect(find.textContaining('Offline.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('dashboard: session ended offers sign in', (tester) async {
    when(() => auth.state).thenReturn(
      const AuthState(status: AuthStatus.signedIn, sessionEnded: true),
    );
    await _pump(
      tester,
      const HomeShell(),
      size: _sizes['phone']!,
      providers: providers(),
    );
    expect(find.textContaining('session has ended'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('dashboard: offline on first launch explains what to do', (
    tester,
  ) async {
    when(() => dashboard.state)
        .thenReturn(const DashboardState(failure: OfflineFailure()));
    await _pump(
      tester,
      const HomeShell(),
      size: _sizes['small phone']!,
      textScale: 2,
      providers: providers(),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('You are offline'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  group('sidebar and navigation', () {
    late MockRecordsRepository repo;

    setUp(() {
      repo = MockRecordsRepository();
      registerFallbackValue(const RecordsQuery(area: Area.fuel));
      when(() => repo.cached(any(), any())).thenAnswer(
        (_) async => RecordsResult(
          items: sampleDeliveries,
          page: 1,
          pageSize: 20,
          total: 6,
          fetchedAt: DateTime.now(),
        ),
      );
      when(() => repo.fetch(any(), any())).thenAnswer(
        (_) async => RecordsResult(
          items: sampleDeliveries,
          page: 1,
          pageSize: 20,
          total: 6,
          fetchedAt: DateTime.now(),
        ),
      );
    });

    Widget shell() => RepositoryProvider<RecordsRepository>.value(
      value: repo,
      child: const HomeShell(),
    );

    testWidgets('drawer shows the driver, links and sign out', (tester) async {
      await _pump(
        tester,
        shell(),
        size: _sizes['phone']!,
        providers: providers(),
      );
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      expect(find.text('Driver Seven With A Rather Long Name'), findsWidgets);
      expect(find.text('Profile'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('How scoring works'), findsNothing);
      expect(find.text('Sync & offline'), findsNothing);
      expect(find.text('Sign Out'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Records is a dropdown that closes on other sections', (
      tester,
    ) async {
      await _pump(
        tester,
        shell(),
        size: _sizes['phone']!,
        providers: providers(),
      );
      Future<void> openDrawer() async {
        await tester.tap(find.byTooltip('Open navigation menu'));
        await tester.pumpAndSettle();
      }

      await openDrawer();
      final inDrawer = find.descendant(
        of: find.byType(Drawer),
        matching: find.text('Fuel'),
      );
      expect(inDrawer, findsNothing, reason: 'closed at first');
      await tester.tap(find.text('Records'));
      await tester.pumpAndSettle();
      expect(inDrawer, findsOneWidget, reason: 'open after a tap');

      // Going to another section closes it.
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      await openDrawer();
      expect(inDrawer, findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Refresh lives in the ⋮ menu', (tester) async {
      when(() => dashboard.refresh()).thenAnswer((_) async {});
      await _pump(
        tester,
        shell(),
        size: _sizes['phone']!,
        providers: providers(),
      );
      expect(find.byTooltip('Refresh'), findsNothing);
      await tester.tap(find.byTooltip('More options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Refresh'));
      await tester.pumpAndSettle();
      verify(() => dashboard.refresh()).called(1);
    });

    testWidgets('sign out asks first, in a bottom sheet', (tester) async {
      when(() => auth.signOut()).thenAnswer((_) async {});
      await _pump(
        tester,
        shell(),
        size: _sizes['phone']!,
        providers: providers(),
      );
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign Out'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('Sign Out?'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // "Cancel" closes it and keeps the session.
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      verifyNever(() => auth.signOut());

      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign Out'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Sign Out'),
        ),
      );
      await tester.pumpAndSettle();
      verify(() => auth.signOut()).called(1);
    });

    testWidgets('settings switch the theme', (tester) async {
      await _pump(
        tester,
        shell(),
        size: _sizes['phone']!,
        providers: providers(),
      );
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Appearance'), findsOneWidget);
      await tester.tap(find.text('Dark'));
      await tester.pump();
      expect(theme.state, ThemeMode.dark);
      await tester.tap(find.text('Light'));
      await tester.pump();
      expect(theme.state, ThemeMode.light);
    });

    testWidgets('an area opens its records at once, from saved data', (
      tester,
    ) async {
      await _pump(
        tester,
        shell(),
        size: _sizes['phone']!,
        providers: providers(),
      );
      // Twice: a card slides 20 px up as it is revealed.
      for (var i = 0; i < 2; i++) {
        await tester.ensureVisible(find.text('Show all Fuel records'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Show all Fuel records'));
      await tester.pump(); // one frame: no network wait
      await tester.pump();
      expect(find.byType(RecordsHub), findsOneWidget);
      expect(find.text('Records'), findsWidgets);
      expect(find.text('Client C'), findsWidgets, reason: 'saved page shown');
      // Back returns to the scorecard instead of leaving the app.
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('Score Card'), findsOneWidget);
    });

    testWidgets('back on the scorecard asks before leaving', (tester) async {
      when(() => auth.signOut()).thenAnswer((_) async {});
      await _pump(
        tester,
        shell(),
        size: _sizes['phone']!,
        providers: providers(),
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Leave Driver Score Card?'), findsOneWidget);
      expect(find.text('Close app'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Stay'));
      await tester.pumpAndSettle();
      expect(find.text('Leave Driver Score Card?'), findsNothing);
      verifyNever(() => auth.signOut());

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Sign Out'),
        ),
      );
      await tester.pumpAndSettle();
      verify(() => auth.signOut()).called(1);
    });

    for (final MapEntry(key: name, value: size) in _sizes.entries) {
      testWidgets('profile and settings lay out on $name at text ×2', (
        tester,
      ) async {
        for (final page in ['Profile', 'Settings']) {
          await tester.pumpWidget(const SizedBox()); // a fresh shell each time
          await _pump(
            tester,
            shell(),
            size: size,
            textScale: 2,
            providers: providers(),
          );
          // Narrow screens hide the sidebar behind the menu button.
          final menu = find.byTooltip('Open navigation menu');
          if (menu.evaluate().isNotEmpty) {
            await tester.tap(menu);
            await tester.pumpAndSettle();
            // With big text the drawer scrolls; every link is still reachable.
            await tester.dragUntilVisible(
              find.text(page),
              find
                  .descendant(
                    of: find.byType(Drawer),
                    matching: find.byType(Scrollable),
                  )
                  .first,
              const Offset(0, -80),
            );
          } else {
            await tester.ensureVisible(find.text(page, skipOffstage: false));
          }
          await tester.pumpAndSettle();
          await tester.tap(find.text(page));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: page);
        }
      });
    }

    testWidgets('wide screens keep the sidebar open', (tester) async {
      await _pump(
        tester,
        shell(),
        size: _sizes['desktop']!,
        providers: providers(),
      );
      expect(find.byTooltip('Open navigation menu'), findsNothing);
      expect(find.text('Sign Out'), findsOneWidget);
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(find.text('Details'), findsOneWidget);
    });

    testWidgets('the profile shows /me as sent, with dashes for gaps', (
      tester,
    ) async {
      await _pump(
        tester,
        shell(),
        size: _sizes['phone']!,
        providers: providers(),
      );
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      // Tapping the driver in the sidebar opens their profile.
      await tester.tap(find.bySemanticsLabel(RegExp('Open profile')));
      await tester.pumpAndSettle();
      expect(find.text('Details'), findsOneWidget);
      final d = longNameSnapshot.driver;
      expect(find.text(d.vehicle!), findsWidgets);
      expect(find.text(d.vehicleClass!), findsWidgets);
      expect(find.text(d.contract ?? '—'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the scorecard greets the driver by name only', (tester) async {
      await _pump(
        tester,
        shell(),
        size: _sizes['phone']!,
        providers: providers(),
      );
      expect(
        find.text(
          '${greeting(DateTime.now())}, ${longNameSnapshot.driver.displayName}',
        ),
        findsOneWidget,
      );
      // Vehicle details live on the profile, not the scorecard.
      expect(find.text(longNameSnapshot.driver.vehicle!), findsNothing);
    });
  });

  group('sign in', () {
    setUp(() {
      when(() => auth.state)
          .thenReturn(const AuthState(status: AuthStatus.signedOut));
    });

    for (final MapEntry(key: name, value: size) in _sizes.entries) {
      testWidgets('lays out on $name at text ×2', (tester) async {
        await _pump(
          tester,
          const LoginPage(),
          size: size,
          textScale: 2,
          providers: providers(),
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('the top-right toggle switches light and dark', (tester) async {
      await _pump(
        tester,
        const LoginPage(),
        size: _sizes['phone']!,
        providers: providers(),
      );
      // The test app is light, so the toggle offers dark.
      await tester.tap(find.byTooltip('Switch to dark mode'));
      await tester.pumpAndSettle();
      expect(theme.state, ThemeMode.dark);
      expect(tester.takeException(), isNull);
    });

    testWidgets('empty fields are flagged and nothing is sent', (tester) async {
      await _pump(
        tester,
        const LoginPage(),
        size: _sizes['phone']!,
        providers: providers(),
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pump();
      // Both errors show together in one box above the fields; the
      // labels stay plain.
      final box = find.text('Enter your username\nEnter your password');
      expect(box, findsOneWidget);
      expect(
        tester.getTopLeft(box).dy,
        lessThan(tester.getTopLeft(find.text('Username')).dy),
      );
      expect(find.text('Password'), findsOneWidget);
      verifyNever(() => auth.signIn(any(), any()));
    });

    testWidgets('sends what was typed', (tester) async {
      when(() => auth.signIn(any(), any())).thenAnswer((_) async {});
      await _pump(
        tester,
        const LoginPage(),
        size: _sizes['phone']!,
        providers: providers(),
      );
      await tester.enterText(find.byType(TextField).first, 'driver7');
      await tester.enterText(find.byType(TextField).last, 'secret');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      verify(() => auth.signIn('driver7', 'secret')).called(1);
    });

    testWidgets('shows the server error', (tester) async {
      when(() => auth.state).thenReturn(
        const AuthState(
          status: AuthStatus.signedOut,
          error: 'Wrong username or password.',
        ),
      );
      await _pump(
        tester,
        const LoginPage(),
        size: _sizes['phone']!,
        providers: providers(),
      );
      expect(find.text('Wrong username or password.'), findsOneWidget);
    });
  });

  group('records', () {
    late MockRecordsCubit records;
    final items = [
      for (var i = 0; i < 25; i++)
        RecordItem(
          id: '$i',
          title: 'Client $i with a long facility name',
          when: '14 Mar 2026, 09:30',
          value: 'Score 0.9',
          status: RecordStatus(
            RecordTone.values[i % RecordTone.values.length],
            'Acceptable',
          ),
          details: const [RecordDetail('Proof of delivery', 'Yes')],
        ),
    ];

    setUp(() {
      records = MockRecordsCubit();
      when(() => records.loadMore()).thenAnswer((_) async {});
      when(() => records.state).thenReturn(
        RecordsState(
          query: const RecordsQuery(area: Area.deliveries),
          items: items,
          total: 60,
          nextPage: 2,
        ),
      );
    });

    Widget page() => BlocProvider<RecordsCubit>.value(
      value: records,
      child: const Scaffold(
        body: RecordsView(
          area: Area.deliveries,
          period: Period(from: '2026-01-01', to: '2026-03-31'),
        ),
      ),
    );

    for (final MapEntry(key: name, value: size) in _sizes.entries) {
      testWidgets('lays out on $name at text ×2', (tester) async {
        await _pump(
          tester,
          page(),
          size: size,
          textScale: 2,
          providers: providers(),
        );
        expect(tester.takeException(), isNull);
        expect(find.text('60 records'), findsOneWidget);
      });
    }

    testWidgets('scrolling near the end asks for the next page', (
      tester,
    ) async {
      await _pump(
        tester,
        page(),
        size: _sizes['phone']!,
        providers: providers(),
      );
      clearInteractions(records);
      for (var i = 0; i < 3; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -3000));
        await tester.pump();
      }
      verify(() => records.loadMore()).called(greaterThan(0));
    });

    testWidgets('tapping a record shows its details', (tester) async {
      await _pump(
        tester,
        page(),
        size: _sizes['phone']!,
        providers: providers(),
      );
      expect(find.text('Proof of delivery'), findsNothing);
      await tester.tap(find.text('Client 0 with a long facility name'));
      await tester.pumpAndSettle();
      expect(find.text('Proof of delivery'), findsOneWidget);
    });

    testWidgets('a filter with no records offers to show all dates', (
      tester,
    ) async {
      when(() => records.state).thenReturn(
        const RecordsState(
          query: RecordsQuery(
            area: Area.deliveries,
            from: '2026-02-01',
            to: '2026-02-03',
          ),
          nextPage: null,
          total: 0,
        ),
      );
      await _pump(
        tester,
        page(),
        size: _sizes['phone']!,
        providers: providers(),
      );
      expect(find.text('No records in these dates'), findsOneWidget);
      expect(find.text('Show all dates'), findsOneWidget);
    });

    testWidgets('offline before any page was saved explains why', (
      tester,
    ) async {
      when(() => records.state).thenReturn(
        const RecordsState(
          query: RecordsQuery(area: Area.deliveries),
          failure: OfflineFailure(),
        ),
      );
      await _pump(
        tester,
        page(),
        size: _sizes['phone']!,
        providers: providers(),
      );
      expect(find.text('Not saved on this phone yet'), findsOneWidget);
    });
  });
}
