import 'package:app_base/app.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:app_base/features/reports/state/reports_store.dart';
import 'package:app_base/features/worker/state/worker_store.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ReportsStore.useDemoCloud = !const bool.fromEnvironment(
    'NO_CLOUD',
  ); // --dart-define=NO_CLOUD=true: laptop relay
  final prefs = await SharedPreferences.getInstance();
  runApp(
    App(
      store: WorkerStore(prefs),
      admin: AdminStore(prefs),
      reports: ReportsStore(prefs),
    ),
  );
}
