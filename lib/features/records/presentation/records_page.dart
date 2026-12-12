import '../../../core/widgets/appear.dart';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../core/format/kampala_time.dart';
import '../../../core/layout/responsive.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/theme/status_colors.dart';
import '../../../core/widgets/info_banner.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_pill.dart';
import '../../auth/presentation/auth_cubit.dart';
import '../../auth/presentation/login_page.dart';
import '../../dashboard/data/models.dart';
import '../../dashboard/presentation/measure_widgets.dart';
import '../data/record_item.dart';
import 'records_cubit.dart';

/// One area's records: a section body (the home shell owns the Scaffold).
class RecordsView extends StatelessWidget {
  const RecordsView({super.key, required this.area, required this.period});

  final Area area;

  /// The driver's period: the only dates a filter can pick from. Dates are
  /// shifted per driver, so "today" means nothing here.
  final Period period;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<RecordsCubit, RecordsState>(
      builder: (context, state) =>
          _Body(state: state, area: area, period: period),
    );
  }
}

Future<void> _pickRange(BuildContext context, Period period) async {
  final cubit = context.read<RecordsCubit>();
  final first = _parse(period.from) ?? DateTime(2000);
  final last = _parse(period.to) ?? DateTime(2100);
  if (last.isBefore(first)) return;
  final q = cubit.state.query;
  final from = _parse(q.from), to = _parse(q.to);
  final picked = await showDateRangePicker(
    context: context,
    firstDate: first,
    lastDate: last,
    // Not the real today: the driver's dates are shifted.
    currentDate: last,
    initialDateRange: from != null && to != null
        ? DateTimeRange(start: from, end: to)
        : null,
    helpText: 'Show records between',
    saveText: 'Apply',
  );
  if (picked == null) return;
  await cubit.setRange(_iso(picked.start), _iso(picked.end));
}

DateTime? _parse(String? iso) => iso == null ? null : DateTime.tryParse(iso);

String _iso(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

class _Body extends StatefulWidget {
  const _Body({required this.state, required this.area, required this.period});

  final RecordsState state;
  final Area area;
  final Period period;

  @override
  State<_Body> createState() => _BodyState();
}

class _BodyState extends State<_Body> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_maybeLoadMore);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _maybeLoadMore() {
    if (!_scroll.hasClients) return;
    // Start fetching about a screen before the end, so scrolling rarely waits.
    if (_scroll.position.extentAfter < 800) {
      final s = context.read<RecordsCubit>().state;
      if (s.moreFailure == null) context.read<RecordsCubit>().loadMore();
    }
  }

  @override
  void didUpdateWidget(covariant _Body old) {
    super.didUpdateWidget(old);
    // A short first page may not fill the screen, so no scroll ever happens.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _maybeLoadMore();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final cubit = context.read<RecordsCubit>();
    final sessionEnded = context.select((AuthCubit c) => c.state.sessionEnded);
    final size = WindowSize.of(MediaQuery.sizeOf(context).width);
    final pad = size.pagePadding;

    final banner = InfoBanner.forFailure(
      failure: state.failure,
      sessionEnded: sessionEnded,
      onRetry: cubit.refresh,
      onSignIn: () => Navigator.of(context).push(LoginPage.reauthRoute()),
      savedNote: state.savedAt == null
          ? null
          : 'Showing records saved ${KampalaTime.dateTime(state.savedAt!)}.',
    );

    final header = <Widget>[
      if (state.loading && state.items.isNotEmpty)
        const LinearProgressIndicator(minHeight: 3),
      if (banner != null && !state.isEmpty)
        Padding(padding: const EdgeInsets.only(bottom: 12), child: banner),
      _FilterSummary(state: state, period: widget.period),
    ];

    Widget content;
    if (state.isEmpty && state.loading) {
      content = ListView(
        padding: pad,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          ...header,
          for (var i = 0; i < 6; i++) ...[
            const _RecordSkeleton(),
            const SizedBox(height: 10),
          ],
        ],
      );
    } else if (state.isEmpty) {
      content = ListView(
        padding: pad,
        children: [
          ...header,
          _EmptyRecords(state: state, banner: banner),
        ],
      );
    } else {
      content = ListView.builder(
        controller: _scroll,
        padding: pad,
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: header.length + state.items.length + 1,
        itemBuilder: (context, i) {
          if (i < header.length) return header[i];
          final index = i - header.length;
          if (index == state.items.length) return _Footer(state: state);
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ScrollReveal(
              order: index,
              child: _RecordTile(
                item: state.items[index],
                area: state.query.area,
              ),
            ),
          );
        },
      );
    }

    return RefreshIndicator(
      onRefresh: cubit.refresh,
      child: MaxWidth(maxWidth: 820, child: content),
    );
  }
}

class _FilterSummary extends StatelessWidget {
  const _FilterSummary({required this.state, required this.period});

  final RecordsState state;
  final Period period;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = state.query;
    final count = state.total;
    final countText = count == null
        ? null
        : '${NumberFormat.decimalPattern('en').format(count)} '
              '${count == 1 ? 'record' : 'records'}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (countText != null)
            Text(
              countText,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          if (q.isFiltered)
            InputChip(
              avatar: const Icon(Icons.date_range, size: 18),
              label: Text(
                '${KampalaTime.calendarDate(q.from ?? '')} – '
                '${KampalaTime.calendarDate(q.to ?? '')}',
              ),
              onPressed: () => _pickRange(context, period),
              deleteButtonTooltipMessage: 'Clear date filter',
              onDeleted: () =>
                  context.read<RecordsCubit>().setRange(null, null),
            )
          else
            ActionChip(
              avatar: const Icon(Icons.date_range_outlined, size: 18),
              label: const Text('Filter by date'),
              onPressed: () => _pickRange(context, period),
            ),
        ],
      ),
    );
  }
}

class _RecordTile extends StatefulWidget {
  const _RecordTile({required this.item, required this.area});

  final RecordItem item;
  final Area area;

  @override
  State<_RecordTile> createState() => _RecordTileState();
}

/// One record: a tinted area icon, what and when, the API's status, and the
/// value on the right. Tap to open every field the API sent.
class _RecordTileState extends State<_RecordTile> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = scheme.onSurfaceVariant;
    final item = widget.item;
    final status = item.status;
    final canOpen = item.details.isNotEmpty;
    final (fg, bg) = _tone(context, status?.tone);

    return Card(
      child: InkWell(
        onTap: canOpen ? () => setState(() => _open = !_open) : null,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: LayoutBuilder(
            builder: (context, c) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ExcludeSemantics(
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(areaIcon(widget.area), color: fg),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (item.when != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                item.when!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: muted,
                                ),
                              ),
                            ),
                          if (status != null) ...[
                            const SizedBox(height: 8),
                            _RecordStatusPill(status: status),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: c.maxWidth * 0.4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (item.value != null)
                            Text(
                              item.value!,
                              textAlign: TextAlign.end,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          if (canOpen)
                            AnimatedRotation(
                              turns: _open ? 0.5 : 0,
                              duration: const Duration(milliseconds: 200),
                              child: Icon(
                                Icons.expand_more,
                                color: muted,
                                semanticLabel: _open
                                    ? 'Hide details'
                                    : 'Show details',
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: !_open
                      ? const SizedBox(width: double.infinity)
                      : Container(
                          margin: const EdgeInsets.only(top: 12),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            children: [
                              for (var i = 0; i < item.details.length; i++) ...[
                                if (i > 0) const Divider(),
                                MergeSemantics(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            item.details[i].label,
                                            style: theme.textTheme.bodyMedium
                                                ?.copyWith(color: muted),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Flexible(
                                          child: Text(
                                            item.details[i].value,
                                            textAlign: TextAlign.end,
                                            style: theme.textTheme.bodyMedium
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The icon tile takes the status colour when the API sent a status, and
  /// the brand tint when it did not.
  static (Color, Color) _tone(BuildContext context, RecordTone? tone) {
    final c = StatusColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    return switch (tone) {
      RecordTone.good => (c.good, c.goodBg),
      RecordTone.middle => (c.middle, c.middleBg),
      RecordTone.poor => (c.poor, c.poorBg),
      RecordTone.neutral ||
      null => (scheme.onPrimaryContainer, scheme.primaryContainer),
    };
  }
}

class _RecordStatusPill extends StatelessWidget {
  const _RecordStatusPill({required this.status});

  final RecordStatus status;

  @override
  Widget build(BuildContext context) {
    final c = StatusColors.of(context);
    final (fg, bg, icon) = switch (status.tone) {
      RecordTone.good => (c.good, c.goodBg, Icons.check_circle),
      RecordTone.middle => (c.middle, c.middleBg, Icons.remove_circle),
      RecordTone.poor => (c.poor, c.poorBg, Icons.error),
      RecordTone.neutral => (c.neutral, c.neutralBg, Icons.circle_outlined),
    };
    return StatusPill(
      label: status.label,
      icon: icon,
      foreground: fg,
      background: bg,
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.state});

  final RecordsState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final failure = state.moreFailure;
    Widget child;
    if (state.loadingMore) {
      child = const SizedBox.square(
        dimension: 28,
        child: CircularProgressIndicator(strokeWidth: 3),
      );
    } else if (failure != null) {
      child = Column(
        children: [
          Text(
            failure is OfflineFailure
                ? 'Offline. More records will load when you reconnect.'
                : failure.message,
            textAlign: TextAlign.center,
            style: muted,
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: context.read<RecordsCubit>().loadMore,
            icon: const Icon(Icons.refresh),
            label: const Text('Load more'),
          ),
        ],
      );
    } else if (!state.hasMore) {
      child = Text(
        state.items.length == 1
            ? 'That is the only record.'
            : 'All ${state.items.length} records shown.',
        style: muted,
      );
    } else {
      child = const SizedBox(height: 28);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Center(child: child),
    );
  }
}

class _EmptyRecords extends StatelessWidget {
  const _EmptyRecords({required this.state, required this.banner});

  final RecordsState state;
  final Widget? banner;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final failure = state.failure;
    final offline = failure is OfflineFailure || failure is TimeoutFailure;
    final (icon, title, body) = switch (failure) {
      null when state.query.isFiltered => (
        Icons.event_busy,
        'No records in these dates',
        'Try a wider date range.',
      ),
      null => (
        Icons.inbox_outlined,
        'No records yet',
        'Records will appear here once the business adds them.',
      ),
      _ when offline => (
        Icons.cloud_off,
        'Not saved on this phone yet',
        'Connect to the internet once to load these records. '
            'After that they stay available offline.',
      ),
      _ => (Icons.warning_amber, 'Could not load records', failure.message),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 8),
      child: Column(
        children: [
          Icon(icon, size: 56, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(height: 16),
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
          if (failure is SessionExpiredFailure && banner != null)
            banner!
          else if (failure != null)
            FilledButton.icon(
              onPressed: context.read<RecordsCubit>().refresh,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            )
          else if (state.query.isFiltered)
            OutlinedButton(
              onPressed: () =>
                  context.read<RecordsCubit>().setRange(null, null),
              child: const Text('Show all dates'),
            ),
        ],
      ),
    );
  }
}

class _RecordSkeleton extends StatelessWidget {
  const _RecordSkeleton();

  @override
  Widget build(BuildContext context) => const Card(
    child: Padding(
      padding: EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Skeleton(height: 18, width: 160),
                SizedBox(height: 8),
                Skeleton(height: 14, width: 110),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Skeleton(height: 18, width: 70),
              SizedBox(height: 8),
              Skeleton(height: 24, width: 90, radius: 12),
            ],
          ),
        ],
      ),
    ),
  );
}
