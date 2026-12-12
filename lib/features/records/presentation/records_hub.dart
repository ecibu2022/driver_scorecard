import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../dashboard/data/models.dart';
import '../../dashboard/presentation/measure_widgets.dart';
import '../data/records_repository.dart';
import 'records_cubit.dart';
import 'records_page.dart';

/// Records for every area, one tap apart. Each area keeps its list (and
/// scroll position) while the hub is open, so switching back is instant;
/// the first page of each was already warmed in the background.
class RecordsHub extends StatefulWidget {
  const RecordsHub({
    super.key,
    required this.areas,
    required this.period,
    required this.selected,
    required this.onSelect,
  });

  final List<Area> areas;
  final Period period;
  final Area selected;
  final ValueChanged<Area> onSelect;

  @override
  State<RecordsHub> createState() => _RecordsHubState();
}

class _RecordsHubState extends State<RecordsHub> {
  final _cubits = <Area, RecordsCubit>{};

  RecordsCubit _cubitFor(Area area) => _cubits.putIfAbsent(
    area,
    () => RecordsCubit(
      context.read<RecordsRepository>(),
      RecordsQuery(area: area),
    )..load(),
  );

  @override
  void dispose() {
    for (final c in _cubits.values) {
      c.close();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final areas = widget.areas.where((a) => a != Area.unknown).toList();
    if (areas.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'Your records will appear here once your scorecard has loaded.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final selected = areas.contains(widget.selected)
        ? widget.selected
        : areas.first;

    return Column(
      children: [
        _AreaSelector(
          areas: areas,
          selected: selected,
          onSelect: widget.onSelect,
        ),
        Expanded(
          child: BlocProvider.value(
            key: ValueKey(selected),
            value: _cubitFor(selected),
            child: RecordsView(area: selected, period: widget.period),
          ),
        ),
      ],
    );
  }
}

class _AreaSelector extends StatefulWidget {
  const _AreaSelector({
    required this.areas,
    required this.selected,
    required this.onSelect,
  });

  final List<Area> areas;
  final Area selected;
  final ValueChanged<Area> onSelect;

  @override
  State<_AreaSelector> createState() => _AreaSelectorState();
}

class _AreaSelectorState extends State<_AreaSelector> {
  final _keys = <Area, GlobalKey>{};

  @override
  void didUpdateWidget(covariant _AreaSelector old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) _reveal();
  }

  @override
  void initState() {
    super.initState();
    _reveal();
  }

  /// Keep the chosen chip in view, e.g. when opened from the scorecard.
  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final ctx = _keys[widget.selected]?.currentContext;
    if (ctx != null && ctx.mounted) {
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.5,
        duration: const Duration(milliseconds: 250),
      );
    }
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerLowest,
      child: SizedBox(
        height: 64,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          children: [
            for (final a in widget.areas)
              Padding(
                key: _keys.putIfAbsent(a, GlobalKey.new),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  avatar: Icon(areaIcon(a), size: 18),
                  label: Text(a.title),
                  selected: a == widget.selected,
                  showCheckmark: false,
                  onSelected: (_) => widget.onSelect(a),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
