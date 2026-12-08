import 'package:app_base/core/usecase/usecase.dart';
import 'package:app_base/features/settings/domain/entities/app_theme_mode.dart';
import 'package:app_base/features/settings/domain/usecases/get_theme_mode_usecase.dart';
import 'package:app_base/features/settings/domain/usecases/set_theme_mode_usecase.dart';
import 'package:app_base/features/settings/presentation/cubit/theme_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

@lazySingleton
class ThemeCubit extends Cubit<ThemeState> {
  ThemeCubit(
    this._getThemeMode,
    this._setThemeMode,
  ) : super(const ThemeState());

  final GetThemeModeUseCase _getThemeMode;
  final SetThemeModeUseCase _setThemeMode;

  Future<void> init() async {
    final result = await _getThemeMode(const NoParams());
    result.fold(
      onSuccess: (mode) => emit(ThemeState(mode: mode)),
      onFailure: (_) {},
    );
  }

  Future<void> setTheme(AppThemeMode mode) async {
    emit(ThemeState(mode: mode));
    await _setThemeMode(SetThemeModeParams(mode: mode));
  }
}
