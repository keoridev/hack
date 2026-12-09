import 'package:app_base/features/admin/presentation/pages/import_page.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('ImportPage shows Loader on import and filters uploaded rows', (tester) async {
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
          child: const Scaffold(body: ImportPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tap the first demo file in the list.
    await tester.tap(find.textContaining('Вахта_2026-12-12.xlsx'));
    await tester.pump();

    // Visible Loader banner should appear during import.
    expect(find.text('Загружаем и проверяем список пересменки…'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    // Wait for import delay to complete.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    // Uploaded rows section and filter controls should be visible.
    await tester.scrollUntilVisible(find.text('СОДЕРЖИМОЕ ЗАГРУЖЕННОГО ФАЙЛА'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('СОДЕРЖИМОЕ ЗАГРУЖЕННОГО ФАЙЛА'), findsOneWidget);
    expect(find.text('Все лагеря'), findsOneWidget);
    expect(find.text('Все смены'), findsOneWidget);

    // Filter by shift ("Ночная").
    await tester.ensureVisible(find.text('Ночная').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ночная').first);
    await tester.pumpAndSettle();
    expect(find.text('Сбросить'), findsOneWidget);

    // Reset filters.
    await tester.ensureVisible(find.text('Сбросить'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Сбросить'));
    await tester.pumpAndSettle();
    expect(find.text('Сбросить'), findsNothing);
  });
}
