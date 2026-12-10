import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:app_base/features/admin/data/parsers.dart';
import 'package:app_base/features/admin/domain/allocator.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

/// Synthetic camp: П1 ИТР, П2 workers, П3 floor 1 men + floor 2 women, П4 guests,
/// Л1 / Л2 in camp 2700. Two-bed rooms unless said otherwise.
CampModel camp({int roomsPerCorpus = 20, int beds = 2, Map<String, Person> people = const {}}) {
  final rooms = <Room>[];
  final bedList = <Bed>[];
  void corpus(String camp, String c, int floor, {bool female = false, int n = 0}) {
    for (var i = 1; i <= (n == 0 ? roomsPerCorpus : n); i++) {
      final id = '$c-$floor${i.toString().padLeft(2, '0')}';
      rooms.add(Room(id: id, corpus: c, camp: camp, floor: floor, places: beds, female: female, repair: false));
      for (var b = 1; b <= beds; b++) {
        bedList.add(Bed(id: '$id-$b', roomId: id));
      }
    }
  }

  corpus(kPioneer, 'П1', 1);
  corpus(kPioneer, 'П2', 1);
  corpus(kPioneer, 'П3', 1);
  corpus(kPioneer, 'П3', 2, female: true);
  corpus(kPioneer, 'П4', 1);
  corpus(kCamp2700, 'Л1', 1);
  corpus(kCamp2700, 'Л2', 1);
  return CampModel(rooms: rooms, beds: bedList, people: Map.of(people));
}

RotationRow row(String tab, {String sex = 'М', String shift = 'Дневная', String camp = kPioneer, String dept = 'ЗИФ', String pos = 'Слесарь'}) =>
    RotationRow(
      line: 1, tab: tab, name: 'Сотрудник $tab', sex: sex, dept: dept, position: pos,
      shift: shift, camp: camp, from: DateTime(2027, 1, 1), to: DateTime(2027, 1, 16), note: 'Новый сотрудник',
    );

RotationList listOf(List<RotationRow> arrivals, {List<RotationRow> departures = const []}) => RotationList(
      fileName: 'test.xlsx', date: DateTime(2027, 1, 1), arrivals: arrivals, departures: departures, columns: const {});

void expectRulesHold(Allocator a, AllocationResult r, int arrivals) {
  final v = Allocator(a.m, r.stays, extra: r.newPeople).audit();
  expect(v.map((x) => 'правило ${x.rule}: ${x.text}'), isEmpty);
  expect(r.returned.length + r.placed.length + r.noPlace.length, arrivals, reason: 'каждый приехавший учтён');
  for (final n in r.noPlace) {
    expect(n.reason, isNotEmpty);
  }
}

void main() {
  test('1000 random arrivals: rules 1–6 hold, < 50 ms', () {
    final rnd = Random(42);
    final m = camp(roomsPerCorpus: 70, beds: 4); // 7 zones × 70 × 4 = 1960 beds
    const depts = ['ЗИФ', 'Энергетика и ГЭС', 'Транспорт', 'Рудник', 'Хозслужба', 'Медслужба'];
    final rows = [
      for (var i = 0; i < 1000; i++)
        row('${5000 + i}',
            sex: rnd.nextInt(6) == 0 ? 'Ж' : 'М',
            shift: rnd.nextBool() ? 'Дневная' : 'Ночная',
            camp: rnd.nextInt(3) == 0 ? kCamp2700 : kPioneer,
            dept: depts[rnd.nextInt(depts.length)],
            pos: rnd.nextInt(5) == 0 ? 'Инженер' : 'Слесарь'),
    ];
    // warm up the JIT, then best of 5 (tests run in parallel and share the CPU)
    late Allocator a;
    late AllocationResult r;
    var best = 1 << 30;
    for (var i = 0; i < 8; i++) {
      final sw = Stopwatch()..start();
      a = Allocator(m, {});
      r = a.run(listOf(rows));
      sw.stop();
      if (i >= 3 && sw.elapsedMilliseconds < best) best = sw.elapsedMilliseconds;
    }
    final sw = (elapsedMilliseconds: best);
    // ignore: avoid_print
    print('1000 человек: ${sw.elapsedMilliseconds} мс, заселено ${r.placed.length}, без места ${r.noPlace.length}');
    expect(sw.elapsedMilliseconds, lessThan(50));
    expectRulesHold(a, r, 1000);
    // Women working in 2700 have no women's floor there → no bed, with a reason.
    for (final n in r.noPlace.where((n) => n.person.female && n.person.camp == kCamp2700)) {
      expect(n.reason, contains('нет женского этажа'));
    }
  });

  test('odd number in one shift: no mixing, packs rooms first', () {
    final m = camp(roomsPerCorpus: 3, beds: 2);
    final a = Allocator(m, {});
    final r = a.run(listOf([for (var i = 0; i < 5; i++) row('${100 + i}'), row('200', shift: 'Ночная')]));
    expectRulesHold(a, r, 6);
    // 5 day workers in 2-bed rooms → 3 rooms, the night worker has none left
    expect(r.placed.length, 5);
    expect(r.noPlace.single.person.id, '200');
    expect(r.noPlace.single.reason, contains('для ночной смены'));
  });

  test('overfull women\'s floor: never in a men\'s room, clear reason', () {
    final m = camp(roomsPerCorpus: 5, beds: 2); // 10 beds on the women's floor
    final a = Allocator(m, {});
    final r = a.run(listOf([for (var i = 0; i < 14; i++) row('${300 + i}', sex: 'Ж', dept: 'Экология', pos: 'Эколог')]));
    expectRulesHold(a, r, 14);
    expect(r.placed.length, 10);
    expect(r.placed.every((p) => m.roomOf(p.bedId).female), isTrue);
    expect(r.noPlace.length, 4);
    expect(r.noPlace.first.reason, 'Нет свободных мест на женском этаже (П3, 2 этаж) — занято 10/10 мест');
  });

  test('men never land on the women\'s floor even when it is the only free space', () {
    final m = camp(roomsPerCorpus: 1, beds: 2);
    final a = Allocator(m, {});
    final r = a.run(listOf([for (var i = 0; i < 4; i++) row('${400 + i}', dept: 'Транспорт')]));
    expectRulesHold(a, r, 4);
    expect(r.placed.any((p) => m.roomOf(p.bedId).female), isFalse);
  });

  test('whole corpus closed for repair: nobody goes there', () {
    final m = camp(roomsPerCorpus: 4, beds: 2);
    for (final room in m.zone(kPioneer, 'П2')) {
      room.repair = true;
    }
    final a = Allocator(m, {});
    final r = a.run(listOf([for (var i = 0; i < 3; i++) row('${500 + i}')]));
    expectRulesHold(a, r, 3);
    expect(r.placed, isEmpty);
    expect(r.noPlace.first.reason, contains('закрыты на ремонт'));
    expect(r.noPlace.first.options.first, startsWith('Снять с ремонта'));
  });

  test('camp 2700 full: reason names the camp and corpus', () {
    final m = camp(roomsPerCorpus: 1, beds: 2);
    final a = Allocator(m, {});
    final r = a.run(listOf([for (var i = 0; i < 3; i++) row('${600 + i}', camp: kCamp2700, dept: 'Рудник')]));
    expectRulesHold(a, r, 3);
    expect(r.noPlace.single.reason, 'Все подходящие комнаты в лагере 2700 (Л1) заполнены — занято 2/2 мест');
  });

  group('shift partners (rule 3)', () {
    Person emp(String id, String shift, {String? partner}) => Person(
        id: id, name: 'Сотрудник $id', sex: 'М', dept: 'ЗИФ', position: 'Слесарь',
        category: 'Рабочий', camp: kPioneer, shift: shift, partner: partner);

    CampModel pinned() {
      final base = camp(roomsPerCorpus: 3, beds: 2);
      final beds = [
        for (final b in base.beds)
          b.id == 'П2-101-1' ? Bed(id: b.id, roomId: b.roomId, fixedTab: '700', partnerTab: '701') : b,
      ];
      return CampModel(rooms: base.rooms, beds: beds, people: {
        '700': emp('700', 'Дневная', partner: '701'),
        '701': emp('701', 'Дневная', partner: '700'),
        '702': emp('702', 'Ночная'),
      });
    }

    test('partner leaves, the other takes the same bed; no duplicate', () {
      final m = pinned();
      final a = Allocator(m, {'П2-101-1': Stay(bedId: 'П2-101-1', personId: '700', from: DateTime(2026), to: DateTime(2027))});
      final r = a.run(listOf([row('701')], departures: [row('700')]));
      expectRulesHold(a, r, 1);
      expect(r.returned.single.bedId, 'П2-101-1');
    });

    test('partner moved to night shift while the room is day: pair is broken, no mixing', () {
      final m = pinned();
      final stays = {'П2-101-2': Stay(bedId: 'П2-101-2', personId: '702', from: DateTime(2026), to: DateTime(2027))};
      // 702 is night in the same room; 701 comes back as day → own bed not allowed
      final a = Allocator(m, stays);
      final r = a.run(listOf([row('701')]));
      expectRulesHold(a, r, 1);
      expect(r.returned, isEmpty);
      expect(r.placed.single.bedId, isNot(startsWith('П2-101')));
      expect(r.placed.single.why.first, contains('Пару разрываем'));
    });

    test('own room closed for repair: placed elsewhere with explanation', () {
      final m = pinned();
      m.roomById['П2-101']!.repair = true;
      final a = Allocator(m, {});
      final r = a.run(listOf([row('701')]));
      expectRulesHold(a, r, 1);
      expect(r.placed.single.why.first, contains('на ремонте'));
    });

    test('partner fired (not in directory): pinned bed still works for the one left', () {
      final m = pinned();
      m.people.remove('700');
      final a = Allocator(m, {});
      final r = a.run(listOf([row('701')]));
      expectRulesHold(a, r, 1);
      expect(r.returned.single.bedId, 'П2-101-1');
    });

    test('same person twice in the list gets one bed', () {
      final m = pinned();
      final a = Allocator(m, {});
      final r = a.run(listOf([row('900'), row('900')]));
      expect(a.audit(), isEmpty);
      expect(r.stays.values.where((s) => s.personId == '900').length, 1);
    });
  });

  test('manual move explains every refusal', () {
    final m = camp(roomsPerCorpus: 2, beds: 2);
    final a = Allocator(m, {});
    final r = a.run(listOf([row('1', shift: 'Ночная'), row('2'), row('3', camp: kCamp2700, dept: 'Рудник')]));
    final night = r.placed.firstWhere((p) => p.person.id == '1');
    final day = r.people('2', a);
    final miner = r.people('3', a);
    final nightRoom = m.roomOf(night.bedId);
    expect(a.moveBlock(day, nightRoom), 'Нельзя переселить: в этой комнате живёт ночная смена (у сотрудника — дневная)');
    final women = m.rooms.firstWhere((x) => x.female);
    expect(a.moveBlock(day, women), 'Нельзя переселить: женский этаж (П3, 2 этаж)');
    final p1 = m.zone(kPioneer, 'П1').first;
    expect(a.moveBlock(miner, p1), 'Нельзя переселить: сотрудник работает на руднике (Лагерь 2700), а это Пионерский лагерь');
    p1.repair = true;
    expect(a.moveBlock(day, p1), 'Нельзя переселить: комната закрыта на ремонт');
    final full = m.zone(kPioneer, 'П2').first;
    a.put(Stay(bedId: '${full.id}-1', personId: 'x1', from: DateTime(2027), to: DateTime(2027, 2)));
    a.put(Stay(bedId: '${full.id}-2', personId: 'x2', from: DateTime(2027), to: DateTime(2027, 2)));
    final other = Person(id: 'y', name: 'y', sex: 'М', dept: 'ЗИФ', position: '', category: 'Рабочий', camp: kPioneer, shift: 'Дневная');
    expect(a.moveBlock(other, full), 'Все кровати в комнате заняты на эту вахту');
  });

  test('broken Excel: empty / odd cells do not turn into "М / Дневная / Пионерский"', () {
    final sheets = <String, List<List<String>>>{
      'Заезд': [
        ['Список работников на вахту: заезд 01.01.2027'],
        [],
        ['Таб. №', 'ФИО', 'Пол', 'Смена', 'Лагерь', 'Дата выезда', 'Примечание'],
        ['8001', 'Без пола', '', 'Дневная', 'Пионерский лагерь', '16.01.2027', 'Новый сотрудник'],
        ['8002', 'Странная смена', 'М', 'вечерняя', 'Пионерский лагерь', '16.01.2027', 'Новый сотрудник'],
        ['', 'Без табельного', 'М', 'Дневная', 'Пионерский лагерь', '16.01.2027', ''],
        ['8003', 'Нормальный', 'м', 'НОЧНАЯ', 'лагерь 2700', '', 'Новый сотрудник'],
      ],
    };
    final list = parseRotationXlsx(xlsx(sheets), 'broken.xlsx', directory: const {});
    expect(list.arrivals.map((r) => r.tab), ['8001', '8002', '8003']);
    expect(list.issues.where((i) => i.level == IssueLevel.block).single.text, contains('Пустой табельный номер'));
    expect(list.issues.any((i) => i.text.contains('«Пол» — пусто')), isTrue);
    expect(list.issues.any((i) => i.text.contains('непонятное значение «вечерняя»')), isTrue);
    final m = camp(roomsPerCorpus: 2);
    final a = Allocator(m, {});
    // A structural error is fatal even for direct engine callers.
    expect(list.blocked, isTrue);
    expect(() => a.run(list), throwsStateError);
    expect(a.stays, isEmpty);
    // Reparse the corrected source, not a list with validation disabled.
    sheets['Заезд']!.removeWhere((r) => r.isNotEmpty && r.first.isEmpty);
    final corrected = parseRotationXlsx(xlsx(sheets), 'corrected.xlsx', directory: const {});
    expect(corrected.blocked, isFalse);
    final r = a.run(corrected);
    expectRulesHold(a, r, 3);
    expect(r.noPlace.map((n) => n.person.id), containsAll(['8001', '8002']));
    expect(r.noPlace.firstWhere((n) => n.person.id == '8001').reason, contains('не указано: пол'));
    expect(r.placed.single.person.id, '8003');
    expect(m.roomOf(r.placed.single.bedId).corpus, 'Л2');
  });

  group('backend rules ported from parsing/altyn-backend', () {
    const head = ['Таб. №', 'ФИО', 'Пол', 'Смена', 'Лагерь', 'Дата заезда', 'Дата выезда'];

    test('departure not after arrival blocks the row', () {
      final list = parseRotationXlsx(
        xlsx({
          'Заезд': [
            head,
            ['8101', 'Нормальный', 'М', 'Дневная', 'Пионерский лагерь', '19.01.2027', '03.02.2027'],
            ['8102', 'Наоборот', 'М', 'Дневная', 'Пионерский лагерь', '19.01.2027', '19.01.2027'],
          ],
        }),
        'x.xlsx',
        directory: const {},
      );
      expect(list.arrivals.map((r) => r.tab), ['8101']);
      expect(list.blocked, isTrue);
      expect(list.issues.where((i) => i.level == IssueLevel.block).single.text, contains('не позже даты заезда'));
    });

    test('one file is one rotation date: odd dates are blocking, date comes from rows', () {
      final list = parseRotationXlsx(
        xlsx({
          'Заезд': [
            ['Заезд 01.01.2027'],
            head,
            ['8201', 'А', 'М', 'Дневная', 'Пионерский лагерь', '19.01.2027', '03.02.2027'],
            ['8202', 'Б', 'М', 'Дневная', 'Пионерский лагерь', '19.01.2027', '03.02.2027'],
            ['8203', 'В', 'М', 'Дневная', 'Пионерский лагерь', '20.01.2027', '03.02.2027'],
          ],
          'Выезд': [
            head,
            ['8301', 'Г', 'М', 'Дневная', 'Пионерский лагерь', '04.01.2027', '19.01.2027'],
          ],
        }),
        'x.xlsx',
        directory: const {},
      );
      expect(list.date, DateTime(2027, 1, 19));
      final blocks = list.issues.where((i) => i.level == IssueLevel.block).toList();
      expect(blocks.single.line, 5);
      expect(blocks.single.text, contains('8203'));
      expect(list.issues.any((i) => i.text.contains('В заголовке дата 01.01')), isTrue);
    });

    test('file over 5 MB is refused before reading', () {
      final list = parseRotationXlsx(Uint8List(kMaxWorkbookBytes + 1), 'big.xlsx', directory: const {});
      expect(list.blocked, isTrue);
      expect(list.arrivals, isEmpty);
    });
  });
}

extension on AllocationResult {
  Person people(String id, Allocator a) => a.people[id]!;
}

/// Minimal .xlsx with inline strings, enough for the parser.
Uint8List xlsx(Map<String, List<List<String>>> sheets) {
  final arc = Archive();
  void add(String name, String text) {
    final data = utf8.encode(text);
    arc.addFile(ArchiveFile(name, data.length, data));
  }

  String esc(String s) => s.replaceAll('&', '&amp;').replaceAll('<', '&lt;');
  final names = sheets.keys.toList();
  add('[Content_Types].xml', '<?xml version="1.0"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"/>');
  add('xl/workbook.xml',
      '<workbook xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets>'
      '${[for (var i = 0; i < names.length; i++) '<sheet name="${names[i]}" sheetId="${i + 1}" r:id="rId${i + 1}"/>'].join()}'
      '</sheets></workbook>');
  add('xl/_rels/workbook.xml.rels',
      '<Relationships>${[for (var i = 0; i < names.length; i++) '<Relationship Id="rId${i + 1}" Target="worksheets/sheet${i + 1}.xml"/>'].join()}</Relationships>');
  for (var i = 0; i < names.length; i++) {
    final rows = sheets[names[i]]!;
    final buf = StringBuffer('<worksheet><sheetData>');
    for (var r = 0; r < rows.length; r++) {
      buf.write('<row r="${r + 1}">');
      for (var c = 0; c < rows[r].length; c++) {
        if (rows[r][c].isEmpty) continue;
        buf.write('<c r="${String.fromCharCode(65 + c)}${r + 1}" t="inlineStr"><is><t>${esc(rows[r][c])}</t></is></c>');
      }
      buf.write('</row>');
    }
    buf.write('</sheetData></worksheet>');
    add('xl/worksheets/sheet${i + 1}.xml', buf.toString());
  }
  return Uint8List.fromList(ZipEncoder().encode(arc));
}
