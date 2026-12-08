import 'package:app_base/core/error/error_mapper.dart';
import 'package:app_base/core/usecase/result.dart';
import 'package:app_base/features/settings/data/datasources/settings_local_datasource.dart';
import 'package:app_base/features/settings/domain/entities/app_theme_mode.dart';
import 'package:app_base/features/settings/domain/repositories/settings_repository.dart';
import 'package:injectable/injectable.dart';

@LazySingleton(as: SettingsRepository)
class SettingsRepositoryImpl implements SettingsRepository {
  const SettingsRepositoryImpl(this._localDataSource);

  final SettingsLocalDataSource _localDataSource;

  @override
  Future<Result<AppThemeMode>> getThemeMode() async {
    try {
      return Success(_localDataSource.getThemeMode());
    } catch (error) {
      return ResultFailure(ErrorMapper.mapException(error));
    }
  }

  @override
  Future<Result<void>> setThemeMode(AppThemeMode mode) async {
    try {
      await _localDataSource.setThemeMode(mode);
      return const Success(null);
    } catch (error) {
      return ResultFailure(ErrorMapper.mapException(error));
    }
  }
}
