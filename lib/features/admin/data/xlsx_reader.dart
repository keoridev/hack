import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// Minimal .xlsx reader: sheet name → rows of cell strings.
/// Handles shared strings, inline strings, numbers and Excel serial dates
/// in date-formatted cells. Enough for HR lists; no formulas evaluation.
Map<String, List<List<String>>> readXlsx(Uint8List bytes) {
  final zip = ZipDecoder().decodeBytes(bytes);
  String? file(String path) {
    final f = zip.findFile(path);
    return f == null ? null : utf8.decode(f.content as List<int>);
  }

  XmlDocument doc(String path) => XmlDocument.parse(file(path) ?? '<x/>');

  final shared = [
    for (final si in doc('xl/sharedStrings.xml').findAllElements('si'))
      si.findAllElements('t').map((t) => t.innerText).join(),
  ];

  // Date-formatted styles (built-in ids 14–22 or custom formats with d/m/y).
  final styles = doc('xl/styles.xml');
  final customDate = <int>{
    for (final nf in styles.findAllElements('numFmt'))
      if (RegExp('[dmy]', caseSensitive: false).hasMatch(nf.getAttribute('formatCode') ?? '') &&
          !(nf.getAttribute('formatCode') ?? '').contains('h'))
        int.parse(nf.getAttribute('numFmtId')!),
  };
  final xfs = styles.findAllElements('cellXfs').firstOrNull?.findElements('xf').toList() ?? const [];
  bool isDateStyle(int s) {
    if (s >= xfs.length) return false;
    final id = int.tryParse(xfs[s].getAttribute('numFmtId') ?? '') ?? 0;
    return (id >= 14 && id <= 22) || customDate.contains(id);
  }

  final rels = {
    for (final r in doc('xl/_rels/workbook.xml.rels').findAllElements('Relationship'))
      r.getAttribute('Id')!: r.getAttribute('Target')!,
  };
  final out = <String, List<List<String>>>{};
  for (final sh in doc('xl/workbook.xml').findAllElements('sheet')) {
    final rid = sh.attributes.firstWhere((a) => a.name.local == 'id').value;
    var target = rels[rid] ?? '';
    target = target.startsWith('/') ? target.substring(1) : 'xl/$target';
    final rows = <List<String>>[];
    for (final row in doc(target).findAllElements('row')) {
      final rIdx = (int.tryParse(row.getAttribute('r') ?? '') ?? rows.length + 1) - 1;
      while (rows.length < rIdx) {
        rows.add([]);
      }
      final cells = <String>[];
      for (final c in row.findElements('c')) {
        final ref = c.getAttribute('r') ?? '';
        final col = _colIndex(ref);
        while (cells.length < col) {
          cells.add('');
        }
        final t = c.getAttribute('t');
        final v = c.findElements('v').firstOrNull?.innerText ?? '';
        String text;
        if (t == 's') {
          text = shared[int.parse(v)];
        } else if (t == 'inlineStr') {
          text = c.findAllElements('t').map((e) => e.innerText).join();
        } else if (t == 'str' || t == 'b' || t == 'e') {
          text = v;
        } else {
          final n = num.tryParse(v);
          final st = int.tryParse(c.getAttribute('s') ?? '') ?? 0;
          if (n != null && isDateStyle(st)) {
            final d = DateTime(1899, 12, 30).add(Duration(days: n.floor()));
            text = '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
          } else if (n != null && n == n.roundToDouble()) {
            text = '${n.toInt()}';
          } else {
            text = v;
          }
        }
        cells.add(text.trim());
      }
      rows.add(cells);
    }
    out[sh.getAttribute('name') ?? 'Лист'] = rows;
  }
  return out;
}

int _colIndex(String ref) {
  var n = 0;
  for (final ch in ref.codeUnits) {
    if (ch < 65 || ch > 90) break;
    n = n * 26 + (ch - 64);
  }
  return n == 0 ? 0 : n - 1;
}
