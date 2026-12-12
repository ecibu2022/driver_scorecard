import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_failure.dart';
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
  DashboardCubit(this._repository) : super(const DashboardState());

  final DashboardRepository _repository;

  /// Show what is on the phone straight away, then ask the server.
  Future<void> load() async {
    final cached = await _repository.cached();
    emit(DashboardState(snapshot: cached, loading: true));
    await refresh();
  }

  Future<void> refresh() async {
    emit(DashboardState(snapshot: state.snapshot, loading: true));
    try {
      final fresh = await _repository.refresh();
      emit(DashboardState(snapshot: fresh));
    } on ApiFailure catch (f) {
      emit(DashboardState(snapshot: state.snapshot, failure: f));
    }
  }
}
