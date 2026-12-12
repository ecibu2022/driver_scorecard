import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/format/kampala_time.dart';
import '../../../core/format/measure_format.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/theme/brand_colors.dart';
import '../../auth/presentation/auth_cubit.dart';
import '../../auth/presentation/login_page.dart';
import '../data/dashboard_repository.dart';
import '../data/models.dart';
import 'dashboard_cubit.dart';
import 'measure_widgets.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthCubit, AuthState>(
      // Signed in again after the session ended: fetch fresh data.
      listenWhen: (a, b) =>
          a.sessionEnded && !b.sessionEnded && b.status == AuthStatus.signedIn,
      listener: (context, _) => context.read<DashboardCubit>().load(),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My scorecard'),
          actions: [
            IconButton(
              tooltip: 'Sign out',
              icon: const Icon(Icons.logout),
              onPressed: () => _confirmSignOut(context),
            ),
          ],
        ),
        body: BlocBuilder<DashboardCubit, DashboardState>(
          builder: (context, state) {
            final snapshot = state.snapshot;
            if (snapshot == null) {
              if (state.loading) {
                return const Center(child: CircularProgressIndicator());
              }
              return _EmptyState(failure: state.failure);
            }
            return RefreshIndicator(
              onRefresh: () => context.read<DashboardCubit>().refresh(),
              child: _DashboardBody(snapshot: snapshot, state: state),
            );
          },
        ),
      ),
    );
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final auth = context.read<AuthCubit>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
          'Your saved scorecard will be removed from this phone. You will need a connection to sign in again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (ok == true) await auth.signOut();
  }
}

class _DashboardBody extends StatelessWidget {
  const _DashboardBody({required this.snapshot, required this.state});

  final DashboardSnapshot snapshot;
  final DashboardState state;

  @override
  Widget build(BuildContext context) {
    final driver = snapshot.driver;
    final perf = snapshot.performance;
    final byArea = {for (final a in perf.areas) a.area: a};
    // Order and filter by the areas /me says this driver has.
    final areas = driver.areas.isEmpty
        ? perf.areas
        : [for (final a in driver.areas) ?byArea[a]];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _StatusBanner(state: state),
        _DriverHeader(driver: driver, period: perf.period),
        const SizedBox(height: 16),
        if (perf.overall != null) _OverallCard(measure: perf.overall!),
        for (final area in areas) ...[
          const SizedBox(height: 12),
          _AreaCard(area: area),
        ],
        if (areas.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'No performance areas yet.',
              textAlign: TextAlign.center,
            ),
          ),
        const SizedBox(height: 16),
        _Freshness(snapshot: snapshot),
      ],
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.state});

  final DashboardState state;

  @override
  Widget build(BuildContext context) {
    final sessionEnded = context.select((AuthCubit c) => c.state.sessionEnded);
    final failure = state.failure;

    if (sessionEnded || failure is SessionExpiredFailure) {
      return _Banner(
        icon: Icons.lock_clock,
        color: BrandColors.warning,
        background: BrandColors.warningBg,
        text: 'Your session has ended. You are seeing saved data.',
        action: TextButton(
          onPressed: () => Navigator.of(context).push(LoginPage.reauthRoute()),
          child: const Text('Sign in'),
        ),
      );
    }
    if (state.loading) {
      return const Padding(
        padding: EdgeInsets.only(bottom: 12),
        child: LinearProgressIndicator(),
      );
    }
    if (failure != null) {
      return _Banner(
        icon: failure is OfflineFailure ? Icons.cloud_off : Icons.warning_amber,
        color: BrandColors.neutral,
        background: BrandColors.neutralBg,
        text: failure.message,
        action: failure.isTransient
            ? TextButton(
                onPressed: () => context.read<DashboardCubit>().refresh(),
                child: const Text('Retry'),
              )
            : null,
      );
    }
    return const SizedBox.shrink();
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.icon,
    required this.color,
    required this.background,
    required this.text,
    this.action,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: TextStyle(color: color)),
          ),
          ?action,
        ],
      ),
    );
  }
}

class _DriverHeader extends StatelessWidget {
  const _DriverHeader({required this.driver, required this.period});

  final Driver driver;
  final Period period;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final details = [
      driver.vehicle,
      driver.vehicleClass,
      driver.contract,
    ].whereType<String>().where((s) => s.trim().isNotEmpty).join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          driver.displayName,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        if (details.isNotEmpty)
          Text(
            details,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: BrandColors.inkMuted,
            ),
          ),
        if (period.from != null && period.to != null)
          Text(
            '${KampalaTime.calendarDate(period.from!)} – ${KampalaTime.calendarDate(period.to!)}',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: BrandColors.inkMuted,
            ),
          ),
      ],
    );
  }
}

class _OverallCard extends StatelessWidget {
  const _OverallCard({required this.measure});

  final Measure measure;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: BrandColors.purple,
        borderRadius: BorderRadius.circular(20),
        border: const Border(
          left: BorderSide(color: BrandColors.cyan, width: 6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            measure.label,
            style: theme.textTheme.titleMedium?.copyWith(color: Colors.white70),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  MeasureFormat.value(measure.value, measure.unit),
                  style: theme.textTheme.displaySmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              BandChip(measure: measure),
            ],
          ),
          if (measure.target != null)
            Text(
              'Target ${MeasureFormat.value(measure.target, measure.unit)}',
              style: theme.textTheme.bodyLarge?.copyWith(color: Colors.white),
            ),
          if (measure.notice != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                measure.notice!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.white70,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AreaCard extends StatelessWidget {
  const _AreaCard({required this.area});

  final AreaPerformance area;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              area.area.title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: BrandColors.purple,
                fontWeight: FontWeight.w700,
              ),
            ),
            for (var i = 0; i < area.measures.length; i++) ...[
              if (i > 0) const Divider(height: 1),
              MeasureTile(measure: area.measures[i]),
            ],
            if (area.measures.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('No measures for this area yet.'),
              ),
          ],
        ),
      ),
    );
  }
}

class _Freshness extends StatelessWidget {
  const _Freshness({required this.snapshot});

  final DashboardSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: BrandColors.inkMuted);
    return Column(
      children: [
        if (snapshot.dataAsOf != null)
          Text(
            'Data as of ${KampalaTime.dateTime(snapshot.dataAsOf!)}',
            style: style,
          ),
        Text(
          'Updated on this phone ${KampalaTime.dateTime(snapshot.syncedAt)}',
          style: style,
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({this.failure});

  final ApiFailure? failure;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off, size: 48, color: BrandColors.inkMuted),
            const SizedBox(height: 12),
            Text(
              failure is OfflineFailure || failure is TimeoutFailure
                  ? 'Connect to the internet once to load your scorecard. After that it works offline.'
                  : failure?.message ?? 'Nothing to show yet.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => context.read<DashboardCubit>().refresh(),
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
