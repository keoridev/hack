import 'dart:convert';
import 'dart:typed_data';

import 'package:app_base/features/admin/data/parsers.dart';
import 'package:app_base/features/admin/data/xlsx_reader.dart';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

const spreadsheet = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
const packageRels = 'http://schemas.openxmlformats.org/package/2006/relationships';
const officeRels = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';

// Construct equivalent OOXML documents using either a default namespace or
// explicit prefixes. Relationship targets deliberately do not follow sheet order.
Uint8List workbook({required bool prefixed}) {
  final archive = Archive();
  void add(String path, String xml) {
    final bytes = utf8.encode(xml);
    archive.addFile(ArchiveFile(path, bytes.length, bytes));
  }
  String q(String local) => prefixed ? 'x:$local' : local;
  String r(String local) => prefixed ? 'p:$local' : local;
  final ns = prefixed ? 'xmlns:x="$spreadsheet"' : 'xmlns="$spreadsheet"';
  final relNs = prefixed ? 'xmlns:p="$packageRels"' : 'xmlns="$packageRels"';
  String tag(String name, String body, [String attrs = '']) =>
      '<${q(name)}$attrs>$body</${q(name)}>';
  String cell(String ref, String value) =>
      tag('c', tag('is', tag('t', value)), ' r="$ref" t="inlineStr"');
  String row(int n, List<String> values) => tag(
    'row',
    [for (var i = 0; i < values.length; i++) cell('${String.fromCharCode(65 + i)}$n', values[i])].join(),
    ' r="$n"',
  );
  const columns = ['Таб. №', 'ФИО', 'Пол', 'Подразделение', 'Должность', 'Смена',
    'Лагерь', 'Дата заезда', 'Дата выезда', 'Примечание'];
  add('xl/workbook.xml', tag('workbook', tag('sheets',
    '<${q('sheet')} name="Заезд" sheetId="1" r:id="rId1"/>'
    '<${q('sheet')} name="Выезд" sheetId="2" r:id="rId2"/>'),
    ' $ns xmlns:r="$officeRels"'));
  add('xl/_rels/workbook.xml.rels',
    '<${r('Relationships')} $relNs>'
    '<${r('Relationship')} Id="rId1" Type="$officeRels/worksheet" Target="worksheets/sheet2.xml"/>'
    '<${r('Relationship')} Id="rId2" Type="$officeRels/worksheet" Target="/xl/worksheets/sheet1.xml"/>'
    '</${r('Relationships')}>');
  add('xl/sharedStrings.xml', tag('sst', tag('si', tag('t', '900001')), ' $ns'));
  add('xl/styles.xml', tag('styleSheet',
    tag('cellXfs', '<${q('xf')} numFmtId="0"/><${q('xf')} numFmtId="14"/>', ' count="2"'), ' $ns'));
  final arrival = tag('row',
    tag('c', tag('v', '0'), ' r="A2" t="s"') +
    cell('B2', 'Тестовый сотрудник') +
    cell('C2', 'М') + cell('D2', 'ЗИФ') + cell('E2', 'Слесарь') +
    cell('F2', 'Дневная') + cell('G2', 'Пионерский лагерь') +
    tag('c', tag('v', '46368'), ' r="H2" s="1"') +
    cell('I2', '27.12.2026') + cell('J2', 'Новый сотрудник'), ' r="2"');
  add('xl/worksheets/sheet2.xml',
    tag('worksheet', tag('sheetData', row(1, columns) + arrival), ' $ns'));
  add('xl/worksheets/sheet1.xml',
    tag('worksheet', tag('sheetData', row(1, columns)), ' $ns'));
  add('[Content_Types].xml', '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
    '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
    '<Default Extension="xml" ContentType="application/xml"/>'
    '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
    '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
    '<Override PartName="/xl/worksheets/sheet2.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
    '<Override PartName="/xl/sharedStrings.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sharedStrings+xml"/>'
    '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
    '</Types>');
  add('_rels/.rels', '<Relationships xmlns="$packageRels">'
    '<Relationship Id="rId1" Type="$officeRels/officeDocument" Target="xl/workbook.xml"/>'
    '</Relationships>');
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

void main() {
  for (final prefixed in [false, true]) {
    final variant = prefixed ? 'prefixed' : 'default namespace';
    test('reads $variant OOXML, relationships, shared strings and date cells', () {
      final sheets = readXlsx(workbook(prefixed: prefixed));
      expect(sheets.keys, unorderedEquals(['Заезд', 'Выезд']));
      expect(sheets['Заезд']!.length, 2);
      expect(sheets['Выезд']!.length, 1);
      expect(sheets['Заезд']![1][0], '900001');
      expect(sheets['Заезд']![1][7], '12.12.2026');
    });
    test('imports valid rotation with $variant OOXML', () {
      final parsed = parseRotationXlsx(workbook(prefixed: prefixed), 'rotation.xlsx', directory: {});
      expect(parsed.blocked, isFalse);
      expect(parsed.date, DateTime(2026, 12, 12));
      expect(parsed.arrivals.map((r) => r.tab), ['900001']);
      expect(parsed.arrivals.single.shift, 'Дневная');
      expect(parsed.arrivals.single.to, DateTime(2026, 12, 27));
      expect(parsed.departures, isEmpty);
    });
  }
}
