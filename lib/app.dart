import 'package:app_base/core/router/app_router.dart';
import 'package:app_base/core/theme/app_theme.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:app_base/features/reports/state/reports_store.dart';
import 'package:app_base/features/worker/state/worker_store.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class App extends StatefulWidget {
  const App({required this.store, required this.admin, this.reports, super.key});

  final WorkerStore store;
  final AdminStore admin;
  final ReportsStore? reports;

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  late final ReportsStore _reports = widget.reports ?? ReportsStore();
  late final GoRouter _router = AppRouter.create(widget.store, widget.admin);

  @override
  void dispose() {
    _reports.stopPolling();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ReportsScope(
      store: _reports,
      child: WorkerScope(
      store: widget.store,
      child: ListenableBuilder(
        listenable: widget.store,
        builder: (context, _) => MaterialApp.router(
          title: 'Жайлоо · Альянс Алтын',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: widget.store.themeMode,
          routerConfig: _router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(widget.store.textScale)),
            child: child!,
          ),
        ),
      ),
    ),
    );
  }
}
