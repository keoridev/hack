import 'dart:io';

import 'package:app_base/features/admin/data/parsers.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:flutter_test/flutter_test.dart';

/// The broken files shown on top of "Пересменка" behave as their labels say.
void main() {
  RotationList parse(String f) =>
      parseRotationXlsx(File('assets/excel/check_$f').readAsBytesSync(), f, directory: const {});

  test('every listed check file exists', () {
    for (final c in AdminStore.checkFiles) {
      expect(File('assets/excel/check_${c.$1}').existsSync(), isTrue, reason: c.$1);
    }
  });

  test('duplicate id blocks the file', () {
    final l = parse('02_duplicate_id.xlsx');
    expect(l.blocked, isTrue);
    expect(l.issues.any((i) => i.text.contains('Повтор табельного номера')), isTrue);
  });

  test('unknown camp, shift, sex are flagged and not guessed', () {
    for (final (f, field) in [
      ('03_unknown_camp.xlsx', 'Лагерь'),
      ('04_unknown_shift.xlsx', 'Смена'),
      ('05_unknown_sex.xlsx', 'Пол'),
    ]) {
      final l = parse(f);
      expect(l.blocked, isFalse, reason: f);
      expect(l.issues.where((i) => i.level == IssueLevel.warn).single.text, contains('«$field» — непонятное значение'),
          reason: f);
    }
  });

  test('valid file reads clean', () {
    final l = parse('01_valid_new.xlsx');
    expect(l.issues, isEmpty);
    expect(l.arrivals.length, 2);
  });
}
