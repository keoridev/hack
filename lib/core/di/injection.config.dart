// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// **************************************************************************
// InjectableConfigGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'package:app_base/core/di/register_module.dart' as _i109;
import 'package:app_base/core/network/dio_client.dart' as _i718;
import 'package:app_base/core/storage/local_storage.dart' as _i391;
import 'package:app_base/core/storage/secure_storage.dart' as _i685;
import 'package:app_base/features/feed/data/datasources/feed_remote_datasource.dart'
    as _i948;
import 'package:app_base/features/feed/data/repositories/feed_repository_impl.dart'
    as _i1039;
import 'package:app_base/features/feed/domain/repositories/feed_repository.dart'
    as _i718;
import 'package:app_base/features/feed/domain/usecases/get_feed_item_by_id_usecase.dart'
    as _i309;
import 'package:app_base/features/feed/domain/usecases/get_feed_items_usecase.dart'
    as _i504;
import 'package:app_base/features/feed/presentation/cubit/feed_cubit.dart'
    as _i490;
import 'package:app_base/features/feed/presentation/cubit/feed_detail_cubit.dart'
    as _i129;
import 'package:app_base/features/settings/data/datasources/settings_local_datasource.dart'
    as _i318;
import 'package:app_base/features/settings/data/repositories/settings_repository_impl.dart'
    as _i983;
import 'package:app_base/features/settings/domain/repositories/settings_repository.dart'
    as _i97;
import 'package:app_base/features/settings/domain/usecases/get_theme_mode_usecase.dart'
    as _i612;
import 'package:app_base/features/settings/domain/usecases/set_theme_mode_usecase.dart'
    as _i386;
import 'package:app_base/features/settings/presentation/cubit/theme_cubit.dart'
    as _i643;
import 'package:flutter_secure_storage/flutter_secure_storage.dart' as _i558;
import 'package:get_it/get_it.dart' as _i174;
import 'package:injectable/injectable.dart' as _i526;
import 'package:shared_preferences/shared_preferences.dart' as _i460;

extension GetItInjectableX on _i174.GetIt {
  // initializes the registration of main-scope dependencies inside of GetIt
  Future<_i174.GetIt> init({
    String? environment,
    _i526.EnvironmentFilter? environmentFilter,
  }) async {
    final gh = _i526.GetItHelper(this, environment, environmentFilter);
    final registerModule = _$RegisterModule();
    await gh.lazySingletonAsync<_i460.SharedPreferences>(
      () => registerModule.sharedPreferences,
      preResolve: true,
    );
    gh.lazySingleton<_i558.FlutterSecureStorage>(
      () => registerModule.flutterSecureStorage,
    );
    gh.lazySingleton<_i685.SecureStorage>(
      () => _i685.SecureStorage(gh<_i558.FlutterSecureStorage>()),
    );
    gh.lazySingleton<_i391.LocalStorage>(
      () => _i391.LocalStorage(gh<_i460.SharedPreferences>()),
    );
    gh.lazySingleton<_i718.DioClient>(
      () => _i718.DioClient(gh<_i685.SecureStorage>()),
    );
    gh.lazySingleton<_i948.FeedRemoteDataSource>(
      () => _i948.FeedRemoteDataSourceImpl(gh<_i718.DioClient>()),
    );
    gh.lazySingleton<_i318.SettingsLocalDataSource>(
      () => _i318.SettingsLocalDataSourceImpl(gh<_i391.LocalStorage>()),
    );
    gh.lazySingleton<_i718.FeedRepository>(
      () => _i1039.FeedRepositoryImpl(gh<_i948.FeedRemoteDataSource>()),
    );
    gh.lazySingleton<_i309.GetFeedItemByIdUseCase>(
      () => _i309.GetFeedItemByIdUseCase(gh<_i718.FeedRepository>()),
    );
    gh.lazySingleton<_i504.GetFeedItemsUseCase>(
      () => _i504.GetFeedItemsUseCase(gh<_i718.FeedRepository>()),
    );
    gh.lazySingleton<_i97.SettingsRepository>(
      () => _i983.SettingsRepositoryImpl(gh<_i318.SettingsLocalDataSource>()),
    );
    gh.factory<_i490.FeedCubit>(
      () => _i490.FeedCubit(gh<_i504.GetFeedItemsUseCase>()),
    );
    gh.lazySingleton<_i612.GetThemeModeUseCase>(
      () => _i612.GetThemeModeUseCase(gh<_i97.SettingsRepository>()),
    );
    gh.lazySingleton<_i386.SetThemeModeUseCase>(
      () => _i386.SetThemeModeUseCase(gh<_i97.SettingsRepository>()),
    );
    gh.lazySingleton<_i643.ThemeCubit>(
      () => _i643.ThemeCubit(
        gh<_i612.GetThemeModeUseCase>(),
        gh<_i386.SetThemeModeUseCase>(),
      ),
    );
    gh.factory<_i129.FeedDetailCubit>(
      () => _i129.FeedDetailCubit(gh<_i309.GetFeedItemByIdUseCase>()),
    );
    return this;
  }
}

class _$RegisterModule extends _i109.RegisterModule {}
