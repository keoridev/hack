import 'package:app_base/core/usecase/result.dart';
import 'package:app_base/core/usecase/usecase.dart';
import 'package:app_base/features/settings/domain/entities/app_theme_mode.dart';
import 'package:app_base/features/settings/domain/repositories/settings_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:injectable/injectable.dart';

@lazySingleton
class SetThemeModeUseCase implements UseCase<void, SetThemeModeParams> {
  const SetThemeModeUseCase(this._repository);

  final SettingsRepository _repository;

  @override
  Future<Result<void>> call(SetThemeModeParams params) {
    return _repository.setThemeMode(params.mode);
  }
}

final class SetThemeModeParams extends Equatable {
  const SetThemeModeParams({required this.mode});

  final AppThemeMode mode;

  @override
  List<Object?> get props => [mode];
}
