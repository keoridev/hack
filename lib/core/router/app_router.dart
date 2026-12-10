import 'package:app_base/core/router/app_routes.dart';
import 'package:app_base/core/theme/app_colors.dart';
import 'package:app_base/features/admin/presentation/admin_shell.dart';
import 'package:app_base/features/admin/presentation/pages/access_page.dart';
import 'package:app_base/features/admin/presentation/pages/calendar_page.dart';
import 'package:app_base/features/admin/presentation/pages/import_page.dart';
import 'package:app_base/features/admin/presentation/widgets/decision_center.dart';
import 'package:app_base/features/admin/presentation/pages/overview_page.dart';
import 'package:app_base/features/admin/presentation/pages/people_page.dart';
import 'package:app_base/features/admin/presentation/pages/rooms_page.dart';
import 'package:app_base/features/admin/presentation/pages/rules_log_pages.dart';
import 'package:app_base/features/admin/presentation/pages/scalability_page.dart';
import 'package:app_base/features/admin/presentation/pages/sport_admin_page.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:app_base/features/assistant/presentation/assistant_page.dart';
import 'package:app_base/features/reports/presentation/admin_reports_page.dart';
import 'package:app_base/features/worker/presentation/pages/bookings_page.dart';
import 'package:app_base/features/worker/presentation/pages/home_page.dart';
import 'package:app_base/features/worker/presentation/pages/login_page.dart';
import 'package:app_base/features/worker/presentation/pages/profile_page.dart';
import 'package:app_base/features/worker/presentation/pages/sport_page.dart';
import 'package:app_base/features/worker/presentation/worker_shell.dart';
import 'package:app_base/features/worker/state/worker_store.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

abstract final class AppRouter {
  static bool get isDesktop => switch (defaultTargetPlatform) {
        TargetPlatform.windows || TargetPlatform.macOS || TargetPlatform.linux => true,
        _ => false,
      };

  static GoRouter create(WorkerStore store, AdminStore admin) => GoRouter(
        initialLocation: isDesktop ? '/admin' : AppRoutes.home,
        refreshListenable: store,
        redirect: (context, state) {
          final atAdmin = state.matchedLocation.startsWith('/admin');
          if (isDesktop) return atAdmin ? null : '/admin';
          if (atAdmin) return store.user == null ? AppRoutes.login : AppRoutes.home;
          final loggedIn = store.user != null;
          final atLogin = state.matchedLocation == AppRoutes.login;
          if (!loggedIn) return atLogin ? null : AppRoutes.login;
          if (atLogin) return AppRoutes.home;
          return null;
        },
        routes: [
          ShellRoute(
            builder: (context, state, child) {
              admin.ensureLoaded();
              return ReportsListener(
                onOpen: () => context.go('/admin/reports'),
                child: AdminShell(store: admin, location: state.matchedLocation, child: child),
              );
            },
            routes: [
              GoRoute(path: '/admin', pageBuilder: (_, _) => const NoTransitionPage(child: OverviewPage())),
              GoRoute(path: '/admin/reports', pageBuilder: (_, _) => const NoTransitionPage(child: AdminReportsPage())),
              GoRoute(path: '/admin/assistant', pageBuilder: (_, _) => const NoTransitionPage(child: AssistantPage())),
              GoRoute(path: '/admin/import', pageBuilder: (_, _) => const NoTransitionPage(child: ImportPage())),
              GoRoute(path: '/admin/decisions', pageBuilder: (_, st) => NoTransitionPage(key:ValueKey(st.uri.toString()),child: DecisionPage(draftOnly:st.uri.queryParameters['mode']=='draft'))),
              GoRoute(
                path: '/admin/rooms',
                pageBuilder: (_, st) => NoTransitionPage(
                  key: ValueKey(st.uri.toString()),
                  child: RoomsPage(camp: st.uri.queryParameters['camp'], corpus: st.uri.queryParameters['corpus']),
                ),
              ),
              GoRoute(path: '/admin/calendar', pageBuilder: (_, _) => const NoTransitionPage(child: CalendarPage())),
              GoRoute(path: '/admin/people', pageBuilder: (_, _) => const NoTransitionPage(child: PeoplePage())),
              GoRoute(path: '/admin/sport', pageBuilder: (_, _) => const NoTransitionPage(child: SportAdminPage())),
              GoRoute(path: '/admin/scale', pageBuilder: (_, _) => const NoTransitionPage(child: ScalabilityPage())),
              GoRoute(path: '/admin/rules', pageBuilder: (_, _) => const NoTransitionPage(child: RulesPage())),
              GoRoute(path: '/admin/access', pageBuilder: (_, _) => const NoTransitionPage(child: AccessPage())),
              GoRoute(path: '/admin/log', pageBuilder: (_, _) => const NoTransitionPage(child: LogPage())),
            ],
          ),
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
