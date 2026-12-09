import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/admin/presentation/pages/access_page.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:app_base/features/worker/state/worker_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  autoIssueTest();
  fillMissingTest();
  editAndPlaceTest();
  onSiteTest();
  test('One-time QR activation code works end-to-end and cannot be reused', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final admin = AdminStore(prefs);
    await admin.load();
    final worker = WorkerStore(prefs);

    final code = admin.issueActivationCode('1116');
    expect(code.code, matches(RegExp(r'^[A-Z0-9]{3}-[A-Z0-9]{3}$')));
    expect(code.qrPayload, startsWith('jailoo://activate?'));

    // Lookup works both by short code and by full QR URI.
    expect(worker.lookupActivationCode(code.code)?.tabNo, '1116');
    expect(worker.lookupActivationCode(code.qrPayload)?.tabNo, '1116');

    // Weak PIN is rejected.
    expect(
      worker.activateWithCode(code: code, pin: '1111'),
      ActivationResult.weakPin,
    );

    // Valid worker-chosen PIN activates and signs in.
    expect(
      worker.activateWithCode(code: code, pin: '4829'),
      ActivationResult.ok,
    );
    expect(worker.user?.tabNo, '1116');

    // Code is one-time: cannot be looked up or reused again.
    expect(worker.lookupActivationCode(code.code), isNull);
    expect(
      worker.activateWithCode(code: code, pin: '7391'),
      ActivationResult.alreadyUsed,
    );

    // Worker can log out and sign back in with their self-chosen PIN.
    worker.logout();
    expect(worker.login('1116', '4829'), LoginResult.ok);
    expect(admin.log.where((e) => e.text.contains('4829')), isEmpty);
  });

  testWidgets('AccessPage QR dialog + worker phone simulator activates access live', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final admin = AdminStore(prefs);
    await tester.runAsync(admin.load);

    await tester.pumpWidget(
      MaterialApp(
        home: AdminScope(
          store: admin,
          child: const Scaffold(body: AccessPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Issue QR access for the first row.
    await tester.tap(find.text('Выдать доступ').first);
    await tester.pumpAndSettle();

    expect(find.text('ОДНОРАЗОВЫЙ ДОСТУП · QR'), findsOneWidget);
    expect(find.text('Экран вахтовика (демо)'), findsOneWidget);

    // Open in-app worker phone simulator.
    await tester.tap(find.text('Экран вахтовика (демо)'));
    await tester.pumpAndSettle();

    expect(find.text('QR-код распознан'), findsOneWidget);
    await tester.tap(find.text('Это я — задать ПИН'));
    await tester.pumpAndSettle();

    // Enter 4-digit PIN: 4829 twice.
    for (final d in ['4', '8', '2', '9']) {
      await tester.tap(find.widgetWithText(OutlinedButton, d));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('Повторите ПИН для проверки'), findsOneWidget);

    for (final d in ['4', '8', '2', '9']) {
      await tester.tap(find.widgetWithText(OutlinedButton, d));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(find.text('Доступ активирован!'), findsOneWidget);
    await tester.tap(find.text('Готово'));
    await tester.pumpAndSettle();

    expect(find.text('Активен'), findsWidgets);
  });
}

void autoIssueTest() {
  test('Confirming a settlement prepares access codes for everyone settled, nobody by hand', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final admin = AdminStore(prefs);
    await admin.load();
    // One worker already has a PIN: must not get a code.
    admin.issuePin('1116');

    admin.importDemo('Вахта_2027-01-19.xlsx');
    admin.runAllocation();
    final d = admin.draft!;
    final settled = [...d.returned, ...d.placed].map((x) => x.person.id).toSet();
    expect(settled, isNotEmpty);
    expect(admin.pendingCodes, isEmpty);

    admin.confirmDraft();
    final waiting = admin.pendingCodes.map((c) => c.tabNo).toSet();
    expect(waiting, settled.where((t) => t != '1116').toSet());
    expect(waiting.contains('1116'), isFalse);
    // Nothing for people without a bed.
    for (final n in d.noPlace) {
      expect(waiting.contains(n.person.id), isFalse);
    }
    expect(admin.log.last.text, contains('Коды доступа подготовлены автоматически'));
  });
}

void fillMissingTest() {
  test('Empty sex/shift/camp of an unknown arrival can be filled in the app, then no issue is left', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final admin = AdminStore(await SharedPreferences.getInstance());
    await admin.load();
    final row = RotationRow(
      line: 5, tab: '9001', name: 'Тестов Тест', sex: '', dept: 'Рудник', position: '', shift: '', camp: '',
      from: DateTime(2027, 1, 19), to: DateTime(2027, 2, 3), note: 'новый', sheet: 'Заезд',
    );
    admin.imported = RotationList(
      fileName: 'x.xlsx',
      date: DateTime(2027, 1, 19),
      arrivals: [row],
      departures: [],
      columns: {},
      issues: [
        const ImportIssue(IssueLevel.warn, 'Заезд', 5, '9001 Тестов Тест: «Пол» — пусто. Человек попадёт в «Без места» до уточнения', code: IssueCode.fields),
      ],
    );
    expect(admin.incompleteRows.single.tab, '9001');
    expect(admin.missingFields(row), ['sex', 'shift', 'camp']);

    admin.fillRow('9001', sex: 'М');
    admin.fillRow('9001', shift: 'Дневная');
    expect(admin.incompleteRows, hasLength(1), reason: 'camp is still missing');
    expect(admin.imported!.issues, hasLength(1));
    admin.fillRow('9001', camp: kPioneer);
    expect(admin.incompleteRows, isEmpty);
    expect(admin.imported!.issues, isEmpty);
    expect(admin.log.last.text, contains('Тестов Тест'));
  });
}

void editAndPlaceTest() {
  test('A held row (empty tab) is corrected in the app, gets a room after re-run, and can be moved by hand', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final admin = AdminStore(await SharedPreferences.getInstance());
    await admin.load();
    admin.importDemo('Вахта_2027-01-19.xlsx');
    final list = admin.imported!;
    expect(list.blocked, isFalse);
    // Simulate a broken line: empty tab number, held back by the parser.
    final date = list.date;
    final broken = RotationRow(
      line: 99, sheet: 'Заезд', tab: '', name: 'Новиков Пётр', sex: 'М', dept: 'Рудник', position: 'Горнорабочий',
      shift: 'Дневная', camp: kPioneer, from: date, to: date.add(const Duration(days: 15)), note: 'новый',
    );
    list.held = [HeldRow(broken, isOut: false)];
    list.issues = [...list.issues, const ImportIssue(IssueLevel.block, 'Заезд', 99, 'Пустой табельный номер (Новиков Пётр)', code: IssueCode.tab)];
    expect(admin.problemRows.where((p) => p.held), hasLength(1));
    expect(admin.imported!.blocked, isTrue);

    // Correct the tab: the row joins the arrivals, the file is no longer blocked.
    expect(admin.editRow(broken, broken.copyWith(tab: '9100'), isOut: false), isNull);
    expect(admin.imported!.blocked, isFalse);
    expect(admin.imported!.arrivals.any((r) => r.tab == '9100'), isTrue);

    admin.runAllocation();
    final auto = admin.draftBedOf('9100');
    expect(auto, isNotNull, reason: 'a new man on the day shift fits somewhere');
    final p = admin.draftPerson('9100')!;
    final options = admin.freeBedsFor(p);
    expect(options, isNotEmpty);
    for (final b in options) {
      final room = admin.model.roomById[b.roomId]!;
      expect(room.female, isFalse);
      expect(room.camp, kPioneer);
      expect(room.repair, isFalse);
    }
    final other = options.firstWhere((b) => b.id != auto);
    admin.chooseBed('9100', other.id);
    expect(admin.draftBedOf('9100'), other.id);
    expect(admin.draft!.stays.values.where((st) => st.personId == '9100'), hasLength(1));

    // Changing sex of the problem row re-runs the allocation and keeps rules:
    // the hand-picked men's bed no longer fits, so the person moves to a women's room.
    final row = admin.imported!.arrivals.firstWhere((r) => r.tab == '9100');
    admin.editRow(row, row.copyWith(sex: 'Ж'), isOut: false);
    expect(admin.draft, isNotNull);
    final now = admin.draftBedOf('9100');
    if (now != null) {
      expect(admin.model.roomById[admin.model.bedById[now]!.roomId]!.female, isTrue);
    }
  });
}

void onSiteTest() {
  test('One click prepares codes for people already living in the camp without access', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final admin = AdminStore(await SharedPreferences.getInstance());
    await admin.load();
    final before = admin.onSiteWithoutAccess.length;
    expect(before, greaterThan(0));
    expect(admin.issueCodesForOnSite(), before);
    expect(admin.onSiteWithoutAccess, isEmpty);
    expect(admin.pendingCodes.length, before);
  });
}
