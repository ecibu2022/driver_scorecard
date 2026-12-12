import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_failure.dart';
import '../../records/data/records_repository.dart';
import '../data/dashboard_repository.dart';

class DashboardState extends Equatable {
  const DashboardState({this.snapshot, this.loading = false, this.failure});

  final DashboardSnapshot? snapshot;

  /// A refresh is running (the snapshot, if any, is still shown).
  final bool loading;

  /// Why the last refresh failed, if it did.
  final ApiFailure? failure;

  bool get isEmpty => snapshot == null;

  @override
  List<Object?> get props => [snapshot, loading, failure];
}

class DashboardCubit extends Cubit<DashboardState> {
  DashboardCubit(
    this._repository, {
    this._records,
    Stream<bool>? online,
    DashboardSnapshot? initial,
  }) : _initial = initial,
       // Starts as loading: the first frame shows the saved Score Card when
       // [initial] was read before start-up, else the skeleton (never an
       // empty or offline screen) while saved data is read.
       super(DashboardState(snapshot: initial, loading: true)) {
    // Back online after being offline: fetch fresh numbers without a tap.
    _online = online?.listen((up) {
      if (up && _wasOffline) refresh();
      _wasOffline = !up;
    });
  }

  final DashboardSnapshot? _initial;
  StreamSubscription<bool>? _online;
  var _wasOffline = false;

  @override
  Future<void> close() async {
    await _online?.cancel();
    return super.close();
  }

  final DashboardRepository _repository;

  /// When given, each area's first records page is warmed in the
  /// background after a successful refresh.
  final RecordsRepository? _records;

  /// Show what is on the phone straight away, then ask the server.
  Future<void> load() async {
    if (_initial == null) {
      final cached = await _repository.cached();
      emit(DashboardState(snapshot: cached, loading: true));
    }
    await refresh();
  }

  Future<void> refresh() async {
    emit(DashboardState(snapshot: state.snapshot, loading: true));
    try {
      final fresh = await _repository.refresh();
      emit(DashboardState(snapshot: fresh));
      unawaited(_records?.prefetchFirstPages(fresh.recordAreas));
    } on ApiFailure catch (f) {
      emit(DashboardState(snapshot: state.snapshot, failure: f));
    }
  }
}
