import 'package:app_base/app.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:app_base/features/worker/state/worker_store.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('worker login, tab navigation, logout, and re-login do not throw',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    tester.view.physicalSize = const Size(420, 920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final workerStore = WorkerStore(prefs);
    final adminStore = AdminStore();

    await tester.pumpWidget(App(store: workerStore, admin: adminStore));
    await tester.pumpAndSettle();

    expect(find.text('Введите табельный номер'), findsOneWidget);

    for (final digit in ['1', '1', '1', '6']) {
      await tester.tap(find.widgetWithText(InkWell, digit));
      await tester.pump();
    }
    await tester.tap(find.text('Далее'));
    await tester.pumpAndSettle();

    expect(find.text('Введите PIN-код'), findsOneWidget);
    for (final digit in ['1', '1', '1', '1']) {
      await tester.tap(find.widgetWithText(InkWell, digit));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(workerStore.user?.tabNo, '1116');
    expect(find.textContaining('Здравствуйте'), findsOneWidget);

    await tester.tap(find.text('Спорт'));
    await tester.pumpAndSettle();
    expect(find.text('Спортзал и секции'), findsOneWidget);

    await tester.tap(find.text('Записи'));
    await tester.pumpAndSettle();
    expect(find.text('Мои записи'), findsOneWidget);

    await tester.tap(find.text('Профиль'));
    await tester.pumpAndSettle();
    expect(find.text('Иманалиев Адилет'), findsOneWidget);

    final logoutBtn = find.text('Выйти');
    await tester.ensureVisible(logoutBtn);
    await tester.pumpAndSettle();
    await tester.tap(logoutBtn);
    await tester.pumpAndSettle();

    expect(workerStore.user, isNull);
    expect(find.text('Введите табельный номер'), findsOneWidget);

    for (final digit in ['1', '8', '0', '6']) {
      await tester.tap(find.widgetWithText(InkWell, digit));
      await tester.pump();
    }
    await tester.tap(find.text('Далее'));
    await tester.pumpAndSettle();

    for (final digit in ['1', '1', '1', '1']) {
      await tester.tap(find.widgetWithText(InkWell, digit));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(workerStore.user?.tabNo, '1806');

    await tester.tap(find.text('Профиль'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Выйти'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Выйти'));
    await tester.pumpAndSettle();

    expect(workerStore.user, isNull);
    expect(find.text('Введите табельный номер'), findsOneWidget);
  });

  testWidgets(
      'Google-style phone + PIN registration, logout, and sign-in by phone',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    tester.view.physicalSize = const Size(400, 920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final workerStore = WorkerStore(prefs);
    final adminStore = AdminStore();

    await tester.pumpWidget(App(store: workerStore, admin: adminStore));
    await tester.pumpAndSettle();

    final createBtn = find.text('Создать аккаунт');
    await tester.ensureVisible(createBtn);
    await tester.pumpAndSettle();
    await tester.tap(createBtn);
    await tester.pumpAndSettle();

    expect(find.text('Регистрация в Жайлоо'), findsOneWidget);

    for (final digit in ['7', '0', '0', '1', '2', '3', '4', '5', '6']) {
      await tester.tap(find.widgetWithText(InkWell, digit));
      await tester.pump();
    }
    final next1 = find.text('Далее');
    await tester.ensureVisible(next1);
    await tester.pumpAndSettle();
    await tester.tap(next1);
    await tester.pumpAndSettle();

    expect(find.text('Данные сотрудника'), findsOneWidget);
    expect(find.text('+996 (700) 12-34-56'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Турсунов Канат');
    await tester.pump();

    final next2 = find.text('Далее');
    await tester.ensureVisible(next2);
    await tester.pumpAndSettle();
    await tester.tap(next2);
    await tester.pumpAndSettle();

    expect(find.text('Придумайте PIN-код'), findsOneWidget);
    for (final digit in ['2', '5', '8', '0']) {
      await tester.tap(find.widgetWithText(InkWell, digit));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(find.text('Повторите PIN-код'), findsOneWidget);
    for (final digit in ['2', '5', '8', '0']) {
      await tester.tap(find.widgetWithText(InkWell, digit));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(workerStore.user?.fullName, 'Турсунов Канат');
    expect(workerStore.user?.formattedPhone, '+996 (700) 12-34-56');
    expect(find.textContaining('Здравствуйте'), findsOneWidget);

    await tester.tap(find.text('Профиль'));
    await tester.pumpAndSettle();
    expect(find.text('Турсунов Канат'), findsOneWidget);
    expect(find.text('+996 (700) 12-34-56'), findsOneWidget);

    final logoutBtn = find.text('Выйти');
    await tester.ensureVisible(logoutBtn);
    await tester.pumpAndSettle();
    await tester.tap(logoutBtn);
    await tester.pumpAndSettle();

    expect(workerStore.user, isNull);

    await tester.tap(find.text('Телефон'));
    await tester.pumpAndSettle();
    expect(find.text('Вход по номеру телефона'), findsOneWidget);

    for (final digit in ['7', '0', '0', '1', '2', '3', '4', '5', '6']) {
      await tester.tap(find.widgetWithText(InkWell, digit));
      await tester.pump();
    }
    final nextLogin = find.text('Далее');
    await tester.ensureVisible(nextLogin);
    await tester.pumpAndSettle();
    await tester.tap(nextLogin);
    await tester.pumpAndSettle();

    expect(find.text('Введите PIN-код'), findsOneWidget);
    expect(find.text('Турсунов Канат'), findsOneWidget);

    for (final digit in ['2', '5', '8', '0']) {
      await tester.tap(find.widgetWithText(InkWell, digit));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(workerStore.user?.fullName, 'Турсунов Канат');

    await tester.tap(find.text('Профиль'));
    await tester.pumpAndSettle();
    expect(find.text('ЗАРПЛАТА ЗА ВАХТУ'), findsOneWidget);
    await tester.ensureVisible(find.text('English'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('Profile'), findsWidgets);
    expect(find.text('LANGUAGE'), findsOneWidget);

    await tester.ensureVisible(find.text('Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Enter personnel number'), findsOneWidget);

    await tester.tap(find.text('RU'));
    await tester.pumpAndSettle();
    expect(find.text('Введите табельный номер'), findsOneWidget);
  });
}
