import 'dart:io';

import 'package:app_base/features/admin/presentation/pages/import_page.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('File with errors: problem rows panel, edit dialog, room after allocation, bed picker', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    SharedPreferences.setMockInitialValues({});
    final store = AdminStore(await SharedPreferences.getInstance());
    await tester.runAsync(store.load);
    final bytes = File('demo/Вахта_19.01_с_ошибками.xlsx').readAsBytesSync();
    store.importBytes(bytes, 'Вахта_19.01_с_ошибками.xlsx');

    await tester.pumpWidget(MaterialApp(home: AdminScope(store: store, child: const Scaffold(body: ImportPage()))));
    await tester.pumpAndSettle();

    final panel = find.textContaining('Проблемные строки:');
    await tester.scrollUntilVisible(panel, 300, scrollable: find.byType(Scrollable).first);
    expect(panel, findsOneWidget);
    expect(store.problemRows, isNotEmpty);

    // Open the editor of the first row and save it unchanged: no exceptions, dialog closes.
    await tester.ensureVisible(find.text('Изменить').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Изменить').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Исправить строку'), findsOneWidget);
    expect(find.text('Таб. №'), findsOneWidget);
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Исправить строку'), findsNothing);

    // Fix every held row with a fresh tab, then allocate: rooms appear under the rows.
    var n = 9200;
    final d = store.imported!.date;
    for (final p in store.problemRows.where((p) => p.issues.any((i) => i.level.name == 'block')).toList()) {
      store.editRow(
        p.row,
        p.row.copyWith(
          tab: p.held ? '${n++}' : null,
          // The revised parser preserves invalid field errors until the
          // actual field is corrected. This fixture is synthetic; select
          // the canonical roster value explicitly for each bad field.
          sex: p.issues.any((i)=>i.field=='sex') ? (store.people[p.row.tab]?.sex ?? 'М') : null,
          shift: p.issues.any((i)=>i.field=='shift') ? (store.people[p.row.tab]?.shift ?? 'Дневная') : null,
          camp: p.issues.any((i)=>i.field=='camp') ? (store.people[p.row.tab]?.camp ?? 'Пионерский лагерь') : null,
          from: p.isOut ? null : d,
          to: p.isOut ? d : d.add(const Duration(days: 15)),
        ),
        isOut: p.isOut,
      );
    }
    expect(store.imported!.blocked, isFalse, reason: store.imported!.issues.where((i) => i.level.name == 'block').map((i) => i.text).join('; '));
    {
      store.runAllocation();
      await tester.pumpAndSettle();
      expect(store.problemRows, isNotEmpty, reason: 'warnings stay, rows are still shown');
            expect(find.textContaining('Попадёт:'), findsWidgets);
      // Choose another bed through the picker.
      final btn = find.text('Другая кровать').first;
      await tester.ensureVisible(btn);
      await tester.pumpAndSettle();
      await tester.tap(btn);
      await tester.pumpAndSettle();
      expect(find.textContaining('Кровать для'), findsOneWidget);
      await tester.tap(find.byType(ListTile).at(1));
      await tester.pumpAndSettle();
      expect(store.manualBeds, hasLength(1));
            expect(find.textContaining('выбрано вручную'), findsOneWidget);
    }
  });
}
