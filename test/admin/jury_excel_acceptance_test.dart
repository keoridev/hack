import 'dart:io';
import 'dart:typed_data';

import 'package:app_base/features/admin/data/parsers.dart';
import 'package:app_base/features/admin/domain/allocator.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:flutter_test/flutter_test.dart';

import 'excel_and_filters_test.dart' show buildCustomXlsx;
import 'qa_acceptance_test.dart' show snapshot, verifyState, verifyArrivals;

const headers = ['Таб. №', 'ФИО', 'Пол', 'Подразделение', 'Должность',
  'Смена', 'Лагерь', 'Дата заезда', 'Дата выезда', 'Примечание'];
const pack = String.fromEnvironment('QA_XLSX_DIR');

List<String> employee(String id, {String sex = 'М', String shift = 'Дневная',
  String camp = kPioneer, String from = '12.12.2026',
  String to = '27.12.2026'}) =>
  [id, 'QA $id', sex, 'ЗИФ', 'Слесарь', shift, camp, from, to, 'Новый'];

Uint8List xlsx(List<List<String>> rows, {List<String> columns = headers}) =>
    buildCustomXlsx({'Заезд': [columns, ...rows], 'Выезд': [headers]});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AdminStore store;
  setUp(() async {
    store = AdminStore();
    await store.load();
    expect(store.loadError, isNull);
  });
  tearDown(() => store.dispose());

  RotationList parse(Uint8List bytes, [String name = 'external.xlsx']) =>
    parseRotationXlsx(bytes, name, directory: store.people);
  AllocationResult allocate(RotationList input) {
    expect(input.blocked, isFalse);
    final result = Allocator(store.model, {}).run(input);
    verifyArrivals(input, result, store.model, input.fileName);
    verifyState(store.model, {...store.people, ...result.newPeople},
        result.stays, input.fileName);
    return result;
  }
  void rejectOrUnplaced(RotationList input) {
    if (input.blocked) return;
    final result = allocate(input);
    expect(result.noPlace.length, 1);
    expect(result.placed, isEmpty);
    expect(result.returned, isEmpty);
  }
  void blocked(RotationList input) {
    expect(input.blocked, isTrue, reason: input.fileName);
    expect(input.issues.any((i) => i.level == IssueLevel.block), isTrue);
  }

  test('01 valid new arrivals accounted for', () {
    final input = parse(xlsx([employee('900001'), employee('900002', camp: kCamp2700, shift: 'Ночная')]));
    expect(input.arrivals.map((r) => r.tab), ['900001', '900002']);
    expect(input.departures, isEmpty);
    expect(input.date, DateTime(2026, 12, 12));
    expect(allocate(input).noPlace, isEmpty);
  });
  test('02 duplicate ID blocked', () => blocked(parse(xlsx([employee('900001'), employee('900001')]))));
  test('03 unknown camp never assigned', () =>
      rejectOrUnplaced(parse(xlsx([employee('900001', camp: 'Несуществующий лагерь')]))));
  test('04 unknown shift never becomes night', () {
    final input = parse(xlsx([employee('900001', shift: 'Неизвестно')]));
    expect(input.arrivals.single.shift, isEmpty);
    rejectOrUnplaced(input);
  });
  test('05 unknown sex never assigned', () =>
      rejectOrUnplaced(parse(xlsx([employee('900001', sex: '?')]))));
  test('06 invalid calendar date cannot be normalized or replaced by a filename', () {
    expect(parseDate('31.02.2027'), isNull);
    expect(parseDate('2027-02-29'), isNull);
    expect(parseDate('29.02.2028'), DateTime(2028, 2, 29));
    for (final row in [
      employee('900001', from: '31.02.2027', to: '18.03.2027'),
      employee('900001', to: '31.02.2027'),
      employee('900001', from: 'не дата'),
    ]) {
      blocked(parse(xlsx([row]), 'rotation_2026-12-12.xlsx'));
    }
  });
  test('07 reversed interval blocked', () =>
      blocked(parse(xlsx([employee('900001', to: '11.12.2026')]))));
  test('08 mixed rotation dates blocked', () =>
      blocked(parse(xlsx([employee('900001'), employee('900002', from: '13.12.2026')]))));
  test('09 empty employee ID blocked', () => blocked(parse(xlsx([employee('')]))));
  test('10 women overflow respects 40-bed female floor', () {
    final input = parse(xlsx([for (var i=0;i<45;i++) employee('w$i', sex:'Ж')]));
    expect(input.arrivals.length,45);
    expect(allocate(input).noPlace.length, greaterThanOrEqualTo(5));
  });
  test('11 thousand arrivals cannot exceed camp capacity', () {
    final input = parse(xlsx([for (var i=0;i<1000;i++)
      employee('m$i', camp:kCamp2700, shift:i.isEven?'Дневная':'Ночная')]));
    expect(input.arrivals.length,1000);
    final result = allocate(input);
    expect(result.noPlace.length, greaterThanOrEqualTo(750));
  });
  test('12 woman in 2700 never assigned to another camp or male room', () =>
      rejectOrUnplaced(parse(xlsx([employee('900001', sex:'Ж', camp:kCamp2700)]))));
  test('13 reordered headers preserve values', () {
    final order = [6,5,2,9,1,0,7,8,3,4];
    final input = parse(xlsx([
      for (final r in [employee('900001'), employee('900002',shift:'Ночная',camp:kCamp2700)])
        [for(final i in order) r[i]]
    ],columns:[for(final i in order) headers[i]]));
    expect(input.arrivals.map((r)=>r.tab), ['900001','900002']);
    expect(input.arrivals.last.shift,'Ночная');
    expect(input.arrivals.last.camp,kCamp2700);
    allocate(input);
  });
  test('14 missing camp column blocked', () {
    blocked(parse(buildCustomXlsx({'Заезд': [
      [for(var i=0;i<headers.length;i++) if(i!=6) headers[i]],
      [for(var i=0;i<headers.length;i++) if(i!=6) employee('900001')[i]],
    ]})));
  });
  test('15 same day interval blocked', () =>
      blocked(parse(xlsx([employee('900001',to:'12.12.2026')]))));
  test('16 missing end date has explicit warning', () {
    final input = parse(xlsx([employee('900001',to:'')]));
    expect(input.blocked,isFalse);
    expect(input.issues.any((i)=>i.level==IssueLevel.warn && i.code==IssueCode.interval),isTrue);
    final result=allocate(input);
    expect(result.stays.values.single.to,DateTime(2026,12,27));
  });
  test('17 corrupt import invalidates old draft without changing occupancy', () {
    final before=snapshot(store.stays);
    store.importBytes(xlsx([employee('900001')]),'good.xlsx');
    store.runAllocation();
    expect(store.draft,isNotNull);
    try {
      store.importBytes(Uint8List.fromList([1,2,3,4]),'corrupt.xlsx');
    } catch (_) {
      // A thrown error is acceptable only if the previous draft is cleared.
    }
    expect(store.draft,isNull);
    expect(store.imported==null || store.imported!.blocked,isTrue);
    store.confirmDraft();
    expect(snapshot(store.stays),before);
  });
  test('duplicate ID across multiple arrival sheets blocked', () {
    blocked(parse(buildCustomXlsx({
      'Заезд 1':[headers,employee('900001')],
      'Заезд 2':[headers,employee('900001')],
    })));
  });
  test('explicit invalid fields do not silently fall back to a known person', () {
    final known=store.model.people.values.firstWhere((p)=>!p.isGuest);
    final input=parse(xlsx([employee(known.id,shift:'Неизвестно')]));
    blocked(input);
  });
  test('already resident arrival is not silently omitted', () {
    final stay=store.stays.values.firstWhere((s)=>store.people[s.personId]?.isGuest==false);
    final p=store.people[stay.personId]!;
    final input=parse(xlsx([employee(p.id,sex:p.sex,shift:p.shift,camp:p.camp)]));
    if(input.blocked)return;
    final result=Allocator(store.model,store.stays,extra:store.extra).run(input);
    verifyArrivals(input,result,store.model,'already resident');
  });

  // Optional exact external files, not substitutes generated by this test.
  test('original external 17-file acceptance pack', () {
    final files=Directory(pack).listSync().whereType<File>()
      .where((f)=>f.path.endsWith('.xlsx')).toList()..sort((a,b)=>a.path.compareTo(b.path));
    expect(files.length,17);
    for(final file in files){
      final name=file.uri.pathSegments.last;
      final n=int.parse(name.substring(0,2));
      if(n==17){
        final before=snapshot(store.stays);
        try {store.importBytes(file.readAsBytesSync(),name);}catch(_){}
        expect(store.imported==null||store.imported!.blocked,isTrue,reason:name);
        expect(store.draft,isNull,reason:name);
        expect(snapshot(store.stays),before,reason:name);
        continue;
      }
      final input=parse(file.readAsBytesSync(),name);
      if([2,6,7,8,9,14,15].contains(n)){blocked(input);continue;}
      if([3,4,5,12].contains(n)){rejectOrUnplaced(input);continue;}
      final expected={1:2,10:45,11:1000,13:2,16:1}[n]!;
      expect(input.arrivals.length,expected,reason:name);
      expect(input.departures,isEmpty,reason:name);
      final result=allocate(input);
      if(n==10)expect(result.noPlace.length,greaterThanOrEqualTo(5));
      if(n==11)expect(result.noPlace.length,greaterThanOrEqualTo(750));
      if(n==16)expect(input.issues.any((i)=>i.level==IssueLevel.warn&&i.code==IssueCode.interval),isTrue);
    }
  },skip:pack.isEmpty);
}
