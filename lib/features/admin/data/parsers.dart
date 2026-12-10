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

final _dmy = RegExp(r'(?:^|[^\d])(\d{1,2})[./-](\d{1,2})[./-](\d{2,4})(?!\d)');
final _ymd = RegExp(r'(?:^|[^\d])(\d{4})[./-](\d{1,2})[./-](\d{1,2})(?!\d)');
final _dateCell = RegExp(r'^(?:\d{4}[./-]\d{1,2}[./-]\d{1,2}|\d{1,2}[./-]\d{1,2}[./-]\d{2,4})$');

DateTime? _calendarDate(int year, int month, int day) {
  if (year < 1 || year > 9999 || month < 1 || month > 12 ||
      day < 1 || day > 31) return null;
  final d = DateTime(year, month, day);
  return d.year == year && d.month == month && d.day == day ? d : null;
}

DateTime? parseDate(String? s) {
  if (s == null || s.trim().isEmpty) return null;
  final y = _ymd.firstMatch(s);
  if (y != null) {
    return _calendarDate(int.parse(y[1]!), int.parse(y[2]!), int.parse(y[3]!));
  }
  final m = _dmy.firstMatch(s);
  if (m == null) return null;
  var year = int.parse(m[3]!);
  if (m[3]!.length == 2) year += 2000;
  return _calendarDate(year, int.parse(m[2]!), int.parse(m[1]!));
}

DateTime? _parseDateCell(String value) =>
    _dateCell.hasMatch(value.trim()) ? parseDate(value.trim()) : null;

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

/// Same limit as the backend (parsing/altyn-backend, core.rotation):
/// a rotation list is a few hundred rows, a bigger file is not a rotation list.
const kMaxWorkbookBytes = 5000000;

String _dm(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}';

bool _isTabHeaderCell(String c) {
  final l = c.trim().toLowerCase();
  return l.contains('таб') || l == 'id' || l.startsWith('перс');
}

RotationList parseRotationXlsx(
  Uint8List bytes,
  String fileName, {
  required Map<String, Person> directory,
}) {
  if (bytes.length > kMaxWorkbookBytes) {
    return RotationList(
      fileName: fileName,
      date: parseDate(fileName) ?? DateTime(2000),
      arrivals: [],
      departures: [],
      columns: {},
      issues: [
        const ImportIssue(IssueLevel.block, '—', 0, 'Файл больше 5 МБ: это не список пересменки, проверьте, тот ли файл выбран', code: IssueCode.other),
      ],
    );
  }
  final book = readXlsx(bytes);
  final arrivals = <RotationRow>[];
  final departures = <RotationRow>[];
  final issues = <ImportIssue>[];
  final columns = <String, String>{};
  final held = <HeldRow>[];
  DateTime? date;
  final seenArrivals = <String>{};
  final seenDepartures = <String>{};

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
            'Не найдена строка заголовков с колонкой «Таб. №»', code: IssueCode.columns),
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
            'Нет колонки «${fieldTitles[need]}»', code: IssueCode.columns),
        );
      }
    }
    String at(List<String> r, String f) {
      final i = idx[f];
      return i == null || i >= r.length ? '' : r[i];
    }

    final seen = isOut ? seenDepartures : seenArrivals;
    for (var i = headerAt + 1; i < rows.length; i++) {
      final r = rows[i];
      if (r.every((c) => c.isEmpty)) continue;
      final line = i + 1;
      final tab = at(r, 'tab').replaceAll(RegExp(r'\s'), '');
      final row = RotationRow(
        line: line,
        sheet: sheetName,
        tab: tab,
        name: at(r, 'name'),
        sex: _sex(at(r, 'sex')),
        dept: at(r, 'dept'),
        position: at(r, 'position'),
        shift: _shift(at(r, 'shift')),
        camp: _camp(at(r, 'camp')),
        from: _parseDateCell(at(r, 'from')),
        to: _parseDateCell(at(r, 'to')),
        note: at(r, 'note'),
      );
      if (tab.isEmpty) {
        issues.add(
          ImportIssue(
            IssueLevel.block,
            sheetName,
            line,
            'Пустой табельный номер (${row.name})', code: IssueCode.tab),
        );
        held.add(HeldRow(row, isOut: isOut));
        continue;
      }
      if (!seen.add(tab)) {
        issues.add(
          ImportIssue(
            IssueLevel.block,
            sheetName,
            line,
            'Повтор табельного номера $tab', code: IssueCode.tab),
        );
        held.add(HeldRow(row, isOut: isOut));
        continue;
      }
      final from = row.from;
      final to = row.to;
      var invalidDate = false;
      for (final (value, field) in [(from, 'from'), (to, 'to')]) {
        final raw = at(r, field).trim();
        if (raw.isNotEmpty && value == null) {
          invalidDate = true;
          issues.add(ImportIssue(IssueLevel.block, sheetName, line,
              '$tab: «${fieldTitles[field]}» — недопустимая дата «$raw»',
              code: IssueCode.date, field: field));
        }
      }
      if (invalidDate) { held.add(HeldRow(row, isOut: isOut)); continue; }
      if (from != null && to != null && !from.isBefore(to)) {
        issues.add(
          ImportIssue(
            IssueLevel.block,
            sheetName,
            line,
            '$tab ${row.name}: дата выезда ${_dm(to)} не позже даты заезда ${_dm(from)}', code: IssueCode.interval),
        );
        held.add(HeldRow(row, isOut: isOut));
        continue;
      }
      final known = directory[tab];
      var invalidKnownField = false;
      if (!isOut) {
        for (final (v, f) in [
          (row.sex, 'sex'),
          (row.shift, 'shift'),
          (row.camp, 'camp'),
        ]) {
          if (v.isNotEmpty) continue;
          final raw = at(r, f).trim();
          final what = raw.isEmpty ? 'пусто' : 'непонятное значение «$raw»';
          if (known != null && raw.isNotEmpty) {
            invalidKnownField = true;
            issues.add(ImportIssue(IssueLevel.block, sheetName, line,
                '$tab ${row.name}: «${fieldTitles[f]}» — $what. Уточните в ОК', code: IssueCode.fields, field: f));
            continue;
          }
          issues.add(
            ImportIssue(
              IssueLevel.warn,
              sheetName,
              line,
              known != null
                  ? '$tab ${row.name}: «${fieldTitles[f]}» — $what, взяли из справочника'
                  : '$tab ${row.name}: «${fieldTitles[f]}» — $what. Человек попадёт в «Без места» до уточнения', code: IssueCode.fields),
          );
        }
      }
      if (invalidKnownField) { held.add(HeldRow(row, isOut: isOut)); continue; }
      if (known == null && !row.isNew && !isOut) {
        issues.add(
          ImportIssue(
            IssueLevel.warn,
            sheetName,
            line,
            '$tab ${row.name}: нет в справочнике сотрудников, будет заселён как новый', code: IssueCode.directory),
        );
      }
      if (known != null && !known.isNew) {
        if (row.name.isNotEmpty && known.name != row.name) {
          issues.add(
            ImportIssue(
              IssueLevel.warn,
              sheetName,
              line,
              '$tab: ФИО в файле «${row.name}», в справочнике «${known.name}»', code: IssueCode.directory),
          );
        }
        if (row.sex.isNotEmpty && known.sex != row.sex) {
          issues.add(
            ImportIssue(
              IssueLevel.warn,
              sheetName,
              line,
              '$tab ${row.name}: пол в файле «${row.sex}», в справочнике «${known.sex}»', code: IssueCode.directory),
          );
        }
        if (row.shift.isNotEmpty && known.shift != row.shift) {
          issues.add(
            ImportIssue(
              IssueLevel.warn,
              sheetName,
              line,
              '$tab ${row.name}: смена в файле «${row.shift}», в справочнике «${known.shift}»', code: IssueCode.directory),
          );
        }
        if (row.camp.isNotEmpty && known.camp != row.camp) {
          issues.add(
            ImportIssue(
              IssueLevel.warn,
              sheetName,
              line,
              '$tab ${row.name}: лагерь в файле «${row.camp}», в справочнике «${known.camp}»', code: IssueCode.directory),
          );
        }
      }
      if (!isOut && row.to == null) {
        issues.add(
          ImportIssue(
            IssueLevel.warn,
            sheetName,
            line,
            '$tab ${row.name}: нет даты выезда, поставим +15 дней', code: IssueCode.interval),
        );
      }
      (isOut ? departures : arrivals).add(row);
    }
  }

  // One rotation = one date, as in the backend: everyone on «Заезд» arrives
  // that day and everyone on «Выезд» leaves that day.
  final dataDate = _rotationDate(arrivals, departures, issues);
  if (dataDate != null) {
    if (date != null && date != dataDate) {
      issues.add(
        ImportIssue(
          IssueLevel.warn,
          '—',
          0,
          'В заголовке дата ${_dm(date)}, а в строках ${_dm(dataDate)}: считаем пересменку на ${_dm(dataDate)}', code: IssueCode.date),
      );
    }
    date = dataDate;
  }
  date ??= parseDate(fileName) ??
      arrivals.map((a) => a.from).whereType<DateTime>().firstOrNull ??
      departures.map((d) => d.to ?? d.from).whereType<DateTime>().firstOrNull ??
      held.map((h) => h.isOut ? h.row.to : h.row.from).whereType<DateTime>().firstOrNull;
  if (date == null) {
    issues.add(
      const ImportIssue(
        IssueLevel.block,
        '—',
        0,
        'Не удалось определить дату пересменки', code: IssueCode.date),
    );
  }
  if (date != null) {
    for (final row in arrivals) {
      if (row.to != null && !date.isBefore(row.to!)) {
        issues.add(ImportIssue(IssueLevel.block, row.sheet, row.line,
            '${row.tab}: дата выезда не позже даты пересменки', code: IssueCode.interval));
      }
    }
  }
  if (arrivals.isEmpty && departures.isEmpty && held.isEmpty) {
    issues.add(
      const ImportIssue(
        IssueLevel.block,
        '—',
        0,
        'В файле нет листов «Заезд» / «Выезд» со списками', code: IssueCode.columns),
    );
  }
  return RotationList(
    fileName: fileName,
    date: date ?? DateTime(2000),
    arrivals: arrivals,
    departures: departures,
    columns: columns,
    issues: issues,
    held: held,
  );
}

String _sex(String v) {
  final s = v.trim().toUpperCase();
  if (const ['Ж', 'ЖЕН', 'ЖЕН.', 'ЖЕНСКИЙ', 'ЖЕНЩИНА', 'F', 'W', 'FEMALE'].contains(s)) return 'Ж';
  if (const ['М', 'МУЖ', 'МУЖ.', 'МУЖСКОЙ', 'МУЖЧИНА', 'M', 'MALE'].contains(s)) return 'М';
  return '';
}

String _shift(String v) {
  final s = v.trim().toLowerCase();
  if (const ['н', 'н.', 'ночь', 'ночная', 'ночная смена', 'night', '2'].contains(s)) return 'Ночная';
  if (const ['д', 'д.', 'день', 'дневная', 'дневная смена', 'day', '1'].contains(s)) return 'Дневная';
  return '';
}

String _camp(String v) {
  final s = v.trim().toLowerCase();
  if (const ['2700', 'лагерь 2700', 'лагерь 2700 (2700 м)', 'рудник', '2700 м'].contains(s)) return kCamp2700;
  if (const ['1800', 'лагерь 1800', '1800 м', 'пионерский', 'пионер', 'пионерский лагерь',
    'лагерь пионерский', 'пионерский лагерь (1800 м)', 'пионерский (1800 м)', 'пионерский (1800)', 'пионерский лагерь (1800)'].contains(s)) return kPioneer;
  return '';
}

/// The date most rows agree on. Rows with another date are blocking issues.
DateTime? _rotationDate(
  List<RotationRow> arrivals,
  List<RotationRow> departures,
  List<ImportIssue> issues,
) {
  final dated = <(RotationRow, DateTime, bool)>[
    for (final a in arrivals)
      if (a.from != null) (a, a.from!, false),
    for (final d in departures)
      if (d.to != null) (d, d.to!, true),
  ];
  if (dated.isEmpty) return null;
  final count = <DateTime, int>{};
  for (final (_, d, _) in dated) {
    count[d] = (count[d] ?? 0) + 1;
  }
  final main = count.entries.reduce((a, b) => b.value > a.value ? b : a).key;
  for (final (r, d, out) in dated) {
    if (d == main) continue;
    issues.add(
      ImportIssue(
        IssueLevel.block,
        r.sheet.isEmpty ? (out ? 'Выезд' : 'Заезд') : r.sheet,
        r.line,
        '${r.tab} ${r.name}: дата ${out ? 'выезда' : 'заезда'} ${_dm(d)}, а у остальных ${_dm(main)}. '
            'В одном файле только одна пересменка', code: IssueCode.date),
    );
  }
  return main;
}
