import 'package:app_base/features/admin/domain/allocator.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/admin/domain/decision_engine.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:app_base/features/admin/presentation/widgets/decision_center.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'rule_engine_acceptance_test.dart' show room,fixture,person,resident;
import 'stress_test.dart' show row,listOf;
import 'qa_acceptance_test.dart' show snapshot;
import 'jury_excel_acceptance_test.dart' show employee,xlsx;

void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  const engine=DecisionEngine();
  DecisionFrame frame(CampModel m,Map<String,Stay> state,RotationList list){
    final result=Allocator(m,state).run(list);
    return engine.frame(m,list,result,m.people);
  }
  group('Read-only decision scenarios',(){
    test('repair recommendation measured and no live flag mutation',(){
      final m=fixture([room('П2-a',1,repair:true)]);
      final l=listOf([row('a')]);
      final f=frame(m,{},l);
      expect(f.shortage,1);
      final option=engine.alternatives(m,f).single;
      expect(option.kind,DecisionKind.repair);
      expect(option.resolved,1);expect(option.remaining,0);
      expect(option.changes.single.toBed,'П2-a-1');
      expect(m.rooms.single.repair,isTrue);expect(f.result.stays,isEmpty);
    });
    test('alternate corpus obeys camp, shift and reservation',(){
      final m=fixture([room('П1-a',1,corpus:'П1'),
        room('Л1-a',1,corpus:'Л1',camp:kCamp2700),room('П4-a',1,corpus:'П4')]);
      final f=frame(m,{},listOf([row('a')]));
      final option=engine.alternatives(m,f).single;
      expect(option.kind,DecisionKind.exception);
      expect(option.changes.single.toBed,'П1-a-1');
      expect(Allocator(m,option.projected.stays,extra:f.directory).audit(),isEmpty);
      expect(f.result.noPlace.length,1);
    });
    test('never invents bed for missing sex or overlapping pair',(){
      final m=fixture([room('П2-a',2,repair:true)]);
      final f=frame(m,{},listOf([row('a',sex:'')]));
      expect(f.clarification,1);expect(f.shortage,0);
      expect(engine.alternatives(m,f),isEmpty);
    });
    test('woman in wrong camp cannot use room in other camp',(){
      final m=fixture([room('П3-a',1,corpus:'П3',floor:2,female:true)]);
      final f=frame(m,{},listOf([row('a',sex:'Ж',camp:kCamp2700)]));
      expect(f.shortage,1);expect(engine.alternatives(m,f),isEmpty);
    });
    test('fixed bed of another pair is not offered as solution',(){
      final m=fixture([room('П1-a',1,corpus:'П1')],beds:[const Bed(id:'П1-a-1',roomId:'П1-a',fixedTab:'x')]);
      final f=frame(m,{},listOf([row('a')]));
      expect(engine.alternatives(m,f),isEmpty);
      expect(f.reservedFree,1);
    });
    test('repacking moves only current unpinned algorithm assignments',(){
      final m=fixture([room('П2-a',2),room('П2-b',2)]);
      final a=person('a'),b=person('b');
      final list=listOf([row('a'),row('b'),row('n',shift:'Ночная')]);
      final normal=Allocator(m,{}).run(list);
      final p=normal.newPeople['a']!,q=normal.newPeople['b']!,n=normal.newPeople['n']!;
      final why=['fixture'];
      final d=AllocationResult(date:list.date,fileName:list.fileName,
        returned:[],placed:[Placement(person:p,bedId:'П2-a-1',why:why),Placement(person:q,bedId:'П2-b-1',why:why)],
        noPlace:[NoPlace(person:n,corpus:'П2',reason:'fragmentation',why:why,options:[])],departed:[],
        stays:{'П2-a-1':Stay(bedId:'П2-a-1',personId:a.id,from:list.date,to:list.date.add(const Duration(days:15)),source:StaySource.algorithm),
          'П2-b-1':Stay(bedId:'П2-b-1',personId:b.id,from:list.date,to:list.date.add(const Duration(days:15)),source:StaySource.algorithm)},
        newPeople:normal.newPeople);
      final before=snapshot(d.stays);
      final f=engine.frame(m,list,d,{});
      final option=engine.alternatives(m,f).single;
      expect(option.kind,DecisionKind.repack);expect(option.resolved,1);expect(option.moves,1);
      expect(snapshot(d.stays),before);expect(option.projected.stays.length,3);
      expect(Allocator(m,option.projected.stays,extra:f.directory).audit(),isEmpty);
    });
    test('duplicate forecast dates fail closed',(){
      final m=fixture([room('П2-a',1)]);
      final l=listOf([row('a')]);
      expect(()=>engine.forecast(m,{}, {},l.date.subtract(const Duration(days:1)),[l,l]),throwsFormatException);
    });
    test('forecast does not mutate input and preserves actual inventory counts',(){
      final m=fixture([room('П2-a',2),room('П2-b',1,repair:true)],people:[person('a')]);
      final state={'П2-a-1':resident('П2-a-1','a')};
      final before=snapshot(state),l=listOf([row('b')]);
      final f=engine.forecast(m,state,{},l.date.subtract(const Duration(days:1)),[l]).single;
      expect(f.busy,2);expect(f.operational,2);expect(f.free,0);
      expect(snapshot(state),before);expect(m.rooms.last.repair,isTrue);
    });
  });
  test('only fresh verified option changes draft; confirmed occupancy unchanged',(){
    final store=AdminStore();
    addTearDown(store.dispose);
    store.model=fixture([room('П1-a',1,corpus:'П1')]);
    final l=listOf([row('a')]);
    store.imported=l;store.draft=Allocator(store.model,{}).run(l);
    final f=engine.frame(store.model,l,store.draft!,store.people);
    final option=engine.alternatives(store.model,f).single;
    expect(store.applyDecisionOption(option,expectedVersion:store.version+1,reason:'QA'),isNotNull);
    expect(store.applyDecisionOption(option,expectedVersion:store.version,reason:''),isNotNull);
    expect(store.draft!.noPlace.length,1);
    final v=store.version;
    expect(store.applyDecisionOption(option,expectedVersion:v,reason:'Согласован профиль корпуса'),isNull);
    expect(store.draft!.noPlace,isEmpty);expect(store.draft!.stays.length,1);
    expect(store.stays,isEmpty);expect(store.activationCodes,isEmpty);
    expect(store.applyDecisionOption(option,expectedVersion:v,reason:'QA'),isNotNull);
    expect(store.canUndoDecision,isTrue);
    expect(store.undoDecisionOption(),isNull);
    expect(store.draft!.noPlace.length,1);expect(store.draft!.stays,isEmpty);
    expect(store.stays,isEmpty);expect(store.canUndoDecision,isFalse);
    expect(store.undoDecisionOption(),isNotNull);
  });
  group('Customer demo and external planning',(){
    late AdminStore store;
    setUp(()async{store=AdminStore();await store.load();expect(store.loadError,isNull);});
    tearDown(()=>store.dispose());
    test('all 16 rotations forecast with exact repair solution for January 19',(){
      final before=snapshot(store.stays),version=store.version;
      final frames=engine.forecast(store.model,store.stays,store.extra,store.appliedUntil,store.demoPlanningLists);
      expect(frames.length,16);
      final risk=frames.singleWhere((f)=>f.result.date==DateTime(2027,1,19));
      expect(risk.shortage,1);
      final opts=engine.alternatives(store.model,risk);
      expect(opts.any((o)=>o.kind==DecisionKind.repair&&o.remaining==0),isTrue);
      expect(snapshot(store.stays),before);expect(store.version,version);
      expect(store.model.rooms.where((r)=>r.repair).length,2);
      expect(store.activationCodes,isEmpty);
    });
    test('external forecast is independent of bundled rotations',(){
      store.importBytes(xlsx([employee('900001',from:'19.01.2027',to:'03.02.2027')]),'external.xlsx');
      final l=store.imported!;
      final frames=engine.forecast(store.model,store.stays,store.extra,store.appliedUntil,[l]);
      expect(frames.length,1);expect(frames.single.result.fileName,'external.xlsx');
      expect(frames.single.result.placed.single.person.id,'900001');
      expect(store.draft,isNull);
    });
  });
  testWidgets('decision center displays measured real risk without writes',(tester)async{
    tester.view.physicalSize=const Size(1600,1000);tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    final store=AdminStore();addTearDown(store.dispose);
    await tester.runAsync(store.load);expect(store.loadError,isNull);
    final before=snapshot(store.stays);
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:DecisionCenter(store:store))));
    await tester.pumpAndSettle();
    expect(find.text('Центр решений'),findsOneWidget);
    expect(find.text('ПЕРВЫЙ РИСК'),findsOneWidget);
    expect(find.textContaining('19.01.2027'),findsWidgets);
    final assignments=find.textContaining('Назначения (').first;
    await tester.ensureVisible(assignments);await tester.pumpAndSettle();
    expect(assignments.hitTestable(),findsOneWidget);
    await tester.tap(assignments.hitTestable());await tester.pumpAndSettle();
    expect(tester.takeException(),isNull);expect(snapshot(store.stays),before);
  });

  testWidgets('compact decision screen supports large text without overflow',(tester)async{
    tester.view.physicalSize=const Size(375,812);tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    final store=AdminStore();addTearDown(store.dispose);
    await tester.runAsync(store.load);expect(store.loadError,isNull);
    final before=snapshot(store.stays);
    await tester.pumpWidget(MaterialApp(home:MediaQuery(data:const MediaQueryData(size:Size(375,812),textScaler:TextScaler.linear(1.3)),child:Scaffold(body:DecisionCenter(store:store)))));
    await tester.pumpAndSettle();
    expect(find.text('Центр решений'),findsOneWidget);
    await tester.scrollUntilVisible(find.text('Что можно сделать'),300);
    expect(tester.takeException(),isNull);
    expect(snapshot(store.stays),before);
  });
  testWidgets('forecast requires explicit confirmation before preparing a draft',(tester)async{
    tester.view.physicalSize=const Size(1600,1000);tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    final store=AdminStore();addTearDown(store.dispose);
    await tester.runAsync(store.load);expect(store.loadError,isNull);
    final before=snapshot(store.stays);
    final router=GoRouter(initialLocation:'/admin/decisions',routes:[
      GoRoute(path:'/admin/decisions',builder:(_,state)=>Scaffold(body:DecisionCenter(store:store,draftOnly:state.uri.queryParameters['mode']=='draft',key:ValueKey(state.uri.toString())))),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig:router));await tester.pumpAndSettle();
    final prepare=find.text('Подготовить черновик');
    await tester.scrollUntilVisible(prepare,400);
    await tester.ensureVisible(prepare);
    await tester.pumpAndSettle();
    expect(prepare.hitTestable(),findsOneWidget);
    await tester.tap(prepare.hitTestable());await tester.pumpAndSettle();
    expect(find.text('Подготовить черновик?'),findsOneWidget);expect(store.draft,isNull);
    await tester.tap(find.text('Отмена'));await tester.pumpAndSettle();
    expect(store.draft,isNull);
    await tester.ensureVisible(prepare);await tester.pumpAndSettle();
    expect(prepare.hitTestable(),findsOneWidget);
    await tester.tap(prepare.hitTestable());await tester.pumpAndSettle();
    await tester.tap(find.text('Подготовить'));await tester.pumpAndSettle();
    expect(store.draft,isNotNull);expect(store.draft!.date,DateTime(2027,1,19));
    expect(snapshot(store.stays),before);
    expect(tester.takeException(),isNull);
  });
}
