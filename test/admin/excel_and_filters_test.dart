import 'dart:convert';
import 'dart:typed_data';

import 'package:app_base/app.dart';
import 'package:app_base/features/admin/data/parsers.dart';
import 'package:app_base/features/admin/domain/allocator.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:app_base/features/worker/state/worker_store.dart';
import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Uint8List buildCustomXlsx(
  Map<String, List<List<String>>> sheets, {
  bool prefixXlInRels = false,
  bool omitCellRefs = false,
}) {
  final arc = Archive();
  void add(String name, String text) {
    final data = utf8.encode(text);
    arc.addFile(ArchiveFile(name, data.length, data));
  }

  String esc(String s) => s.replaceAll('&', '&amp;').replaceAll('<', '&lt;');
  final names = sheets.keys.toList();
  add(
    '[Content_Types].xml',
    '<?xml version="1.0"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"/>',
  );
  add(
    'xl/workbook.xml',
    '<workbook xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets>'
    '${[
      for (var i = 0; i < names.length; i++)
        '<sheet name="${names[i]}" sheetId="${i + 1}" r:id="rId${i + 1}"/>',
    ].join()}'
    '</sheets></workbook>',
  );
  add(
    'xl/_rels/workbook.xml.rels',
    '<Relationships>${[
      for (var i = 0; i < names.length; i++)
        '<Relationship Id="rId${i + 1}" Target="${prefixXlInRels ? 'xl/' : ''}worksheets/sheet${i + 1}.xml"/>',
    ].join()}</Relationships>',
  );
  for (var i = 0; i < names.length; i++) {
    final rows = sheets[names[i]]!;
    final buf = StringBuffer('<worksheet><sheetData>');
    for (var r = 0; r < rows.length; r++) {
      buf.write('<row r="${r + 1}">');
      for (var c = 0; c < rows[r].length; c++) {
        if (!omitCellRefs && rows[r][c].isEmpty) continue;
        final refAttr =
            omitCellRefs ? '' : ' r="${String.fromCharCode(65 + c)}${r + 1}"';
        buf.write(
          '<c$refAttr t="inlineStr"><is><t>${esc(rows[r][c])}</t></is></c>',
        );
      }
      buf.write('</row>');
    }
    buf.write('</sheetData></worksheet>');
    add('xl/worksheets/sheet${i + 1}.xml', buf.toString());
  }
  return Uint8List.fromList(ZipEncoder().encode(arc));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'unseen single-sheet Excel with custom columns and slash dates allocates strictly by rules 1-6',
    () async {
      final admin = AdminStore();
      await admin.load();
      expect(admin.loadError, isNull);

      final bytes = buildCustomXlsx(
        {
          'Лист1': [
            ['Заезд вахты 25/02/2027'],
            [
              'Объект проживания',
              'График',
              'Профессия',
              'Отдел',
              'Гендер',
              'Работник',
              'Перс. №',
              'Окончание',
            ],
            [
              'Пионерский (1800)',
              'Дневная',
              'Монтажник',
              'Подрядная организация СтройМонтаж',
              'М',
              'Петров Илья',
              '9101',
              '12.03.27',
            ],
            [
              'Пионерский',
              'Дневная',
              'Инженер ПТО',
              'Подрядная организация СтройМонтаж',
              'Ж',
              'Алиева Айжан',
              '9102',
              '12.03.27',
            ],
            [
              'Пионерский',
              'Дневная',
              'Главный инженер проекта',
              'Геология',
              'М',
              'Сыдыков Эрмек',
              '9103',
              '12.03.27',
            ],
            [
              'Пионерский',
              'Дневная',
              'Фельдшер',
              'Медицинская служба',
              'М',
              'Мамытов Канат',
              '9104',
              '12.03.27',
            ],
            [
              '2700',
              'Ночь',
              'Проходчик',
              'Рудник',
              'М',
              'Осмонов Бакыт',
              '9105',
              '12.03.27',
            ],
            [
              '2700',
              'День',
              'Машинист ПДМ',
              'Рудник',
              'М',
              'Каримов Улан',
              '9106',
              '12.03.27',
            ],
          ],
        },
        prefixXlInRels: true,
        omitCellRefs: true,
      );

      final parsed = parseRotationXlsx(
        bytes,
        'jury_unseen.xlsx',
        directory: admin.people,
      );
      expect(parsed.blocked, isFalse);
      expect(parsed.date, DateTime(2027, 2, 25));
      expect(parsed.arrivals.length, 6);

      final emptyStays = <String, Stay>{};
      final allocator = Allocator(admin.model, emptyStays);
      final res = allocator.run(parsed);

      expect(res.noPlace, isEmpty);
      expect(res.placed.length, 6);
      expect(
        Allocator(admin.model, res.stays, extra: res.newPeople).audit(),
        isEmpty,
      );

      Room roomFor(String tab) {
        final bedId = res.placed.firstWhere((p) => p.person.id == tab).bedId;
        return admin.model.roomOf(bedId);
      }

      expect(roomFor('9101').corpus, 'П4');
      expect(roomFor('9102').corpus, 'П3');
      expect(roomFor('9102').female, isTrue);
      expect(roomFor('9103').corpus, 'П1');
      expect(roomFor('9104').corpus, 'П3');
      expect(roomFor('9104').female, isFalse);
      expect(roomFor('9105').corpus, 'Л2');
      expect(roomFor('9106').corpus, 'Л1');
    },
  );

  testWidgets('admin filters on People, Access, Rooms, and Import work cleanly',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    tester.view.physicalSize = const Size(1440, 920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final workerStore = WorkerStore(prefs);
    final adminStore = AdminStore(prefs);
    await tester.runAsync(adminStore.load);

    await tester.pumpWidget(App(store: workerStore, admin: adminStore));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Сотрудники'));
    await tester.pumpAndSettle();
    expect(find.textContaining('найдено 1018'), findsOneWidget);

    await tester.tap(find.text('2700'));
    await tester.pumpAndSettle();
    expect(find.textContaining('найдено 1018'), findsNothing);

    await tester.tap(find.text('На объекте'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'ИТР');
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(find.textContaining('найдено 0'), findsNothing);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Доступ и ПИН'));
    await tester.pumpAndSettle();
    adminStore.issuePin('1116');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Выдан'));
    await tester.pumpAndSettle();
    expect(find.text('1116'), findsOneWidget);

    adminStore.setBlocked('1116', true, reason: 'тест');
    await tester.pumpAndSettle();
    expect(find.text('1116'), findsNothing);

    await tester.tap(find.text('Заблокирован'));
    await tester.pumpAndSettle();
    expect(find.text('1116'), findsOneWidget);

    await tester.tap(find.text('Номерной фонд'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('П2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ремонт'));
    await tester.pumpAndSettle();
    expect(find.text('308'), findsOneWidget);

    await tester.tap(find.text('Пересменка'));
    await tester.pumpAndSettle();
    adminStore.importDemo('Вахта_2027-01-19.xlsx');
    adminStore.runAllocation();
    await tester.pumpAndSettle();

    expect(adminStore.draft?.noPlace.length, 1);
    expect(adminStore.draft?.noPlace.single.person.id, '2039');

    adminStore.liftRepairAndRerun('П2-308');
    await tester.pumpAndSettle();
    expect(adminStore.draft?.noPlace, isEmpty);
    expect(
      Allocator(
        adminStore.model,
        adminStore.draft!.stays,
        extra: adminStore.draft!.newPeople,
      ).audit().map((v) => v.text),
      isEmpty,
    );
  });
}
