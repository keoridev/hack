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
  final zip = ZipDecoder().decodeBytes(bytes);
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

  final out = <String, List<List<String>>>{};
  var sheetIndex = 0;
  for (final sh in _desc(doc('xl/workbook.xml'), 'sheet')) {
    sheetIndex++;
    final rid = sh.attributes
        .where((a) => a.name.local == 'id')
        .map((a) => a.value)
        .firstOrNull;
    var target = (rid == null ? null : rels[rid]) ??
        'worksheets/sheet$sheetIndex.xml';
    if (target.startsWith('/')) target = target.substring(1);
    if (!target.startsWith('xl/')) target = 'xl/$target';

    final rows = <List<String>>[];
    for (final row in _desc(doc(target), 'row')) {
      final rIdx =
          (int.tryParse(row.getAttribute('r') ?? '') ?? rows.length + 1) - 1;
      while (rows.length < rIdx) {
        rows.add([]);
      }
      final cells = <String>[];
      for (final c in _children(row, 'c')) {
        final ref = c.getAttribute('r') ?? '';
        final col = ref.isEmpty ? cells.length : _colIndex(ref);
        while (cells.length < col) {
          cells.add('');
        }
        final t = c.getAttribute('t');
        final v = _children(c, 'v').firstOrNull?.innerText ?? '';
        String text;
        if (t == 's') {
          final idx = int.tryParse(v);
          text = (idx != null && idx >= 0 && idx < shared.length)
              ? shared[idx]
              : v;
        } else if (t == 'inlineStr') {
          text = _desc(c, 't').map((e) => e.innerText).join();
        } else if (t == 'str' || t == 'b' || t == 'e') {
          text = v;
        } else {
          final n = num.tryParse(v);
          final st = int.tryParse(c.getAttribute('s') ?? '') ?? 0;
          if (n != null && isDateStyle(st)) {
            final d = DateTime(1899, 12, 30).add(Duration(days: n.floor()));
            text =
                '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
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
    out[sh.getAttribute('name') ?? 'Лист$sheetIndex'] = rows;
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
