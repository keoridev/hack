/// Pure domain representation of the user's theme preference.
enum AppThemeMode {
  system,
  dark,
  light;

  String get label => switch (this) {
        AppThemeMode.system => 'System',
        AppThemeMode.dark => 'Dark',
        AppThemeMode.light => 'Light',
      };
}
