import 'dart:typed_data';

import 'package:app_base/features/admin/data/xlsx_reader.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';

List<Map<String, String>> parseCsv(String text) {
  final lines = text
      .replaceFirst('\uFEFF', '')
      .split('\n')
      .map((l) => l.trimRight())
      .where((l) => l.isNotEmpty)
      .toList();
  if (lines.isEmpty) return [];
  final head = lines.first.split(';').map((h) => h.trim()).toList();
  return [
    for (final l in lines.skip(1))
      {
        for (final (i, v) in l.split(';').indexed)
          if (i < head.length) head[i]: v.trim(),
      },
  ];
}

final _dmy = RegExp(r'(\d{1,2})[./-](\d{1,2})[./-](\d{2,4})');
final _ymd = RegExp(r'(\d{4})[./-](\d{1,2})[./-](\d{1,2})');

DateTime? parseDate(String? s) {
  if (s == null || s.isEmpty) return null;
  final y = _ymd.firstMatch(s);
  if (y != null) {
    final year = int.parse(y[1]!);
    final month = int.parse(y[2]!);
    final day = int.parse(y[3]!);
    if (month >= 1 && month <= 12 && day >= 1 && day <= 31) {
      return DateTime(year, month, day);
    }
  }
  final m = _dmy.firstMatch(s);
  if (m != null) {
    final day = int.parse(m[1]!);
    final month = int.parse(m[2]!);
    var year = int.parse(m[3]!);
    if (year < 100) year += 2000;
    if (month >= 1 && month <= 12 && day >= 1 && day <= 31) {
      return DateTime(year, month, day);
    }
  }
  return null;
}

const _fields = <String, List<String>>{
  'tab': ['таб', 'перс', 'id сотруд'],
  'name': ['фио', 'ф.и.о', 'сотрудник', 'работник', 'фамил'],
  'sex': ['пол', 'гендер', 'м/ж'],
  'dept': ['подразд', 'отдел', 'служба', 'цех', 'участок'],
  'position': ['должн', 'профес', 'специальн'],
  'shift': ['смен', 'график'],
  'camp': ['лагер', 'объект прожив', 'посёл', 'посел', 'место работ'],
  'from': ['заезд', 'начал', 'прибыт'],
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

bool _isTabHeaderCell(String c) {
  final l = c.trim().toLowerCase();
  return l.contains('таб') || l == 'id' || l.startsWith('перс');
}

RotationList parseRotationXlsx(
  Uint8List bytes,
  String fileName, {
  required Map<String, Person> directory,
}) {
  final book = readXlsx(bytes);
  final arrivals = <RotationRow>[];
  final departures = <RotationRow>[];
  final issues = <ImportIssue>[];
  final columns = <String, String>{};
  DateTime? date;

  final hasNamedSheets = book.keys.any((name) {
    final l = name.toLowerCase();
    return l.contains('выезд') ||
        l.contains('убыт') ||
        l.contains('заезд') ||
        l.contains('прибыт');
  });

  for (final entry in book.entries) {
    final sheetName = entry.key;
    final lower = sheetName.toLowerCase();
    final isOut = lower.contains('выезд') || lower.contains('убыт');
    final isIn = lower.contains('заезд') ||
        lower.contains('прибыт') ||
        (!hasNamedSheets && !isOut);
    if (!isIn && !isOut) continue;
    final rows = entry.value;

    var headerAt = -1;
    for (var i = 0; i < rows.length && i < 20; i++) {
      date ??= parseDate(rows[i].join(' '));
      if (rows[i].any(_isTabHeaderCell)) {
        headerAt = i;
        break;
      }
    }
    if (headerAt < 0) {
      if (hasNamedSheets) {
        issues.add(
          ImportIssue(
            IssueLevel.block,
            sheetName,
            0,
            'Не найдена строка заголовков с колонкой «Таб. №»',
          ),
        );
      }
      continue;
    }
    final header = rows[headerAt];
    final idx = <String, int>{};
    for (var c = 0; c < header.length; c++) {
      final h = header[c].trim().toLowerCase();
      if (h.isEmpty) continue;
      if (!idx.containsKey('tab') && _isTabHeaderCell(h)) {
        idx['tab'] = c;
        columns[header[c]] = 'tab';
        continue;
      }
      for (final f in _fields.entries) {
        if (idx.containsKey(f.key)) continue;
        if (f.value.any(h.contains)) {
          idx[f.key] = c;
          columns[header[c]] = f.key;
          break;
        }
      }
    }
    final requiredCols =
        isOut ? const ['tab'] : const ['tab', 'name', 'shift', 'camp'];
    for (final need in requiredCols) {
      if (!idx.containsKey(need)) {
        issues.add(
          ImportIssue(
            IssueLevel.block,
            sheetName,
            headerAt + 1,
            'Нет колонки «${fieldTitles[need]}»',
          ),
        );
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
        issues.add(
          ImportIssue(
            IssueLevel.block,
            sheetName,
            line,
            'Пустой табельный номер (${row.name})',
          ),
        );
        continue;
      }
      if (!seen.add(tab)) {
        issues.add(
          ImportIssue(
            IssueLevel.block,
            sheetName,
            line,
            'Повтор табельного номера $tab',
          ),
        );
        continue;
      }
      final known = directory[tab];
      if (!isOut) {
        for (final (v, f) in [
          (row.sex, 'sex'),
          (row.shift, 'shift'),
          (row.camp, 'camp'),
        ]) {
          if (v.isNotEmpty) continue;
          final raw = at(r, f);
          final what = raw.isEmpty ? 'пусто' : 'непонятное значение «$raw»';
          issues.add(
            ImportIssue(
              IssueLevel.warn,
              sheetName,
              line,
              known != null
                  ? '$tab ${row.name}: «${fieldTitles[f]}» — $what, взяли из справочника'
                  : '$tab ${row.name}: «${fieldTitles[f]}» — $what. Человек попадёт в «Без места» до уточнения',
            ),
          );
        }
      }
      if (known == null && !row.isNew && !isOut) {
        issues.add(
          ImportIssue(
            IssueLevel.warn,
            sheetName,
            line,
            '$tab ${row.name}: нет в справочнике сотрудников, будет заселён как новый',
          ),
        );
      }
      if (known != null && !known.isNew) {
        if (row.name.isNotEmpty && known.name != row.name) {
          issues.add(
            ImportIssue(
              IssueLevel.warn,
              sheetName,
              line,
              '$tab: ФИО в файле «${row.name}», в справочнике «${known.name}»',
            ),
          );
        }
        if (row.shift.isNotEmpty && known.shift != row.shift) {
          issues.add(
            ImportIssue(
              IssueLevel.warn,
              sheetName,
              line,
              '$tab ${row.name}: смена в файле «${row.shift}», в справочнике «${known.shift}»',
            ),
          );
        }
        if (row.camp.isNotEmpty && known.camp != row.camp) {
          issues.add(
            ImportIssue(
              IssueLevel.warn,
              sheetName,
              line,
              '$tab ${row.name}: лагерь в файле «${row.camp}», в справочнике «${known.camp}»',
            ),
          );
        }
      }
      if (!isOut && row.to == null) {
        issues.add(
          ImportIssue(
            IssueLevel.warn,
            sheetName,
            line,
            '$tab ${row.name}: нет даты выезда, поставим +15 дней',
          ),
        );
      }
      (isOut ? departures : arrivals).add(row);
    }
  }

  date ??= parseDate(fileName) ??
      arrivals.map((a) => a.from).whereType<DateTime>().firstOrNull ??
      departures.map((d) => d.to ?? d.from).whereType<DateTime>().firstOrNull;
  if (date == null) {
    issues.add(
      const ImportIssue(
        IssueLevel.block,
        '—',
        0,
        'Не удалось определить дату пересменки',
      ),
    );
  }
  if (arrivals.isEmpty && departures.isEmpty) {
    issues.add(
      const ImportIssue(
        IssueLevel.block,
        '—',
        0,
        'В файле нет листов «Заезд» / «Выезд» со списками',
      ),
    );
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
  if (s.startsWith('Ж') || s == 'F' || s == 'W') return 'Ж';
  if (s.startsWith('М') || s == 'M') return 'М';
  return '';
}

String _shift(String v) {
  final s = v.trim().toLowerCase();
  if (s.startsWith('н') || s == 'night' || s == '2') return 'Ночная';
  if (s.startsWith('д') || s == 'day' || s == '1') return 'Дневная';
  return '';
}

String _camp(String v) {
  final s = v.trim().toLowerCase();
  if (s.contains('2700') || s == 'рудник') return kCamp2700;
  if (s.contains('пионер') || s.contains('1800')) return kPioneer;
  return '';
}
