import 'package:app_base/core/router/app_routes.dart';
import 'package:app_base/core/router/app_shell.dart';
import 'package:app_base/features/feed/presentation/pages/feed_detail_page.dart';
import 'package:app_base/features/feed/presentation/pages/feed_page.dart';
import 'package:app_base/features/settings/presentation/pages/settings_page.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

abstract final class AppRouter {
  static final GlobalKey<NavigatorState> _rootNavigatorKey =
      GlobalKey<NavigatorState>(debugLabel: 'root');

  static final GoRouter router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: AppRoutes.feed,
    redirect: (context, state) {
      // Auth / onboarding guard hook:
      // Return a route path (e.g. '/login') when unauthenticated.
      return null;
    },
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.feed,
                builder: (context, state) => const FeedPage(),
                routes: [
                  GoRoute(
                    name: AppRoutes.feedDetailName,
                    path: AppRoutes.feedDetail,
                    builder: (context, state) {
                      final id = state.pathParameters['id']!;
                      return FeedDetailPage(itemId: id);
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.settings,
                builder: (context, state) => const SettingsPage(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
