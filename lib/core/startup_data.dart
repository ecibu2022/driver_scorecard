import '../features/dashboard/data/dashboard_repository.dart';

/// What was read from the phone while the launch screen was still up, so
/// the first frame can show the real Score Card instead of a skeleton.
class StartupData {
  DashboardSnapshot? _dashboard;

  set dashboard(DashboardSnapshot? value) => _dashboard = value;

  /// The saved Score Card, once: a later sign-in reads fresh data instead.
  DashboardSnapshot? takeDashboard() {
    final d = _dashboard;
    _dashboard = null;
    return d;
  }
}
