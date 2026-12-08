import 'package:app_base/core/storage/local_storage.dart';
import 'package:app_base/features/settings/domain/entities/app_theme_mode.dart';
import 'package:injectable/injectable.dart';

abstract interface class SettingsLocalDataSource {
  AppThemeMode getThemeMode();
  Future<void> setThemeMode(AppThemeMode mode);
}

@LazySingleton(as: SettingsLocalDataSource)
class SettingsLocalDataSourceImpl implements SettingsLocalDataSource {
  const SettingsLocalDataSourceImpl(this._storage);

  final LocalStorage _storage;

  static const _themeModeKey = 'app_theme_mode';

  @override
  AppThemeMode getThemeMode() {
    final raw = _storage.getString(_themeModeKey);
    return AppThemeMode.values.firstWhere(
      (mode) => mode.name == raw,
      orElse: () => AppThemeMode.dark,
    );
  }

  @override
  Future<void> setThemeMode(AppThemeMode mode) async {
    await _storage.setString(_themeModeKey, mode.name);
  }
}
