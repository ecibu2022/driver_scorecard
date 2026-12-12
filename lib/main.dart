import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import 'app.dart';
import 'core/background/background_refresh.dart';
import 'core/auth/secure_vault.dart';
import 'core/auth/session_manager.dart';
import 'core/db/app_database.dart';
import 'core/network/api_client.dart';
import 'core/network/connection_monitor.dart';
import 'core/settings/theme_cubit.dart';
import 'core/startup_data.dart';
import 'features/auth/presentation/auth_cubit.dart';
import 'features/dashboard/data/dashboard_repository.dart';
import 'features/records/data/records_repository.dart';

/// Crash reporting is on only when a Sentry DSN is given at build time
/// (`--dart-define=SENTRY_DSN=...`, set by the release workflow). CI uploads
/// the obfuscation symbols, so reports show readable stack traces.
const _sentryDsn = String.fromEnvironment('SENTRY_DSN');

Future<void> main() async {
  if (_sentryDsn.isEmpty) return _start();
  await SentryFlutter.init((o) {
    o.dsn = _sentryDsn;
    o.environment = kReleaseMode ? 'production' : 'debug';
    // Crashes only: no performance tracing, and nothing that could carry the
    // driver's data (screenshots, the widget tree, IP address, user details).
    o.tracesSampleRate = 0;
    o.sendDefaultPii = false;
    o.attachScreenshot = false;
    o.attachViewHierarchy = false;
  }, appRunner: _start);
}

Future<void> _start() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();

  // The system launch screen (the Klan logo) is the only splash: the app
  // draws nothing until it knows whether to open sign-in or the Score Card.
  // AuthCubit.start always settles (it falls back to sign-in on any error),
  // so the launch screen is never held for good.
  binding.deferFirstFrame();
  var shown = false;
  void showFirstFrame() {
    if (shown) return;
    shown = true;
    binding.allowFirstFrame();
  }

  // Read before the first frame, so the app never flashes the wrong theme.
  final theme = ThemeCubit(FileSettingsStore());
  await theme.load();

  final vault = KeystoreVault();
  final cache = DriftResponseCache(AppDatabase.open(vault));
  final session = SessionManager(authDio: ApiClient.auth(), vault: vault);
  final dio = ApiClient.data(session: session, cache: cache);

  // Background refresh (Android WorkManager) runs only while signed in.
  final background = BackgroundRefresh.initialize().catchError((_) {});
  void backgroundOn(bool on) => unawaited(
    background
        .then(
          (_) => on ? BackgroundRefresh.schedule() : BackgroundRefresh.cancel(),
        )
        .catchError((_) {}),
  );
  session.events.listen((e) => backgroundOn(e == SessionEvent.signedIn));

  final dashboard = DashboardRepository(dio: dio, cache: cache);
  final startup = StartupData();

  final auth = AuthCubit(session: session, cache: cache);
  auth.stream.firstWhere((s) => s.status != AuthStatus.unknown).then((s) async {
    if (s.status == AuthStatus.signedIn) {
      // Read the saved Score Card while the launch screen is still up, so
      // the first frame shows it (no skeleton). Never wait long for it.
      try {
        startup.dashboard = await dashboard.cached().timeout(
          const Duration(milliseconds: 800),
        );
      } catch (_) {}
    }
    showFirstFrame();
    backgroundOn(s.status == AuthStatus.signedIn && !s.sessionEnded);
  }, onError: (_) => showFirstFrame());
  auth.start();

  runApp(
    MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: ConnectionMonitor()),
        RepositoryProvider.value(value: startup),
        RepositoryProvider.value(value: dashboard),
        RepositoryProvider.value(
          value: RecordsRepository(dio: dio, cache: cache),
        ),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: theme),
          BlocProvider.value(value: auth),
        ],
        child: const DriverScorecardApp(),
      ),
    ),
  );
}
