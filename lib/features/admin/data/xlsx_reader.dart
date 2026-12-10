import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

const _spreadsheetNs =
    'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
const _relationshipsNs =
    'http://schemas.openxmlformats.org/package/2006/relationships';

// Legacy unqualified fixtures are still accepted, but unrelated namespaces
// must never be mistaken for worksheet data. Preserve XML document order.
Iterable<XmlElement> _matching(
  Iterable<XmlElement> elements,
  String local,
  String namespace,
) =>
    elements.where((e) =>
        e.name.local == local &&
        (e.namespaceUri == namespace || e.namespaceUri == null));

Iterable<XmlElement> _desc(XmlNode node, String local,
        [String namespace = _spreadsheetNs]) =>
    _matching(node.descendantElements, local, namespace);

Iterable<XmlElement> _children(XmlNode node, String local) =>
    _matching(node.childElements, local, _spreadsheetNs);

Map<String, List<List<String>>> readXlsx(Uint8List bytes) {
  // Rotation lists are small. Reject absurd workbook dimensions before
  // expanding sparse rows or parsing their XML. Limits are domain limits,
  // not a claim of protection against every malformed ZIP implementation.
  if (bytes.length > 5000000) throw const FormatException('Excel больше 5 МБ');
  final zip = ZipDecoder().decodeBytes(bytes);
  if (zip.files.length > 1000) throw const FormatException('Слишком много частей XLSX');
  var unpacked = 0;
  for (final entry in zip.files) {
    unpacked += entry.size;
    if (entry.size < 0 || unpacked > 32 * 1024 * 1024) {
      throw const FormatException('Распакованный XLSX превышает 32 МБ');
    }
  }
  String? file(String path) {
    final normalized = path.startsWith('/') ? path.substring(1) : path;
    final f = zip.findFile(normalized);
    return f == null ? null : utf8.decode(f.content as List<int>);
  }

  XmlDocument doc(String path) => XmlDocument.parse(file(path) ?? '<x/>');

  final shared = [
    for (final si in _desc(doc('xl/sharedStrings.xml'), 'si'))
      _desc(si, 't').map((t) => t.innerText).join(),
  ];

  final styles = doc('xl/styles.xml');
  final customDate = <int>{
    for (final nf in _desc(styles, 'numFmt'))
      if (_isDateFormatCode(nf.getAttribute('formatCode') ?? ''))
        int.tryParse(nf.getAttribute('numFmtId') ?? '') ?? -1,
  }..remove(-1);

  final cellXfs = _desc(styles, 'cellXfs').firstOrNull;
  final xfs = cellXfs == null
      ? const <XmlElement>[]
      : _children(cellXfs, 'xf').toList();

  bool isDateStyle(int s) {
    if (s < 0 || s >= xfs.length) return false;
    final id = int.tryParse(xfs[s].getAttribute('numFmtId') ?? '') ?? 0;
    return (id >= 14 && id <= 17) || id == 22 || customDate.contains(id);
  }

  final rels = {
    for (final r
        in _desc(doc('xl/_rels/workbook.xml.rels'), 'Relationship', _relationshipsNs))
      if (r.getAttribute('Id') != null && r.getAttribute('Target') != null)
        r.getAttribute('Id')!: r.getAttribute('Target')!,
  };

  final workbook = doc('xl/workbook.xml');
  final date1904Value = _desc(workbook, 'workbookPr').firstOrNull?.getAttribute('date1904');
  final date1904 = date1904Value == '1' || date1904Value == 'true';
  final out = <String, List<List<String>>>{};
  var sheetIndex = 0;
  var cellsRead = 0;
  for (final sh in _desc(workbook, 'sheet')) {
    sheetIndex++;
    if (sheetIndex > 100) throw const FormatException('Слишком много листов XLSX');
    final rid = sh.attributes
        .where((a) => a.name.local == 'id')
        .map((a) => a.value)
        .firstOrNull;
    var target = (rid == null ? null : rels[rid]) ??
        'worksheets/sheet$sheetIndex.xml';
    if (target.startsWith('/')) target = target.substring(1);
    if (!target.startsWith('xl/')) target = 'xl/$target';

    final rows = <List<String>>[];
    if (zip.findFile(target) == null) throw FormatException('Не найден лист $target');
    for (final row in _desc(doc(target), 'row')) {
      final rIdx =
          (int.tryParse(row.getAttribute('r') ?? '') ?? rows.length + 1) - 1;
      if (rIdx < rows.length || rIdx >= 10000) {
        throw const FormatException('Недопустимый номер строки XLSX (лимит 10000 на лист)');
      }
      while (rows.length < rIdx) {
        rows.add([]);
      }
      final cells = <String>[];
      final seenCols = <int>{};
      for (final c in _children(row, 'c')) {
        if (++cellsRead > 250000) throw const FormatException('Слишком много ячеек XLSX');
        if (_children(c, 'f').isNotEmpty) {
          throw const FormatException('Excel содержит формулы: сохраните значения без формул');
        }
        final ref = c.getAttribute('r') ?? '';
        final col = ref.isEmpty ? cells.length : _colIndex(ref);
        if (col < 0 || col >= 256 || !seenCols.add(col)) {
          throw const FormatException('Недопустимый или повторный столбец XLSX (лимит 256)');
        }
        while (cells.length <= col) { cells.add(''); }
        final t = c.getAttribute('t');
        final v = _children(c, 'v').firstOrNull?.innerText ?? '';
        String text;
        if (t == 's') {
          final idx = int.tryParse(v);
          if (idx == null || idx < 0 || idx >= shared.length) {
            throw const FormatException('Некорректная ссылка на строку XLSX');
          }
          text = shared[idx];
        } else if (t == 'inlineStr') {
          text = _desc(c, 't').map((e) => e.innerText).join();
        } else if (t == 'e') {
          throw FormatException('Ошибка значения Excel: $v');
        } else if (t == 'str' || t == 'b' || t == 'd') {
          text = v;
        } else {
          final n = num.tryParse(v);
          final st = int.tryParse(c.getAttribute('s') ?? '') ?? 0;
          if (n != null && isDateStyle(st)) {
            if (!n.isFinite || n < 0 || n > 2958465 || (!date1904 && n.floor() == 60)) {
              throw const FormatException('Недопустимая серийная дата Excel');
            }
            final base = date1904 ? DateTime.utc(1904, 1, 1)
                : DateTime.utc(1899, 12, n.floor() < 60 ? 31 : 30);
            final d = base.add(Duration(days: n.floor()));
            if (d.year > 9999) throw const FormatException('Дата Excel вне диапазона');
            text =
                '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
          } else if (n != null && n.isFinite && n == n.roundToDouble()) {
            text = '${n.toInt()}';
          } else {
            text = v;
          }
        }
        cells[col] = text.trim();
      }
      rows.add(cells);
    }
    final name = sh.getAttribute('name') ?? 'Лист$sheetIndex';
    if (out.containsKey(name)) throw const FormatException('Повтор имени листа XLSX');
    out[name] = rows;
  }
  return out;
}

bool _isDateFormatCode(String raw) {
  final cleaned = raw
      .replaceAll(RegExp(r'\[[^\]]*\]'), '')
      .replaceAll(RegExp(r'"[^"]*"'), '')
      .toLowerCase();
  return cleaned.contains('d') &&
      (cleaned.contains('m') || cleaned.contains('y'));
}

int _colIndex(String ref) {
  var n = 0;
  for (final ch in ref.codeUnits) {
    if (ch < 65 || ch > 90) break;
    n = n * 26 + (ch - 64);
  }
  return n == 0 ? 0 : n - 1;
}
