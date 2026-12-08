import 'package:app_base/features/settings/domain/entities/app_theme_mode.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';

class ThemeState extends Equatable {
  const ThemeState({this.mode = AppThemeMode.dark});

  final AppThemeMode mode;

  ThemeMode get materialThemeMode => switch (mode) {
        AppThemeMode.system => ThemeMode.system,
        AppThemeMode.dark => ThemeMode.dark,
        AppThemeMode.light => ThemeMode.light,
      };

  @override
  List<Object?> get props => [mode];
}
