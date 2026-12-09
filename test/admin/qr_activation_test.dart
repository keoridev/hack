import 'package:app_base/features/admin/presentation/pages/access_page.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:app_base/features/worker/state/worker_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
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
