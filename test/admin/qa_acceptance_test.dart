import 'dart:math';

import 'package:app_base/features/admin/domain/allocator.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/admin/presentation/admin_ui.dart';
import 'package:app_base/features/admin/presentation/pages/import_page.dart';
import 'package:app_base/features/admin/presentation/pages/overview_page.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'excel_and_filters_test.dart' show buildCustomXlsx;
import 'stress_test.dart' show camp, row, listOf;

// Counts extracted independently from the original customer archive, not from
// parseRotationXlsx, AdminStore.forecast, or Allocator.audit().
const rotations = <(String, int, int)>[
  ('2026-12-12', 137, 135), ('2026-12-16', 127, 125),
  ('2026-12-20', 127, 125), ('2026-12-23', 126, 124),
  ('2026-12-27', 137, 137), ('2026-12-31', 127, 127),
  ('2027-01-04', 127, 127), ('2027-01-07', 126, 126),
  ('2027-01-11', 137, 137), ('2027-01-15', 127, 127),
  ('2027-01-19', 127, 127), ('2027-01-22', 126, 126),
  ('2027-01-26', 137, 137), ('2027-01-30', 127, 127),
  ('2027-02-03', 127, 127), ('2027-02-06', 126, 126),
];

const firstArrivals = '1003 1007 1009 1013 1015 1027 1033 1035 1041 1043 1045 1049 1059 1061 1071 1083 1087 1091 1095 1101 1103 1113 1153 1181 1197 1201 1209 1215 1223 1239 1241 1249 1251 1253 1255 1265 1271 1275 1285 1295 1299 1315 1317 1323 1325 1327 1331 1343 1347 1357 1361 1375 1377 1379 1387 1389 1393 1405 1413 1415 1417 1423 1429 1437 1439 1443 1451 1453 1457 1461 1485 1491 1501 1503 1513 1515 1517 1525 1527 1535 1539 1541 1563 1569 1571 1575 1581 1597 1601 1607 1617 1627 1629 1637 1641 1643 1645 1649 1657 1659 1661 1665 1669 1671 1681 1687 1705 1723 1725 1739 1741 1743 1749 1789 1791 1813 1815 1837 1855 1865 1879 1891 1903 1909 1925 1929 1943 1947 1953 1955 1959 1961 1997 2001 2017 2019 2020';
const firstDepartures = '1004 1008 1010 1014 1016 1028 1034 1036 1042 1044 1046 1050 1060 1062 1072 1084 1088 1092 1096 1102 1104 1114 1154 1182 1198 1202 1210 1216 1224 1240 1242 1250 1252 1254 1256 1266 1272 1276 1286 1296 1300 1316 1318 1324 1326 1328 1332 1344 1348 1358 1362 1376 1378 1380 1388 1390 1394 1406 1414 1416 1418 1424 1430 1438 1440 1444 1452 1454 1458 1462 1486 1492 1502 1504 1514 1516 1518 1526 1528 1536 1540 1542 1564 1570 1572 1576 1582 1598 1602 1608 1618 1628 1630 1638 1642 1644 1646 1650 1658 1660 1662 1666 1670 1672 1682 1688 1706 1724 1726 1740 1742 1744 1750 1790 1792 1814 1816 1838 1856 1866 1880 1892 1904 1910 1926 1930 1944 1948 1954 1956 1960 1962 1998 2002 2018';

Map<String, String> snapshot(Map<String, Stay> stays) => {
  for (final entry in stays.entries)
    entry.key: '${entry.value.personId}|${entry.value.from.toIso8601String()}|${entry.value.to.toIso8601String()}',
};

// Independent checks: traverse raw rooms, beds, persons and stays. Never call
// the allocator's own audit, admissibility, or candidate-selection methods.
void verifyState(CampModel model, Map<String, Person> people,
    Map<String, Stay> stays, String context) {
  final ids = <String>{};
  final beds = {for (final b in model.beds) b.id: b};
  final rooms = {for (final r in model.rooms) r.id: r};
  final occupied = <String, int>{};
  final shifts = <String, Set<String>>{};
  for (final entry in stays.entries) {
    final s = entry.value;
    expect(entry.key, s.bedId, reason: context);
    expect(ids.add(s.personId), isTrue, reason: '$context duplicate ${s.personId}');
    expect(beds.containsKey(s.bedId), isTrue, reason: context);
    final room = rooms[beds[s.bedId]!.roomId]!;
    final p = people[s.personId];
    expect(p, isNotNull, reason: '$context unknown ${s.personId}');
    expect(room.repair, isFalse, reason: '$context repair ${room.id}');
    expect(s.from.isBefore(s.to), isTrue, reason: '$context invalid stay interval');
    occupied.update(room.id, (v) => v + 1, ifAbsent: () => 1);
    if (p!.isGuest) continue;
    expect(p.camp, room.camp, reason: '$context wrong camp ${p.id}');
    expect(p.sex, room.female ? 'Ж' : 'М', reason: '$context wrong sex zone ${p.id}');
    if (p.sex == 'Ж') {
      expect((room.corpus, room.floor), ('П3', 2), reason: context);
    }
    expect(['Дневная', 'Ночная'], contains(p.shift), reason: context);
    shifts.putIfAbsent(room.id, () => {}).add(p.shift);
  }
  for (final room in rooms.values) {
    expect(occupied[room.id] ?? 0, lessThanOrEqualTo(room.places), reason: context);
    expect(shifts[room.id]?.length ?? 0, lessThanOrEqualTo(1), reason: '$context mixed shifts ${room.id}');
  }
}

void verifyArrivals(RotationList input, AllocationResult result, CampModel model, String context) {
  final expected = input.arrivals.map((r) => r.tab).toList();
  final actual = [
    ...result.returned.map((p) => p.person.id),
    ...result.placed.map((p) => p.person.id),
    ...result.noPlace.map((p) => p.person.id),
  ];
  expect(actual, unorderedEquals(expected), reason: '$context arrival accounting');
  expect(result.departed.map((d) => d.person.id),
      unorderedEquals(input.departures.map((r) => r.tab)), reason: context);
  for (final p in [...result.returned, ...result.placed]) {
    expect(result.stays[p.bedId]?.personId, p.person.id, reason: context);
  }
  for (final p in result.returned) {
    final b = model.beds.singleWhere((b) => b.id == p.bedId);
    expect([b.fixedTab, b.partnerTab], contains(p.person.id), reason: context);
  }
  for (final n in result.noPlace) {
    expect(n.reason.trim(), isNotEmpty, reason: context);
    expect(result.stays.values.any((s) => s.personId == n.person.id), isFalse, reason: context);
  }
}

void kpi(WidgetTester tester, String label, int expected) {
  final f = find.byWidgetPredicate((w) => w is Kpi && w.label == label);
  expect(f, findsOneWidget);
  expect(find.descendant(of: f, matching: find.text('$expected')), findsOneWidget);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('all 16 customer rotations: independent counts, roster and state constraints', () async {
    final store = AdminStore();
    addTearDown(store.dispose);
    await store.load();
    expect(store.loadError, isNull);
    expect(store.model.rooms.length, 250);
    expect(store.model.beds.length, 600);
    expect(store.stays.length, 511);
    verifyState(store.model, store.people, store.stays, 'initial');
    for (final (date, incoming, outgoing) in rotations) {
      store.importDemo('Вахта_$date.xlsx');
      final input = store.imported!;
      expect(input.date, DateTime.parse(date));
      expect(input.blocked, isFalse, reason: date);
      expect(input.arrivals.length, incoming, reason: date);
      expect(input.departures.length, outgoing, reason: date);
      if (date == rotations.first.$1) {
        expect(input.arrivals.map((r) => r.tab), unorderedEquals(firstArrivals.split(' ')));
        expect(input.departures.map((r) => r.tab), unorderedEquals(firstDepartures.split(' ')));
        expect(input.newcomers, 2);
      }
      final before = snapshot(store.stays);
      final priorPeople = {...store.people};
      final expectedResidents = {
        for (final s in store.stays.values)
          if (priorPeople[s.personId]?.isGuest == false) s.personId,
      }..removeAll(input.departures.map((r) => r.tab));
      store.runAllocation();
      expect(snapshot(store.stays), before, reason: '$date draft mutated confirmed state');
      final result = store.draft!;
      verifyArrivals(input, result, store.model, date);
      final people = {...priorPeople, ...result.newPeople};
      verifyState(store.model, people, result.stays, date);
      expectedResidents.addAll([...result.returned, ...result.placed].map((p) => p.person.id));
      expect(result.stays.values.where((s) => people[s.personId]?.isGuest == false).map((s) => s.personId),
          unorderedEquals(expectedResidents), reason: '$date unrelated residents lost');
      final expectedSnapshot = snapshot(result.stays);
      store.confirmDraft();
      expect(snapshot(store.stays), expectedSnapshot, reason: date);
      expect(store.appliedUntil, DateTime.parse(date));
      expect(store.imported, isNull);
      expect(store.draft, isNull);
    }
  });

  test('32 deterministic random scenarios preserve independent invariants', () {
    for (var seed = 0; seed < 32; seed++) {
      final rnd = Random(seed);
      final model = camp(roomsPerCorpus: 12, beds: 2 + rnd.nextInt(3));
      for (final room in model.rooms) {
        room.repair = rnd.nextInt(10) == 0;
      }
      final rows = [
        for (var i = 0; i < 200; i++)
          row('qa-$seed-$i', sex: rnd.nextInt(4) == 0 ? 'Ж' : 'М',
              camp: rnd.nextBool() ? kPioneer : kCamp2700,
              shift: rnd.nextBool() ? 'Дневная' : 'Ночная'),
      ];
      final input = listOf(rows);
      final result = Allocator(model, {}).run(input);
      final context = 'seed=$seed';
      verifyArrivals(input, result, model, context);
      verifyState(model, {...model.people, ...result.newPeople}, result.stays, context);
      final again = Allocator(model, {}).run(input);
      expect(snapshot(again.stays), snapshot(result.stays), reason: '$context non-deterministic');
      expect(again.noPlace.map((n) => n.person.id), result.noPlace.map((n) => n.person.id));
    }
  });

  testWidgets('overview -> import -> draft -> confirm -> overview shows real counts', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = AdminStore(prefs);
    await tester.runAsync(store.load);
    expect(store.loadError, isNull);
    final router = GoRouter(initialLocation: '/admin', routes: [
      GoRoute(path: '/admin', builder: (_, _) => const Scaffold(body: OverviewPage())),
      GoRoute(path: '/admin/import', builder: (_, _) => const Scaffold(body: ImportPage())),
      GoRoute(path: '/admin/access', builder: (_, _) => const Scaffold(body: Text('Доступ после подтверждения'))),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(AdminScope(store: store, child: MaterialApp.router(routerConfig: router)));
    await tester.pumpAndSettle();
    kpi(tester, 'Кроватей', 600);
    kpi(tester, 'Занято', 511);
    kpi(tester, 'Свободно', 85);
    kpi(tester, 'На ремонте', 4);

    await tester.tap(find.text('Загрузить список Excel'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Вахта_2026-12-12.xlsx'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    kpi(tester, 'Заезжают', 137);
    kpi(tester, 'Уезжают', 135);
    kpi(tester, 'Новые', 2);
    final before = snapshot(store.stays);
    await tester.tap(find.text('Запустить расселение'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    final draft = store.draft!;
    verifyArrivals(store.imported!, draft, store.model, 'UI');
    expect(snapshot(store.stays), before);
    expect(draft.noPlace, isEmpty);
    kpi(tester, 'На свою кровать', draft.returned.length);
    kpi(tester, 'Подобрали', draft.placed.length);
    kpi(tester, 'Без места', 0);
    kpi(tester, 'Освобождают', 135);
    final expected = snapshot(draft.stays);
    // The list is scrolled down to the preview by design.
    await tester.scrollUntilVisible(find.text('Подтвердить расселение'), -500,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Подтвердить расселение'));
    await tester.pumpAndSettle();
    expect(find.text('Доступ после подтверждения'), findsOneWidget);
    expect(store.activationCodes, isNotEmpty);
    router.go('/admin');
    await tester.pumpAndSettle();
    expect(find.text('Обзор лагерей'), findsOneWidget);
    expect(snapshot(store.stays), expected);
    final busy = expected.length;
    kpi(tester, 'Занято', busy);
    kpi(tester, 'Свободно', 600 - busy - 4);
    expect(tester.takeException(), isNull);
  });

  testWidgets('duplicate Excel blocks actual run button and leaves occupancy untouched', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = AdminStore();
    await tester.runAsync(store.load);
    expect(store.loadError, isNull);
    final before = snapshot(store.stays);
    final entry = ['900001', 'QA', 'М', 'Дневная', kPioneer, '12.12.2026', '27.12.2026'];
    store.importBytes(buildCustomXlsx({
      'Заезд': [
        ['Таб. №', 'ФИО', 'Пол', 'Смена', 'Лагерь', 'Дата заезда', 'Дата выезда'],
        entry, entry,
      ],
    }), 'duplicate.xlsx');
    await tester.pumpWidget(MaterialApp(home: AdminScope(store: store, child: const Scaffold(body: ImportPage()))));
    await tester.pumpAndSettle();
    expect(store.imported!.blocked, isTrue);
    final run = find.byWidgetPredicate((w) => w is Btn && w.label == 'Запустить расселение');
    expect(tester.widget<Btn>(run).onPressed, isNull);
    expect(find.text('Подтвердить расселение'), findsNothing);
    expect(snapshot(store.stays), before);
    expect(tester.takeException(), isNull);
  });
}
