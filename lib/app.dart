import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/network/connection_monitor.dart';
import 'core/settings/theme_cubit.dart';
import 'core/startup_data.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/connection_alert.dart';
import 'features/auth/presentation/auth_cubit.dart';
import 'features/auth/presentation/login_page.dart';
import 'features/dashboard/data/dashboard_repository.dart';
import 'features/dashboard/presentation/dashboard_cubit.dart';
import 'features/home/home_shell.dart';
import 'features/records/data/records_repository.dart';

class DriverScorecardApp extends StatelessWidget {
  const DriverScorecardApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Driver Score Card',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: context.watch<ThemeCubit>().state,
      // "You are offline" / "Connection restored", on every screen.
      builder: (context, child) {
        final monitor = context.read<ConnectionMonitor>();
        return ConnectionAlert(
          changes: monitor.changes,
          current: monitor.current,
          child: child!,
        );
      },
      home: BlocBuilder<AuthCubit, AuthState>(
        buildWhen: (a, b) => _screen(a) != _screen(b),
        builder: (context, state) => switch (_screen(state)) {
          _Screen.splash => const _Splash(),
          _Screen.login => const LoginPage(),
          _Screen.dashboard => BlocProvider(
            create: (ctx) => DashboardCubit(
              ctx.read<DashboardRepository>(),
              records: ctx.read<RecordsRepository>(),
              online: ctx.read<ConnectionMonitor>().changes,
              initial: ctx.read<StartupData>().takeDashboard(),
            )..load(),
            child: const HomeShell(),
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

/// Never drawn: the first frame waits until sign-in state is known (see
/// main.dart), so the system launch screen is the only splash.
class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) =>
      const ColoredBox(color: Color(0xFF1E1A23));
}
