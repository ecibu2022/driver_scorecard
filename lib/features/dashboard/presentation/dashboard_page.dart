import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/format/kampala_time.dart';
import '../../../core/format/measure_format.dart';
import '../../../core/format/relative_time.dart';
import '../../../core/layout/responsive.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/theme/brand_colors.dart';
import '../../../core/widgets/info_banner.dart';
import '../../../core/widgets/info_card.dart';
import '../../../core/widgets/skeleton.dart';
import '../../auth/presentation/auth_cubit.dart';
import '../../auth/presentation/login_page.dart';
import '../../../core/widgets/appear.dart';
import '../data/dashboard_repository.dart';
import '../data/models.dart';
import 'dashboard_cubit.dart';
import 'glance_charts.dart';
import 'measure_widgets.dart';

/// The scorecard: a section of the home shell (no Scaffold of its own).
class DashboardView extends StatelessWidget {
  const DashboardView({super.key, required this.onOpenArea});

  /// Jump to an area's records.
  final ValueChanged<Area> onOpenArea;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DashboardCubit, DashboardState>(
      builder: (context, state) {
        final snapshot = state.snapshot;
        final Widget child;
        if (snapshot == null) {
          child = state.loading
              ? const _DashboardSkeleton(key: ValueKey('skeleton'))
              : _EmptyState(
                  key: const ValueKey('empty'),
                  failure: state.failure,
                );
        } else {
          child = RefreshIndicator(
            key: const ValueKey('body'),
            onRefresh: () => context.read<DashboardCubit>().refresh(),
            child: _DashboardBody(
              snapshot: snapshot,
              state: state,
              onOpenArea: onOpenArea,
            ),
          );
        }
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 150),
          child: child,
        );
      },
    );
  }
}

class _DashboardBody extends StatelessWidget {
  const _DashboardBody({
    required this.snapshot,
    required this.state,
    required this.onOpenArea,
  });

  final DashboardSnapshot snapshot;
  final DashboardState state;
  final ValueChanged<Area> onOpenArea;

  @override
  Widget build(BuildContext context) {
    final driver = snapshot.driver;
    final perf = snapshot.performance;
    final byArea = {for (final a in perf.areas) a.area: a};
    // Order and filter by the areas /me says this driver has.
    final areas = driver.areas.isEmpty
        ? perf.areas
        : [for (final a in driver.areas) ?byArea[a]];
    final measures = [for (final a in areas) ...a.measures];
    final period = driver.period.from != null ? driver.period : perf.period;

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = WindowSize.of(constraints.maxWidth);
        final pad = size.pagePadding;
        final sessionEnded = context.select(
          (AuthCubit c) => c.state.sessionEnded,
        );
        final banner = InfoBanner.forFailure(
          failure: state.failure,
          sessionEnded: sessionEnded,
          onRetry: () => context.read<DashboardCubit>().refresh(),
          onSignIn: () => Navigator.of(context).push(LoginPage.reauthRoute()),
          savedNote:
              'Showing your scorecard saved '
              '${RelativeTime.ago(snapshot.syncedAt)}.',
        );

        final glance = perf.overall != null || measures.isNotEmpty;

        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.only(bottom: pad.bottom),
          children: [
            _Greeting(
              name: driver.displayName,
              size: size,
              loading: state.loading,
            ),
            MaxWidth(
              child: Padding(
                padding: EdgeInsets.fromLTRB(pad.left, pad.top, pad.right, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (banner != null) ...[banner, SizedBox(height: size.gap)],
                    if (glance) ...[
                      ScrollReveal(
                        child: _AtAGlance(
                          overall: perf.overall,
                          areas: areas,
                          period: period,
                          onOpenArea: onOpenArea,
                        ),
                      ),
                      SizedBox(height: size.gap),
                    ],
                    if (areas.isEmpty)
                      const _NoAreas()
                    else
                      ColumnMasonry(
                        columns: size.columns,
                        gap: size.gap,
                        children: [
                          for (final (i, area) in areas.indexed)
                            ScrollReveal(
                              order: i + 1,
                              child: _AreaCard(
                                area: area,
                                onOpen: () => onOpenArea(area.area),
                              ),
                            ),
                        ],
                      ),
                    const SizedBox(height: 20),
                    _Freshness(snapshot: snapshot),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// A short purple band: "Good morning, Name". Everything else about the
/// driver lives on their profile.
class _Greeting extends StatelessWidget {
  const _Greeting({
    required this.name,
    required this.size,
    required this.loading,
  });

  final String name;
  final WindowSize size;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bar = theme.appBarTheme.backgroundColor;
    final pad = size.pagePadding;
    return Container(
      color: bar,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Thin, so a background refresh never moves the layout.
          SizedBox(
            height: 3,
            child: loading
                ? const LinearProgressIndicator(
                    backgroundColor: Colors.transparent,
                    color: BrandColors.cyan,
                  )
                : null,
          ),
          MaxWidth(
            child: Padding(
              padding: EdgeInsets.fromLTRB(pad.left, 12, pad.right, 24),
              child: SizedBox(
                width: double.infinity,
                child: Semantics(
                  header: true,
                  child: Text(
                    '${greeting(DateTime.now())}, $name',
                    // Already large: grows with the phone's text size, but
                    // not so far that a long name fills the screen.
                    textScaler: MediaQuery.textScalerOf(context)
                        .clamp(maxScaleFactor: 1.6),
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The phone's own clock, so this is the driver's real time of day.
@visibleForTesting
String greeting(DateTime now) => switch (now.hour) {
  < 12 => 'Good morning',
  < 17 => 'Good afternoon',
  _ => 'Good evening',
};

/// One card with the whole picture: the overall score, a donut of every
/// measure's status, and a stacked bar per area. All from the API's own
/// values, targets and bands.
class _AtAGlance extends StatelessWidget {
  const _AtAGlance({
    required this.overall,
    required this.areas,
    required this.period,
    required this.onOpenArea,
  });

  final Measure? overall;
  final List<AreaPerformance> areas;
  final Period period;
  final ValueChanged<Area> onOpenArea;

  @override
  Widget build(BuildContext context) {
    final measures = [for (final a in areas) ...a.measures];
    final counts = countStatuses(measures);
    final scale = MediaQuery.textScalerOf(context).scale(1);

    return InfoCard(
      title: 'At a glance',
      subtitle: period.from != null && period.to != null
          ? '${KampalaTime.calendarDate(period.from!)} – '
                '${KampalaTime.calendarDate(period.to!)}'
          : null,
      leading: const InfoCardIcon(Icons.insights),
      padContent: false,
      child: LayoutBuilder(
        builder: (context, c) {
          final hasBars = areas.any((a) => a.measures.isNotEmpty);
          final count =
              (overall == null ? 0 : 1) +
              (measures.isEmpty ? 0 : 1) +
              (hasBars ? 1 : 0);
          // Side by side when each block gets a comfortable width.
          final perRow = c.maxWidth >= count * 300 * scale
              ? count
              : (c.maxWidth >= 600 * scale ? 2 : 1);
          // Decided here, not with a LayoutBuilder: the blocks sit in an
          // IntrinsicHeight row, which cannot measure a LayoutBuilder.
          final donutSide = c.maxWidth / perRow >= 300 * scale;
          final d = StatusDonut(counts: counts);
          final legend = StatusLegend(counts: counts);
          final blocks = [
            if (overall != null)
              _Block(
                title: overall!.label,
                child: _Overall(measure: overall!),
              ),
            if (measures.isNotEmpty)
              _Block(
                title: 'Measures by status',
                child: donutSide
                    ? Row(
                        children: [
                          d,
                          const SizedBox(width: 20),
                          Expanded(child: legend),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(child: d),
                          const SizedBox(height: 12),
                          legend,
                        ],
                      ),
              ),
            if (hasBars)
              _Block(
                title: 'Areas',
                child: AreaStatusBars(areas: areas, onOpenArea: onOpenArea),
              ),
          ];
          final rows = <List<Widget>>[
            for (var i = 0; i < blocks.length; i += perRow)
              blocks.skip(i).take(perRow).toList(),
          ];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final row in rows) ...[
                const Divider(),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < perRow; i++) ...[
                        if (i > 0) const VerticalDivider(width: 1),
                        Expanded(
                          child: i < row.length ? row[i] : const SizedBox(),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

/// The overall measure: target and the API's band on the left, the score
/// large in brand purple on the right, and a bar against the target below.
class _Overall extends StatelessWidget {
  const _Overall({required this.measure});

  final Measure measure;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final dark = theme.brightness == Brightness.dark;
    final m = measure;
    final value = MeasureFormat.value(m.value, m.unit);
    final target = m.target == null
        ? null
        : MeasureFormat.value(m.target, m.unit);
    final status = MeasureStatus.of(m);
    final notice = m.notice?.trim();

    return Semantics(
      container: true,
      label:
          '${m.label}: $value'
          '${target == null ? '' : ', target $target'}'
          ', ${status.label}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (target != null) ...[
                      Text('Target $target', style: glanceLabel(theme)),
                      const SizedBox(height: 8),
                    ],
                    BandChip(measure: m),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      value,
                      maxLines: 1,
                      style: theme.textTheme.displaySmall?.copyWith(
                        // Brand purple; a lighter purple on dark so it reads.
                        color: dark
                            ? const Color(0xFFC9A0EE)
                            : BrandColors.purple,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1,
                        height: 1,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (TargetBar.applies(m)) ...[
            const SizedBox(height: 16),
            TargetBar(measure: m),
          ],
          if (notice != null && notice.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              notice,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
          ],
        ],
      ),
    );
  }
}

class _AreaCard extends StatelessWidget {
  const _AreaCard({required this.area, required this.onOpen});

  final AreaPerformance area;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onTrack = area.measures
        .where((m) => MeasureStatus.of(m).kind == StatusKind.good)
        .length;
    final canOpen = area.area != Area.unknown;

    return InfoCard(
      title: area.area.title,
      subtitle: area.measures.isEmpty
          ? null
          : '$onTrack of ${area.measures.length} on track',
      leading: InfoCardIcon(areaIcon(area.area)),
      onHeaderTap: canOpen ? onOpen : null,
      footerLabel: canOpen ? 'Show all ${area.area.title} records' : null,
      onFooter: canOpen ? onOpen : null,
      padContent: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < area.measures.length; i++) ...[
              const Divider(),
              MeasureTile(measure: area.measures[i]),
            ],
            if (area.measures.isEmpty) ...[
              const Divider(),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'No measures for this area yet.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NoAreas extends StatelessWidget {
  const _NoAreas();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(
              Icons.insights_outlined,
              size: 40,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 8),
            Text(
              'No performance areas yet',
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              'Your areas will appear here once the business sets targets.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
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
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final style = theme.textTheme.bodySmall?.copyWith(color: muted);
    Widget line(IconData icon, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 14, color: muted),
          const SizedBox(width: 6),
          Flexible(
            child: Text(text, style: style, textAlign: TextAlign.center),
          ),
        ],
      ),
    );
    return Column(
      children: [
        if (snapshot.dataAsOf != null)
          line(
            Icons.cloud_done_outlined,
            'Data as of ${KampalaTime.dateTime(snapshot.dataAsOf!)} (Kampala)',
          ),
        line(
          Icons.phone_android,
          'Updated on this phone ${RelativeTime.ago(snapshot.syncedAt)}',
        ),
        line(Icons.swipe_down_alt, 'Pull down to refresh'),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({super.key, this.failure});

  final ApiFailure? failure;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final offline = failure is OfflineFailure || failure is TimeoutFailure;
    final (icon, title, body) = offline
        ? (
            Icons.cloud_off,
            'You are offline',
            'Connect to the internet once to load your scorecard. '
                'After that it works offline.',
          )
        : (
            Icons.warning_amber_rounded,
            'Could not load your scorecard',
            failure?.message ?? 'Nothing to show yet.',
          );
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 44,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                body,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: () => context.read<DashboardCubit>().refresh(),
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardSkeleton extends StatelessWidget {
  const _DashboardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final size = WindowSize.of(MediaQuery.sizeOf(context).width);
    final pad = size.pagePadding;
    final bar = Theme.of(context).appBarTheme.backgroundColor;
    return Semantics(
      label: 'Loading your scorecard',
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        children: [
          Container(
            color: bar,
            padding: EdgeInsets.fromLTRB(pad.left, 15, pad.right, 24),
            alignment: Alignment.centerLeft,
            child: Container(
              height: 28,
              width: 240,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ),
          Padding(
            padding: pad,
            child: ColumnMasonry(
              columns: size.columns,
              gap: size.gap,
              children: [
                for (var i = 0; i < size.columns * 2; i++)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Skeleton(height: 40, width: 40),
                              SizedBox(width: 12),
                              Expanded(child: Skeleton(height: 18)),
                            ],
                          ),
                          SizedBox(height: 20),
                          Skeleton(height: 28, width: 100),
                          SizedBox(height: 10),
                          Skeleton(height: 8),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
