import 'package:app_base/core/router/app_routes.dart';
import 'package:app_base/core/theme/app_colors.dart';
import 'package:app_base/features/worker/presentation/pages/bookings_page.dart';
import 'package:app_base/features/worker/presentation/pages/home_page.dart';
import 'package:app_base/features/worker/presentation/pages/login_page.dart';
import 'package:app_base/features/worker/presentation/pages/profile_page.dart';
import 'package:app_base/features/worker/presentation/pages/sport_page.dart';
import 'package:app_base/features/worker/presentation/worker_shell.dart';
import 'package:app_base/features/worker/state/worker_store.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

abstract final class AppRouter {
  static GoRouter create(WorkerStore store) => GoRouter(
        initialLocation: AppRoutes.home,
        refreshListenable: store,
        redirect: (context, state) {
          final loggedIn = store.user != null;
          final atLogin = state.matchedLocation == AppRoutes.login;
          if (!loggedIn) return atLogin ? null : AppRoutes.login;
          if (atLogin) return AppRoutes.home;
          return null;
        },
        routes: [
          GoRoute(
            path: AppRoutes.login,
            builder: (context, state) => ColoredBox(
              color: context.colors.background,
              child: const LoginPage(),
            ),
          ),
          StatefulShellRoute.indexedStack(
            builder: (context, state, shell) => WorkerShell(navigationShell: shell),
            branches: [
              StatefulShellBranch(routes: [
                GoRoute(path: AppRoutes.home, builder: (_, _) => const HomePage()),
              ]),
              StatefulShellBranch(routes: [
                GoRoute(path: AppRoutes.sport, builder: (_, _) => const SportPage()),
              ]),
              StatefulShellBranch(routes: [
                GoRoute(path: AppRoutes.bookings, builder: (_, _) => const BookingsPage()),
              ]),
              StatefulShellBranch(routes: [
                GoRoute(path: AppRoutes.profile, builder: (_, _) => const ProfilePage()),
              ]),
            ],
          ),
        ],
      );
}
