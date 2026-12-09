import 'dart:typed_data';

import 'package:app_base/features/admin/data/xlsx_reader.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';

List<Map<String, String>> parseCsv(String text) {
  final lines = text.replaceFirst('﻿', '').split('\n').map((l) => l.trimRight()).where((l) => l.isNotEmpty).toList();
  if (lines.isEmpty) return [];
  final head = lines.first.split(';').map((h) => h.trim()).toList();
  return [
    for (final l in lines.skip(1))
      {for (final (i, v) in l.split(';').indexed) if (i < head.length) head[i]: v.trim()},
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
        sex: _sex(at(r, 'sex')),
        dept: at(r, 'dept'),
        position: at(r, 'position'),
        shift: _shift(at(r, 'shift')),
        camp: _camp(at(r, 'camp')),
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
      for (final (v, f) in [(row.sex, 'sex'), (row.shift, 'shift'), (row.camp, 'camp')]) {
        if (v.isNotEmpty) continue;
        final raw = at(r, f);
        final what = raw.isEmpty ? 'пусто' : 'непонятное значение «$raw»';
        issues.add(ImportIssue(
          IssueLevel.warn,
          sheetName,
          line,
          known != null
              ? '$tab ${row.name}: «${fieldTitles[f]}» — $what, взяли из справочника'
              : '$tab ${row.name}: «${fieldTitles[f]}» — $what. Человек попадёт в «Без места» до уточнения',
        ));
      }
      if (known == null && !row.isNew && !isOut) {
        issues.add(ImportIssue(IssueLevel.warn, sheetName, line, '$tab ${row.name}: нет в справочнике сотрудников, будет заселён как новый'));
      }
      if (known != null && !known.isNew) {
        if (known.name != row.name) {
          issues.add(ImportIssue(IssueLevel.warn, sheetName, line, '$tab: ФИО в файле «${row.name}», в справочнике «${known.name}»'));
        }
        if (row.shift.isNotEmpty && known.shift != row.shift) {
          issues.add(ImportIssue(IssueLevel.warn, sheetName, line, '$tab ${row.name}: смена в файле «${row.shift}», в справочнике «${known.shift}»'));
        }
        if (row.camp.isNotEmpty && known.camp != row.camp) {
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

String _sex(String v) {
  final s = v.trim().toUpperCase();
  if (s.startsWith('Ж')) return 'Ж';
  if (s.startsWith('М')) return 'М';
  return '';
}

String _shift(String v) {
  final s = v.trim().toLowerCase();
  if (s.startsWith('н')) return 'Ночная';
  if (s.startsWith('д')) return 'Дневная';
  return '';
}

String _camp(String v) {
  final s = v.toLowerCase();
  if (s.contains('2700')) return kCamp2700;
  if (s.contains('пионер')) return kPioneer;
  return '';
}
