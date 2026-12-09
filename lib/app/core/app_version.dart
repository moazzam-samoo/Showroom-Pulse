/// The installed app's version: the one source for Settings, support and the
/// updater. Must equal `version:` in pubspec.yaml and `AppVersion` in
/// installer/setup.iss (test/core/app_version_test.dart checks both; the
/// `license_admin release` command refuses a mismatch).
class AppVersionInfo {
  AppVersionInfo._();

  static const version = '1.0.7';
  static const build = 7;

  /// `1.0.7 (build 7)`
  static String get label => '$version (build $build)';
}

// Authored by: Moazzam Samoo
