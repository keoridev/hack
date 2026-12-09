import 'package:app_base/core/di/injection.dart';
import 'package:app_base/core/router/app_router.dart';
import 'package:app_base/core/theme/app_theme.dart';
import 'package:app_base/features/settings/presentation/cubit/theme_cubit.dart';
import 'package:app_base/features/settings/presentation/cubit/theme_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<ThemeCubit>.value(
      value: getIt<ThemeCubit>()..init(),
      child: BlocBuilder<ThemeCubit, ThemeState>(
        builder: (context, themeState) {
          return MaterialApp.router(
            title: 'Жайлоо · Альянс Алтын',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: themeState.materialThemeMode,
            routerConfig: AppRouter.router,
          );
        },
      ),
    );
  }
}
