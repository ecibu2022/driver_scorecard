import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'app.dart';
import 'core/auth/secure_vault.dart';
import 'core/auth/session_manager.dart';
import 'core/db/app_database.dart';
import 'core/network/api_client.dart';
import 'features/auth/presentation/auth_cubit.dart';
import 'features/dashboard/data/dashboard_repository.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final cache = DriftResponseCache(AppDatabase.open());
  final session = SessionManager(
    authDio: ApiClient.auth(),
    vault: KeystoreVault(),
  );
  final dio = ApiClient.data(session: session, cache: cache);

  runApp(
    MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(
          value: DashboardRepository(dio: dio, cache: cache),
        ),
      ],
      child: BlocProvider(
        create: (_) => AuthCubit(session: session, cache: cache)..start(),
        child: const DriverScorecardApp(),
      ),
    ),
  );
}
