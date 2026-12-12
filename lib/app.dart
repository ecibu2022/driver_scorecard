import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/theme/app_theme.dart';
import 'features/auth/presentation/auth_cubit.dart';
import 'features/auth/presentation/login_page.dart';
import 'features/dashboard/data/dashboard_repository.dart';
import 'features/dashboard/presentation/dashboard_cubit.dart';
import 'features/dashboard/presentation/dashboard_page.dart';

class DriverScorecardApp extends StatelessWidget {
  const DriverScorecardApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Driver Scorecard',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: BlocBuilder<AuthCubit, AuthState>(
        buildWhen: (a, b) => _screen(a) != _screen(b),
        builder: (context, state) => switch (_screen(state)) {
          _Screen.splash => const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          ),
          _Screen.login => const LoginPage(),
          _Screen.dashboard => BlocProvider(
            create: (ctx) =>
                DashboardCubit(ctx.read<DashboardRepository>())..load(),
            child: const DashboardPage(),
          ),
        },
      ),
    );
  }

  static _Screen _screen(AuthState s) => switch (s.status) {
    AuthStatus.unknown => _Screen.splash,
    AuthStatus.signedIn => _Screen.dashboard,
    // Re-signing in from the dashboard keeps the dashboard underneath.
    AuthStatus.submitting ||
    AuthStatus.signedOut => s.sessionEnded ? _Screen.dashboard : _Screen.login,
  };
}

enum _Screen { splash, login, dashboard }
