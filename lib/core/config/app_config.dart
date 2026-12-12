/// Build-time configuration, set with `--dart-define`.
///
/// `--dart-define=UNSTABLE_API=true` points the dashboard at
/// `/me/performance/unstable`, which is slow and fails on purpose, to show the
/// app's timeout, retry and offline behaviour.
class AppConfig {
  const AppConfig._();

  static const baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://cms.klanlogistics.com:8443/test/v1',
  );

  static const useUnstablePerformance = bool.fromEnvironment('UNSTABLE_API');

  static String get performancePath =>
      useUnstablePerformance ? '/me/performance/unstable' : '/me/performance';

  static const connectTimeout = Duration(seconds: 10);
  static const receiveTimeout = Duration(seconds: 20);

  /// Refresh the access token this long before it expires.
  static const accessTokenLeeway = Duration(seconds: 30);
}
