import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/auth/session_manager.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/network/response_cache.dart';

enum AuthStatus { unknown, signedOut, submitting, signedIn }

class AuthState extends Equatable {
  const AuthState({
    this.status = AuthStatus.unknown,
    this.sessionEnded = false,
    this.error,
  });

  final AuthStatus status;

  /// Signed in before, but the session can no longer be refreshed. Cached
  /// data stays visible; fresh data needs a new sign-in.
  final bool sessionEnded;
  final String? error;

  AuthState copyWith({AuthStatus? status, bool? sessionEnded, String? error}) =>
      AuthState(
        status: status ?? this.status,
        sessionEnded: sessionEnded ?? this.sessionEnded,
        error: error,
      );

  @override
  List<Object?> get props => [status, sessionEnded, error];
}

class AuthCubit extends Cubit<AuthState> {
  AuthCubit({required this._session, required this._cache})
    : super(const AuthState()) {
    _sub = _session.events.listen((event) {
      if (event == SessionEvent.ended && state.status == AuthStatus.signedIn) {
        emit(state.copyWith(sessionEnded: true));
      }
    });
  }

  final SessionManager _session;
  final ResponseCache _cache;
  late final StreamSubscription<SessionEvent> _sub;

  Future<void> start() async {
    Object? cached;
    try {
      // In parallel: the Keystore and the database open at the same time.
      final restoring = _session.restore();
      cached = await _cache.read('/me');
      await restoring;
    } catch (_) {
      // A Keystore or storage error must not leave the app on its launch
      // screen: ask the driver to sign in instead.
      emit(state.copyWith(status: AuthStatus.signedOut));
      return;
    }
    if (_session.hasSession) {
      emit(state.copyWith(status: AuthStatus.signedIn));
    } else if (cached != null) {
      // Session gone but data on the phone: still show it.
      emit(state.copyWith(status: AuthStatus.signedIn, sessionEnded: true));
    } else {
      emit(state.copyWith(status: AuthStatus.signedOut));
    }
  }

  Future<void> signIn(String username, String password) async {
    if (username.trim().isEmpty || password.isEmpty) {
      emit(state.copyWith(error: 'Enter your username and password.'));
      return;
    }
    emit(state.copyWith(status: AuthStatus.submitting));
    try {
      await _session.signIn(username: username.trim(), password: password);
      // A different driver may sign in on this phone: start from a clean cache.
      await _cache.clear();
      emit(const AuthState(status: AuthStatus.signedIn));
    } on ApiFailure catch (f) {
      final message = switch (f) {
        OfflineFailure() || TimeoutFailure() => 'Cannot reach the server. Check your internet connection and try again.',
        _ => f.message,
      };
      emit(
        AuthState(
          status: state.sessionEnded
              ? AuthStatus.signedIn
              : AuthStatus.signedOut,
          sessionEnded: state.sessionEnded,
          error: message,
        ),
      );
    }
  }

  Future<void> signOut() async {
    await _session.signOut();
    await _cache.clear();
    emit(const AuthState(status: AuthStatus.signedOut));
  }

  @override
  Future<void> close() {
    _sub.cancel();
    return super.close();
  }
}
