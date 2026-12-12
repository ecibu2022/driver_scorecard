import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_failure.dart';
import '../data/record_item.dart';
import '../data/records_repository.dart';

class RecordsState extends Equatable {
  const RecordsState({
    required this.query,
    this.items = const [],
    this.total,
    this.nextPage = 1,
    this.loading = false,
    this.loadingMore = false,
    this.failure,
    this.moreFailure,
    this.savedAt,
  });

  final RecordsQuery query;
  final List<RecordItem> items;
  final int? total;

  /// The page to ask for next, or null when every page is loaded.
  final int? nextPage;

  /// The first page is being fetched (saved items, if any, are shown).
  final bool loading;
  final bool loadingMore;

  /// Why the first page could not be refreshed.
  final ApiFailure? failure;

  /// Why the next page could not be loaded.
  final ApiFailure? moreFailure;

  /// Set when what is shown came from the phone, not the server: when it was
  /// last fetched.
  final DateTime? savedAt;

  bool get hasMore => nextPage != null;
  bool get isEmpty => items.isEmpty;

  RecordsState copyWith({
    List<RecordItem>? items,
    int? Function()? total,
    int? Function()? nextPage,
    bool? loading,
    bool? loadingMore,
    ApiFailure? Function()? failure,
    ApiFailure? Function()? moreFailure,
    DateTime? Function()? savedAt,
  }) => RecordsState(
    query: query,
    items: items ?? this.items,
    total: total != null ? total() : this.total,
    nextPage: nextPage != null ? nextPage() : this.nextPage,
    loading: loading ?? this.loading,
    loadingMore: loadingMore ?? this.loadingMore,
    failure: failure != null ? failure() : this.failure,
    moreFailure: moreFailure != null ? moreFailure() : this.moreFailure,
    savedAt: savedAt != null ? savedAt() : this.savedAt,
  );

  @override
  List<Object?> get props => [
    query,
    items,
    total,
    nextPage,
    loading,
    loadingMore,
    failure,
    moreFailure,
    savedAt,
  ];
}

class RecordsCubit extends Cubit<RecordsState> {
  RecordsCubit(this._repository, RecordsQuery query)
    : super(RecordsState(query: query, loading: true));

  final RecordsRepository _repository;

  /// Bumped whenever the query changes, so a slow answer for an old query
  /// is dropped instead of mixed into the new list.
  int _generation = 0;

  /// Saved first page straight away, then the server's.
  Future<void> load() async {
    final gen = ++_generation;
    final q = state.query;
    final saved = await _repository.cached(q, 1);
    if (gen != _generation || isClosed) return;
    emit(
      RecordsState(
        query: q,
        items: saved?.items ?? const [],
        total: saved?.total,
        nextPage: saved == null ? 1 : (saved.hasMore ? 2 : null),
        loading: true,
        savedAt: saved?.fetchedAt,
      ),
    );
    await _refreshFirst(gen);
  }

  /// Pull to refresh: the list stays while page 1 is fetched again.
  Future<void> refresh() async {
    final gen = ++_generation;
    emit(state.copyWith(loading: true, failure: () => null));
    await _refreshFirst(gen);
  }

  Future<void> _refreshFirst(int gen) async {
    try {
      final page = await _repository.fetch(state.query, 1);
      if (gen != _generation || isClosed) return;
      emit(
        RecordsState(
          query: state.query,
          items: page.items,
          total: page.total,
          nextPage: page.hasMore ? 2 : null,
        ),
      );
    } on ApiFailure catch (f) {
      if (gen != _generation || isClosed) return;
      emit(state.copyWith(loading: false, failure: () => f));
    }
  }

  Future<void> loadMore() async {
    final next = state.nextPage;
    if (next == null || next == 1 || state.loadingMore || state.loading) {
      return;
    }
    final gen = _generation;
    emit(state.copyWith(loadingMore: true, moreFailure: () => null));

    RecordsResult? page;
    ApiFailure? failure;
    try {
      page = await _repository.fetch(state.query, next);
    } on ApiFailure catch (f) {
      failure = f;
      // Offline: a page seen before is still on the phone.
      page = await _repository.cached(state.query, next);
    }
    if (gen != _generation || isClosed) return;

    if (page == null) {
      emit(state.copyWith(loadingMore: false, moreFailure: () => failure));
      return;
    }
    final seen = {for (final i in state.items) i.id};
    emit(
      state.copyWith(
        items: [
          ...state.items,
          for (final i in page.items)
            if (i.id.isEmpty || seen.add(i.id)) i,
        ],
        total: () => page!.total ?? state.total,
        nextPage: () => page!.hasMore ? next + 1 : null,
        loadingMore: false,
        savedAt: failure == null ? null : () => page!.fetchedAt,
      ),
    );
  }

  /// Show only records between [from] and [to] (calendar dates), or all.
  Future<void> setRange(String? from, String? to) async {
    final q = RecordsQuery(area: state.query.area, from: from, to: to);
    if (q == state.query) return;
    emit(RecordsState(query: q, loading: true));
    await load();
  }
}
