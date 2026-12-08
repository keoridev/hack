import 'package:app_base/core/usecase/result.dart';
import 'package:app_base/features/settings/domain/entities/app_theme_mode.dart';

abstract interface class SettingsRepository {
  Future<Result<AppThemeMode>> getThemeMode();
  Future<Result<void>> setThemeMode(AppThemeMode mode);
}
