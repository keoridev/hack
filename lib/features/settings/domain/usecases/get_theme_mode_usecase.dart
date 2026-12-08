import 'package:app_base/core/usecase/result.dart';
import 'package:app_base/core/usecase/usecase.dart';
import 'package:app_base/features/settings/domain/entities/app_theme_mode.dart';
import 'package:app_base/features/settings/domain/repositories/settings_repository.dart';
import 'package:injectable/injectable.dart';

@lazySingleton
class GetThemeModeUseCase implements UseCase<AppThemeMode, NoParams> {
  const GetThemeModeUseCase(this._repository);

  final SettingsRepository _repository;

  @override
  Future<Result<AppThemeMode>> call(NoParams params) {
    return _repository.getThemeMode();
  }
}
