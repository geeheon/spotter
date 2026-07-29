/// App version shown in Settings. The build number is stamped by CI via
/// --dart-define=BUILD_NUMBER=[run number]; local builds show "dev".
const String appVersion = '1.1.0';
const String buildNumber =
    String.fromEnvironment('BUILD_NUMBER', defaultValue: 'dev');

String get appVersionLabel => 'v$appVersion ($buildNumber)';
