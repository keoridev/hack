import 'package:app_base/features/admin/presentation/pages/scalability_page.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('ScalabilityPage switches demo tabs and toggles service tasks', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = AdminStore(prefs);
    await tester.runAsync(store.load);

    await tester.pumpWidget(
      MaterialApp(
        home: AdminScope(
          store: store,
          child: const Scaffold(body: ScalabilityPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Масштабируемость'), findsOneWidget);
    expect(find.text('Готовность объекта'.toUpperCase()), findsOneWidget);

    // Toggle a service task to resolved.
    await tester.tap(find.text('Решить').first);
    await tester.pumpAndSettle();
    expect(find.text('Выполнено'), findsOneWidget);

    // Switch to Optimizer & Environment tab.
    await tester.tap(find.text('Оптимизатор и среда'));
    await tester.pumpAndSettle();
    expect(find.textContaining('CP-SAT'), findsWidgets);

    // Switch to Architecture & Roadmap tab.
    await tester.tap(find.text('Архитектура и Roadmap'));
    await tester.pumpAndSettle();
    expect(find.text('1. Foundation'), findsOneWidget);
    expect(find.text('5. Adaptive Operations'), findsOneWidget);
  });
}
