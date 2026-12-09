import 'dart:typed_data';

import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/admin/data/xlsx_reader.dart';

/// `;`-separated CSV with a BOM, as exported from the HR system.
List<Map<String, String>> parseCsv(String text) {
  final lines = text.replaceFirst('﻿', '').split('\n').map((l) => l.trimRight()).where((l) => l.isNotEmpty).toList();
  if (lines.isEmpty) return [];
  final head = lines.first.split(';').map((h) => h.trim()).toList();
  return [
    for (final l in lines.skip(1))
      {for (var (i, v) in l.split(';').indexed) if (i < head.length) head[i]: v.trim()},
  ];
}

final _dmy = RegExp(r'(\d{1,2})\.(\d{1,2})\.(\d{4})');
final _ymd = RegExp(r'(\d{4})-(\d{2})-(\d{2})');

DateTime? parseDate(String? s) {
  if (s == null) return null;
  final m = _dmy.firstMatch(s);
  if (m != null) return DateTime(int.parse(m[3]!), int.parse(m[2]!), int.parse(m[1]!));
  final y = _ymd.firstMatch(s);
  if (y != null) return DateTime(int.parse(y[1]!), int.parse(y[2]!), int.parse(y[3]!));
  return null;
}

/// Our fields and the words that recognise them in somebody else's header.
const _fields = <String, List<String>>{
  'tab': ['таб'],
  'name': ['фио', 'ф.и.о', 'сотрудник', 'работник'],
  'sex': ['пол'],
  'dept': ['подразд', 'отдел', 'служба'],
  'position': ['должн', 'профес'],
  'shift': ['смен'],
  'camp': ['лагер', 'объект прожив'],
  'from': ['заезд', 'начал'],
  'to': ['выезд', 'оконч', 'убыт'],
  'note': ['примеч', 'коммент'],
};

const fieldTitles = <String, String>{
  'tab': 'Таб. №',
  'name': 'ФИО',
  'sex': 'Пол',
  'dept': 'Подразделение',
  'position': 'Должность',
  'shift': 'Смена',
  'camp': 'Лагерь',
  'from': 'Дата заезда',
  'to': 'Дата выезда',
  'note': 'Примечание',
};

/// Reads an HR rotation workbook: sheets «Заезд» and «Выезд», a title row with
/// the date, a header row somewhere in the first rows. Columns are found by
/// meaning, not by position, so a reordered or renamed file still works.
RotationList parseRotationXlsx(Uint8List bytes, String fileName, {required Map<String, Person> directory}) {
  final book = readXlsx(bytes);
  final arrivals = <RotationRow>[];
  final departures = <RotationRow>[];
  final issues = <ImportIssue>[];
  final columns = <String, String>{};
  DateTime? date;

  for (final entry in book.entries) {
    final sheetName = entry.key;
    final lower = sheetName.toLowerCase();
    final isOut = lower.contains('выезд') || lower.contains('убыт');
    final isIn = lower.contains('заезд') || lower.contains('прибыт');
    if (!isIn && !isOut) continue;
    final rows = entry.value;

    // Header: first row (within 15) that has a «таб» cell.
    var headerAt = -1;
    for (var i = 0; i < rows.length && i < 15; i++) {
      date ??= parseDate(rows[i].join(' '));
      if (rows[i].any((c) => c.toLowerCase().contains('таб'))) {
        headerAt = i;
        break;
      }
    }
    if (headerAt < 0) {
      issues.add(ImportIssue(IssueLevel.block, sheetName, 0, 'Не найдена строка заголовков с колонкой «Таб. №»'));
      continue;
    }
    final header = rows[headerAt];
    final idx = <String, int>{};
    for (var c = 0; c < header.length; c++) {
      final h = header[c].toLowerCase();
      if (h.isEmpty) continue;
      for (final f in _fields.entries) {
        if (idx.containsKey(f.key)) continue;
        if (f.value.any(h.contains)) {
          idx[f.key] = c;
          columns[header[c]] = f.key;
          break;
        }
      }
    }
    for (final need in ['tab', 'name', 'shift', 'camp']) {
      if (!idx.containsKey(need)) {
        issues.add(ImportIssue(IssueLevel.block, sheetName, headerAt + 1, 'Нет колонки «${fieldTitles[need]}»'));
      }
    }
    String at(List<String> r, String f) {
      final i = idx[f];
      return i == null || i >= r.length ? '' : r[i];
    }

    final seen = <String>{};
    for (var i = headerAt + 1; i < rows.length; i++) {
      final r = rows[i];
      if (r.every((c) => c.isEmpty)) continue;
      final line = i + 1;
      final tab = at(r, 'tab').replaceAll(RegExp(r'\s'), '');
      final row = RotationRow(
        line: line,
        tab: tab,
        name: at(r, 'name'),
        sex: at(r, 'sex').toUpperCase().startsWith('Ж') ? 'Ж' : 'М',
        dept: at(r, 'dept'),
        position: at(r, 'position'),
        shift: at(r, 'shift').toLowerCase().startsWith('н') ? 'Ночная' : 'Дневная',
        camp: at(r, 'camp').contains('2700') ? kCamp2700 : kPioneer,
        from: parseDate(at(r, 'from')),
        to: parseDate(at(r, 'to')),
        note: at(r, 'note'),
      );
      if (tab.isEmpty) {
        issues.add(ImportIssue(IssueLevel.block, sheetName, line, 'Пустой табельный номер (${row.name})'));
        continue;
      }
      if (!seen.add(tab)) {
        issues.add(ImportIssue(IssueLevel.block, sheetName, line, 'Повтор табельного номера $tab'));
        continue;
      }
      final known = directory[tab];
      if (known == null && !row.isNew && !isOut) {
        issues.add(ImportIssue(IssueLevel.warn, sheetName, line, '$tab ${row.name}: нет в справочнике сотрудников, будет заселён как новый'));
      }
      if (known != null && !known.isNew) {
        if (known.name != row.name) {
          issues.add(ImportIssue(IssueLevel.warn, sheetName, line, '$tab: ФИО в файле «${row.name}», в справочнике «${known.name}»'));
        }
        if (known.shift != row.shift) {
          issues.add(ImportIssue(IssueLevel.warn, sheetName, line, '$tab ${row.name}: смена в файле «${row.shift}», в справочнике «${known.shift}»'));
        }
        if (known.camp != row.camp) {
          issues.add(ImportIssue(IssueLevel.warn, sheetName, line, '$tab ${row.name}: лагерь в файле «${row.camp}», в справочнике «${known.camp}»'));
        }
      }
      if (!isOut && row.to == null) {
        issues.add(ImportIssue(IssueLevel.warn, sheetName, line, '$tab ${row.name}: нет даты выезда, поставим +15 дней'));
      }
      (isOut ? departures : arrivals).add(row);
    }
  }

  date ??= parseDate(fileName) ?? arrivals.firstOrNull?.from;
  if (date == null) {
    issues.add(const ImportIssue(IssueLevel.block, '—', 0, 'Не удалось определить дату пересменки'));
  }
  if (arrivals.isEmpty && departures.isEmpty) {
    issues.add(const ImportIssue(IssueLevel.block, '—', 0, 'В файле нет листов «Заезд» / «Выезд» со списками'));
  }
  return RotationList(
    fileName: fileName,
    date: date ?? DateTime(2000),
    arrivals: arrivals,
    departures: departures,
    columns: columns,
    issues: issues,
  );
}
