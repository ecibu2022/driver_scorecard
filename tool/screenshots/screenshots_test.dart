// Renders the README screenshots from sample data, with real fonts: every
// screen in light and dark, at a phone's size (393 x 851 dp at 2.75x, so
// 1080 x 2340 pixels, like the emulator), into build/screenshots/ (not
// committed: the README uses real screenshots from the emulator).
//
//   flutter test --update-goldens tool/screenshots
//
// Kept out of test/ so CI does not compare pixels across machines.
import 'dart:io';

import 'package:bloc_test/bloc_test.dart';
import 'package:driver_scorecard/core/network/api_failure.dart';
import 'package:driver_scorecard/core/settings/theme_cubit.dart';
import 'package:driver_scorecard/core/theme/app_theme.dart';
import 'package:driver_scorecard/core/widgets/connection_alert.dart';
import 'package:driver_scorecard/features/auth/presentation/auth_cubit.dart';
import 'package:driver_scorecard/features/auth/presentation/login_page.dart';
import 'package:driver_scorecard/features/dashboard/data/models.dart';
import 'package:driver_scorecard/features/dashboard/presentation/dashboard_cubit.dart';
import 'package:driver_scorecard/features/home/profile_view.dart';
import 'package:driver_scorecard/features/home/settings_view.dart';
import 'package:driver_scorecard/features/home/home_shell.dart';
import 'package:driver_scorecard/features/records/data/records_repository.dart';
import 'package:driver_scorecard/features/records/presentation/records_cubit.dart';
import 'package:driver_scorecard/features/records/presentation/records_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../test/support/fixtures.dart';

class _Auth extends MockCubit<AuthState> implements AuthCubit {}

class _Dashboard extends MockCubit<DashboardState> implements DashboardCubit {}

class _Records extends MockCubit<RecordsState> implements RecordsCubit {}

Future<void> _loadFonts() async {
  final sdk = File(Platform.resolvedExecutable).parent.parent.parent.parent;
  final dir = '${sdk.path}/artifacts/material_fonts';
  final roboto = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
    roboto.addFont(_bytes('$dir/Roboto-$w.ttf'));
  }
  await roboto.load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(_bytes('$dir/MaterialIcons-Regular.otf'))).load();
}

Future<ByteData> _bytes(String path) async =>
    ByteData.sublistView(await File(path).readAsBytes());

/// Images decode off the test clock: wait for them before the shot.
Future<void> _loadImages(WidgetTester t) async {
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await t.pump();
}

const _phone = Size(393, 851);
const _ratio = 2.75;

Future<void> _shot(
  WidgetTester tester,
  String name,
  Widget child, {
  required List<BlocProvider> providers,
  required bool dark,
  bool offline = false,
  Future<void> Function(WidgetTester)? before,
}) async {
  tester.view.physicalSize = _phone * _ratio;
  tester.view.devicePixelRatio = _ratio;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MultiBlocProvider(
      providers: providers,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        builder: (context, child) => ConnectionAlert(
          changes: const Stream.empty(),
          current: () async => !offline,
          child: child!,
        ),
        home: child,
      ),
    ),
  );
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(seconds: 1));
  }
  await before?.call(tester);
  await _loadImages(tester);
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile(
      '../../build/screenshots/${name}_${dark ? 'dark' : 'light'}.png',
    ),
  );
}

void main() {
  late _Auth auth;
  late _Dashboard dashboard;
  late _Records records;

  setUpAll(_loadFonts);

  setUp(() {
    auth = _Auth();
    dashboard = _Dashboard();
    records = _Records();
    when(() => auth.state)
        .thenReturn(const AuthState(status: AuthStatus.signedIn));
    when(() => dashboard.state)
        .thenReturn(DashboardState(snapshot: sampleSnapshot));
    when(() => records.state).thenReturn(
      const RecordsState(
        query: RecordsQuery(area: Area.deliveries),
        items: sampleDeliveries,
        total: 64,
        nextPage: 2,
      ),
    );
    when(() => records.loadMore()).thenAnswer((_) async {});
  });

  List<BlocProvider> providers() => [
    BlocProvider<AuthCubit>.value(value: auth),
    BlocProvider<DashboardCubit>.value(value: dashboard),
    BlocProvider<RecordsCubit>.value(value: records),
    BlocProvider<ThemeCubit>(create: (_) => ThemeCubit(MemorySettingsStore())),
  ];

  Widget recordsPage() => const Scaffold(
    body: RecordsView(
      area: Area.deliveries,
      period: Period(from: '2026-01-01', to: '2026-03-31'),
    ),
  );

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';

    testWidgets('sign in, $mode', (t) async {
      when(() => auth.state)
          .thenReturn(const AuthState(status: AuthStatus.signedOut));
      await _shot(
        t,
        'sign_in',
        const LoginPage(),
        providers: providers(),
        dark: dark,
      );
    });

    testWidgets('sign-in errors, $mode', (t) async {
      when(() => auth.state)
          .thenReturn(const AuthState(status: AuthStatus.signedOut));
      await _shot(
        t,
        'sign_in_errors',
        const LoginPage(),
        providers: providers(),
        dark: dark,
        before: (t) async {
          await t.tap(find.text('Sign in'));
          await t.pumpAndSettle();
        },
      );
    });

    testWidgets('score card, $mode', (t) async {
      await _shot(
        t,
        'score_card',
        const HomeShell(),
        providers: providers(),
        dark: dark,
      );
    });

    testWidgets('score card areas, $mode', (t) async {
      await _shot(
        t,
        'score_card_areas',
        const HomeShell(),
        providers: providers(),
        dark: dark,
        before: (t) async {
          await t.drag(find.byType(ListView).first, const Offset(0, -1100));
          await t.pumpAndSettle();
        },
      );
    });

    testWidgets('score card offline, $mode', (t) async {
      when(() => dashboard.state).thenReturn(
        DashboardState(
          snapshot: sampleSnapshot,
          failure: const OfflineFailure(),
        ),
      );
      await _shot(
        t,
        'score_card_offline',
        const HomeShell(),
        providers: providers(),
        dark: dark,
        offline: true,
      );
    });

    testWidgets('sidebar, $mode', (t) async {
      await _shot(
        t,
        'sidebar',
        const HomeShell(),
        providers: providers(),
        dark: dark,
        before: (t) async {
          await t.tap(find.byTooltip('Open navigation menu'));
          await t.pumpAndSettle();
          await t.tap(find.text('Records')); // show the dropdown open
          await t.pumpAndSettle();
        },
      );
    });

    testWidgets('records, $mode', (t) async {
      await _shot(
        t,
        'records',
        recordsPage(),
        providers: providers(),
        dark: dark,
      );
    });

    testWidgets('record details, $mode', (t) async {
      await _shot(
        t,
        'record_details',
        recordsPage(),
        providers: providers(),
        dark: dark,
        before: (t) async {
          await t.tap(find.text(sampleDeliveries.first.title).first);
          await t.pumpAndSettle();
        },
      );
    });

    testWidgets('profile, $mode', (t) async {
      await _shot(
        t,
        'profile',
        Scaffold(
          appBar: AppBar(title: const Text('Profile')),
          body: const ProfileView(),
        ),
        providers: providers(),
        dark: dark,
      );
    });

    testWidgets('settings, $mode', (t) async {
      await _shot(
        t,
        'settings',
        Scaffold(
          appBar: AppBar(title: const Text('Settings')),
          body: const SettingsView(),
        ),
        providers: providers(),
        dark: dark,
      );
    });

    testWidgets('sign out sheet, $mode', (t) async {
      await _shot(
        t,
        'sign_out',
        const HomeShell(),
        providers: providers(),
        dark: dark,
        before: (t) async {
          await t.tap(find.byTooltip('Open navigation menu'));
          await t.pumpAndSettle();
          await t.ensureVisible(find.text('Sign Out', skipOffstage: false));
          await t.pumpAndSettle();
          await t.tap(find.text('Sign Out'));
          await t.pumpAndSettle();
        },
      );
    });
  }
}
