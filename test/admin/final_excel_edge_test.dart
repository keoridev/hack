import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:app_base/features/admin/data/xlsx_reader.dart';
import 'package:app_base/features/admin/data/parsers.dart';
import 'package:app_base/features/admin/domain/allocator.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:app_base/features/admin/presentation/pages/import_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'jury_excel_acceptance_test.dart' show employee, xlsx, headers;
import 'excel_and_filters_test.dart' show buildCustomXlsx;
import 'qa_acceptance_test.dart' show snapshot;

// Generate actual OOXML parts independently of the reader's implementation.
Uint8List rawBook(String sheet,{bool date1904=false}) {
  final a=Archive();
  void add(String path,String xml){
    final data=utf8.encode(xml);a.addFile(ArchiveFile(path,data.length,data));
  }
  add('xl/workbook.xml','<workbook xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><workbookPr date1904="${date1904?1:0}"/><sheets><sheet name="Заезд" sheetId="1" r:id="r1"/></sheets></workbook>');
  add('xl/_rels/workbook.xml.rels','<Relationships><Relationship Id="r1" Target="worksheets/sheet1.xml"/></Relationships>');
  add('xl/styles.xml','<styleSheet><cellXfs><xf numFmtId="0"/><xf numFmtId="14"/></cellXfs></styleSheet>');
  add('xl/worksheets/sheet1.xml','<worksheet><sheetData>$sheet</sheetData></worksheet>');
  return Uint8List.fromList(ZipEncoder().encode(a));
}
void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  group('Independent OOXML edge cases',(){
    test('1904 epoch date serial is not shifted by four years',(){
      final days=DateTime.utc(2026,12,12).difference(DateTime.utc(1904,1,1)).inDays;
      final r=readXlsx(rawBook('<row r="1"><c r="A1" s="1"><v>$days</v></c></row>',date1904:true));
      expect(r['Заезд']!.single.single,'12.12.2026');
    });
    test('1900 fake leap day is refused',(){
      expect(()=>readXlsx(rawBook('<row r="1"><c r="A1" s="1"><v>60</v></c></row>')),throwsFormatException);
    });
    test('1900 serial 1 is Jan 1, not Dec 31',(){
      expect(readXlsx(rawBook('<row r="1"><c r="A1" s="1"><v>1</v></c></row>'))['Заезд']!.single.single,'01.01.1900');
    });
    test('formulas are rejected even with plausible cached result',(){
      expect(()=>readXlsx(rawBook('<row r="1"><c r="A1"><f>1+1</f><v>2</v></c></row>')),throwsFormatException);
    });
    test('spreadsheet error cell is not taken as missing value',(){
      expect(()=>readXlsx(rawBook('<row r="1"><c r="A1" t="e"><v>#REF!</v></c></row>')),throwsFormatException);
    });
    test('invalid shared string reference is not interpreted as employee ID',(){
      expect(()=>readXlsx(rawBook('<row r="1"><c r="A1" t="s"><v>42</v></c></row>')),throwsFormatException);
    });
    test('out of order cell references retain their columns',(){
      final r=readXlsx(rawBook('<row r="1"><c r="C1"><v>3</v></c><c r="A1"><v>1</v></c></row>'));
      expect(r['Заезд']!.single,['1','','3']);
    });
    test('duplicate cell reference refused',(){
      expect(()=>readXlsx(rawBook('<row r="1"><c r="A1"><v>1</v></c><c r="A1"><v>2</v></c></row>')),throwsFormatException);
    });
    test('sparse huge row rejected before allocating list',(){
      expect(()=>readXlsx(rawBook('<row r="1048576"><c r="A1048576"><v>1</v></c></row>')),throwsFormatException);
    });
    test('sparse huge column rejected before allocating row',(){
      expect(()=>readXlsx(rawBook('<row r="1"><c r="XFD1"><v>1</v></c></row>')),throwsFormatException);
    });
    test('explicit established camp aliases remain accepted',(){
      for (final alias in ['Пионерский (1800)','Пионерский лагерь (1800)','Пионерский (1800 м)']) {
        final input=parseRotationXlsx(xlsx([employee('900001',camp:alias)]),'external.xlsx',directory:{});
        expect(input.arrivals.single.camp,kPioneer);
      }
    });
    test('ambiguous camp string never turns into 2700 by substring',(){
      final input=parseRotationXlsx(xlsx([employee('900001',camp:'не лагерь 2700')]),'external.xlsx',directory:{});
      expect(input.arrivals.single.camp,isEmpty);
    });
  });
  group('Manual revalidation and actual state',(){
    late AdminStore store;
    setUp(()async{store=AdminStore();await store.load();expect(store.loadError,isNull);});
    tearDown(()=>store.dispose());
    test('unchanged invalid end date stays blocked even after changing name',(){
      store.importBytes(xlsx([employee('900001',to:'31.02.2027')]),'external.xlsx');
      final held=store.imported!.held.single.row;
      expect(store.editRow(held,held.copyWith(name:'New name'),isOut:false),isNotNull);
      expect(store.imported!.blocked,isTrue);
      final current=store.imported!.held.single.row;
      expect(store.editRow(current,current.copyWith(to:DateTime(2026,12,27)),isOut:false),isNull);
      expect(store.imported!.blocked,isFalse);
      store.runAllocation();
      expect(store.draft!.stays.values.singleWhere((s)=>s.personId=='900001').to,DateTime(2026,12,27));
    });
    test('known invalid shift cannot be cleared by saving unchanged',(){
      final known=store.model.people.values.firstWhere((p)=>!p.isGuest);
      store.importBytes(xlsx([employee(known.id,sex:known.sex,shift:'Неизвестно',camp:known.camp)]),'rotation_2026-12-12.xlsx');
      final held=store.imported!.held.single.row;
      expect(store.editRow(held,held.copyWith(name:'New name'),isOut:false),isNotNull);
      expect(store.imported!.blocked,isTrue);
      final current=store.imported!.held.single.row;
      expect(store.editRow(current,current.copyWith(shift:known.shift),isOut:false),isNull);
      expect(store.imported!.blocked,isFalse);
    });
    test('invalid new manual field remains blocked',(){
      store.importBytes(xlsx([employee('900001',sex:'?')]),'external.xlsx');
      final row=store.imported!.arrivals.single;
      expect(store.editRow(row,row.copyWith(sex:'unknown'),isOut:false),isNotNull);
      expect(store.imported!.blocked,isTrue);
      expect(store.imported!.held.single.row.tab,'900001');
    });
    test('stale edit from replaced file does not change new import',(){
      store.importBytes(xlsx([employee('900001',sex:'?')]),'a.xlsx');
      final old=store.imported!.arrivals.single;
      store.importBytes(xlsx([employee('900002')]),'b.xlsx');
      expect(store.editRow(old,old.copyWith(sex:'М'),isOut:false),isNotNull);
      expect(store.imported!.arrivals.single.tab,'900002');
    });
    test('conflicting shift of resident is explicit, no changed occupancy or access codes',(){
      final stay=store.stays.values.firstWhere((s)=>store.people[s.personId]?.isGuest==false);
      final p=store.people[stay.personId]!;
      final before=snapshot(store.stays),date=store.appliedUntil;
      store.importBytes(xlsx([employee(p.id,sex:p.sex,shift:p.night?'Дневная':'Ночная',camp:p.camp)]),'conflict.xlsx');
      store.runAllocation();
      final d=store.draft!;
      final pl=[...d.placed,...d.returned].single;
      expect(pl.requiresReview,isTrue);
      expect(pl.bedId,stay.bedId);
      expect(store.freeBedsFor(pl.person),isEmpty);
      expect(store.canConfirmDraft,isFalse);
      store.confirmDraft();
      expect(snapshot(store.stays),before);
      expect(store.appliedUntil,date);
      expect(store.activationCodes.containsKey(p.id),isFalse);
      final row=store.imported!.arrivals.single;
      expect(store.editRow(row,row.copyWith(shift:p.shift),isOut:false),isNull);
      expect(store.canConfirmDraft,isTrue);
    });
    test('unknown departure does not free any unrelated employee bed',(){
      final before=snapshot(store.stays);
      store.importBytes(buildCustomXlsx({'Выезд':[['Таб. №','Дата выезда'],['99999999','12.12.2026']]}),'out.xlsx');
      store.runAllocation();
      final d=store.draft!;
      expect(d.departed.single.bedId,isNull);
      expect(store.canConfirmDraft,isFalse);
      store.confirmDraft();
      expect(snapshot(store.stays),before);
    });
    test('same file date in external upload does not use demo forecast',(){
      store.importDemo('Вахта_2027-01-19.xlsx');
      expect(store.isDemoImport,isTrue);
      store.importBytes(xlsx([employee('900001',from:'19.01.2027',to:'03.02.2027')]),'Вахта_2027-01-19.xlsx');
      expect(store.isDemoImport,isFalse);
      expect(store.skippedBefore(DateTime(2027,1,19)),isEmpty);
    });
    test('valid and unknown-sex rows are accounted separately',(){
      store.importBytes(xlsx([employee('900001'),employee('900002',sex:'?')]),'mixed.xlsx');
      store.runAllocation();
      expect(store.draft!.placed.single.person.id,'900001');
      expect(store.draft!.noPlace.single.person.id,'900002');
      expect(store.draft!.noPlace.single.requiresClarification,isTrue);
      expect(store.canConfirmDraft,isTrue);
      store.confirmDraft();
      expect(store.stayOf('900001'),isNotNull);
      expect(store.stayOf('900002'),isNull);
      expect(store.activationCodes.containsKey('900002'),isFalse);
    });
  });
  testWidgets('external file with demo date shows no unrelated shortage callout',(tester)async{
    tester.view.physicalSize=const Size(1600,1000);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store=AdminStore();
    addTearDown(store.dispose);
    await tester.runAsync(store.load);
    expect(store.loadError,isNull);
    expect(store.forecast.where((f)=>f.result.date==DateTime(2027,1,19)).single.result.noPlace,isNotEmpty);
    store.importBytes(xlsx([employee('900001',from:'19.01.2027',to:'03.02.2027')]),'Вахта_2027-01-19.xlsx');
    await tester.pumpWidget(MaterialApp(home:AdminScope(store:store,child:const Scaffold(body:ImportPage()))));
    await tester.pumpAndSettle();
    expect(find.textContaining('Файл без ошибок, но кроватей не хватит'),findsNothing);
    expect(tester.takeException(),isNull);
  });
  testWidgets('conflict preview never promises readiness to confirm',(tester)async{
    tester.view.physicalSize=const Size(1600,1000);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store=AdminStore();
    addTearDown(store.dispose);
    await tester.runAsync(store.load);
    expect(store.loadError,isNull);
    final stay=store.stays.values.firstWhere((s)=>store.people[s.personId]?.isGuest==false);
    final p=store.people[stay.personId]!;
    store.importBytes(xlsx([employee(p.id,sex:p.sex,shift:p.night?'Дневная':'Ночная',camp:p.camp)]),'conflict.xlsx');
    store.runAllocation();
    await tester.pumpWidget(MaterialApp(home:AdminScope(store:store,child:const Scaffold(body:ImportPage()))));
    await tester.pumpAndSettle();
    expect(find.textContaining('Требуется уточнение: 1 уже проживающих'),findsOneWidget);
    expect(find.text('Это черновик, всё готово к подтверждению'),findsNothing);
    expect(store.canConfirmDraft,isFalse);
    expect(tester.takeException(),isNull);
  });
}
