import 'dart:io';
import 'dart:isolate';
import 'dart:ui';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../../features/dashboard/data/dashboard_repository.dart';
import '../../features/records/data/records_repository.dart';
import '../auth/secure_vault.dart';
import '../auth/session_manager.dart';
import '../db/app_database.dart';
import '../network/api_client.dart';
import '../network/api_failure.dart';
import '../network/response_cache.dart';

/// Keeps the Score Card and the records fresh while the app is closed, with
/// Android's WorkManager: every couple of hours, only when the phone has a
/// network connection and the battery is not low. Opening the app then shows
/// up-to-date numbers and records straight away, even if the phone is
/// offline by then.
///
/// Android only. On other platforms the app refreshes when it is opened.
abstract final class BackgroundRefresh {
  static const taskName = 'scorecard-refresh';
  static const frequency = Duration(hours: 2);

  /// Registered by the open app, so a background run can see it is running.
  static const uiPortName = 'driver_scorecard.ui';

  static bool get supported => !kIsWeb && Platform.isAndroid;

  static final _uiPort = ReceivePort();

  /// Call once at start-up.
  static Future<void> initialize() async {
    if (!supported) return;
    IsolateNameServer.removePortNameMapping(uiPortName);
    IsolateNameServer.registerPortWithName(_uiPort.sendPort, uiPortName);
    await Workmanager().initialize(callbackDispatcher);
  }

  /// Start (or keep) the periodic refresh. Call when the driver is signed in.
  static Future<void> schedule() async {
    if (!supported) return;
    await Workmanager().registerPeriodicTask(
      taskName,
      taskName,
      frequency: frequency,
      constraints: Constraints(
        networkType: NetworkType.connected,
        requiresBatteryNotLow: true,
      ),
      // Keep the existing timetable when the app starts again.
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      backoffPolicy: BackoffPolicy.exponential,
      backoffPolicyDelay: const Duration(minutes: 10),
    );
  }

  /// Stop refreshing. Call when the driver signs out or the session ends.
  static Future<void> cancel() async {
    if (!supported) return;
    await Workmanager().cancelByUniqueName(taskName);
  }

  /// One background run: fetch `/me` and `/me/performance` into the cache,
  /// then the first page of records for each of the driver's areas (ETags
  /// make an unchanged page cost a few hundred bytes).
  ///
  /// The Score Card comes first and decides the result: records are a
  /// bonus, and a records failure never makes WorkManager retry the run.
  ///
  /// Returns false only for a failure worth retrying (no network, timeout,
  /// server busy); WorkManager then retries with backoff.
  ///
  /// Skipped while the app is open in this process: the app owns the session
  /// then, and refresh tokens are single-use, so two refreshers would end it.
  static Future<bool> run({
    required SessionManager session,
    required ResponseCache cache,
    required Dio dio,
    bool Function() appIsOpen = _appIsOpen,
  }) async {
    if (appIsOpen()) return true;
    await session.restore();
    if (!session.hasSession || session.sessionExpired) return true;
    try {
      final fresh = await DashboardRepository(dio: dio, cache: cache).refresh();
      await RecordsRepository(
        dio: dio,
        cache: cache,
      ).prefetchFirstPages(fresh.recordAreas);
      return true;
    } on ApiFailure catch (f) {
      return switch (f) {
        OfflineFailure() ||
        ConnectionDroppedFailure() ||
        TimeoutFailure() ||
        ServerUnavailableFailure() ||
        RateLimitedFailure() => false,
        // Session over or a bad answer: retrying won't help. The app shows
        // the saved data and asks the driver to sign in when opened.
        _ => true,
      };
    }
  }

  static bool _appIsOpen() =>
      IsolateNameServer.lookupPortByName(uiPortName) != null;
}

/// WorkManager's entry point, run in a background isolate.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, _) async {
    if (task != BackgroundRefresh.taskName) return true;
    WidgetsFlutterBinding.ensureInitialized();
    final vault = KeystoreVault();
    final db = AppDatabase.open(vault);
    try {
      final cache = DriftResponseCache(db);
      final session = SessionManager(authDio: ApiClient.auth(), vault: vault);
      return await BackgroundRefresh.run(
        session: session,
        cache: cache,
        dio: ApiClient.data(session: session, cache: cache),
      );
    } catch (_) {
      return false;
    } finally {
      await db.close();
    }
  });
}
