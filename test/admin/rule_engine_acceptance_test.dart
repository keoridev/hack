import 'dart:math';
import 'package:app_base/features/admin/domain/allocator.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'stress_test.dart' show row, listOf;
import 'qa_acceptance_test.dart' show snapshot, verifyState, verifyArrivals;
import 'jury_excel_acceptance_test.dart' show employee, xlsx;
import 'excel_and_filters_test.dart' show buildCustomXlsx;

Room room(String id,int n,{String corpus='П2',String camp=kPioneer,
  int floor=1,bool female=false,bool repair=false}) =>
  Room(id:id,corpus:corpus,camp:camp,floor:floor,places:n,female:female,repair:repair);
Person person(String id,{String sex='М',String shift='Дневная',String camp=kPioneer,String? partner}) =>
  Person(id:id,name:'QA $id',sex:sex,dept:'ЗИФ',position:'Слесарь',category:'Рабочий',camp:camp,shift:shift,partner:partner);
CampModel fixture(List<Room> rooms,{List<Bed>? beds,List<Person> people=const []}) =>
  CampModel(rooms:rooms,beds:beds??[for(final r in rooms)for(var i=1;i<=r.places;i++)Bed(id:'${r.id}-$i',roomId:r.id)],
    people:{for(final p in people)p.id:p});
Stay resident(String bed,String id)=>Stay(bedId:bed,personId:id,from:DateTime(2026,12,25),to:DateTime(2027,1,9));
AllocationResult checked(CampModel m,Map<String,Stay> initial,RotationList input,{String context='fixture'}){
  final before=snapshot(initial);
  final r=Allocator(m,initial).run(input);
  expect(snapshot(initial),before,reason:'$context input mutated');
  verifyArrivals(input,r,m,context);
  verifyState(m,{...m.people,...r.newPeople},r.stays,context);
  return r;
}
// Exact independent oracle for empty same-profile rooms: every room chooses
// one shift. Enumerate all partitions, without production candidate logic.
int optimum(List<int> sizes,int day,int night){
  var best=0;
  for(var mask=0;mask<(1<<sizes.length);mask++){
    var d=0,n=0;
    for(var i=0;i<sizes.length;i++){
      if((mask & (1<<i))!=0){d+=sizes[i];}else{n+=sizes[i];}
    }
    best=max(best,min(day,d)+min(night,n));
  }
  return best;
}
void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  group('Independent hard-rule fixtures',(){
    test('R1 wrong camp cannot solve shortage',(){
      final m=fixture([room('Л1-a',2,corpus:'Л1',camp:kCamp2700)]);
      expect(checked(m,{},listOf([row('a')])).noPlace.length,1);
    });
    test('R2 opposite-shift room with free bed not usable',(){
      final m=fixture([room('П2-a',2)],people:[person('a')]);
      final r=checked(m,{'П2-a-1':resident('П2-a-1','a')},listOf([row('b',shift:'Ночная')]));
      expect(r.noPlace.length,1);expect(r.stays.length,1);
    });
    CampModel pairFixture()=>fixture([room('П2-a',2)],beds:[
      const Bed(id:'П2-a-1',roomId:'П2-a',fixedTab:'a',partnerTab:'b'),
      const Bed(id:'П2-a-2',roomId:'П2-a')],people:[person('a',partner:'b'),person('b',partner:'a')]);
    test('R3 exact shared bed after partner departure',(){
      final r=checked(pairFixture(),{'П2-a-1':resident('П2-a-1','a')},listOf([row('b')],departures:[row('a')]));
      expect(r.returned.single.bedId,'П2-a-1');expect(r.departed.single.bedId,'П2-a-1');
    });
    test('R3 policy overlapping partners must not silently split pair',(){
      final r=checked(pairFixture(),{'П2-a-1':resident('П2-a-1','a')},listOf([row('b')]));
      expect(r.noPlace.map((n)=>n.person.id),contains('b'));expect(r.stays.length,1);
    });
    test('R3 policy vacant pair bed reserved against unrelated arrival',(){
      final m=fixture([room('П2-a',1)],beds:[const Bed(id:'П2-a-1',roomId:'П2-a',fixedTab:'a',partnerTab:'b')],
        people:[person('a',partner:'b'),person('b',partner:'a')]);
      expect(checked(m,{},listOf([row('c')])).noPlace.length,1);
    });
    test('R3 policy simultaneous arriving partners need explicit resolution',(){
      final r=checked(pairFixture(),{},listOf([row('a'),row('b')]));
      expect(r.returned.length,1);expect(r.noPlace.length,1);
    });
    test('R4 women cannot overflow to men rooms',(){
      final m=fixture([room('П2-a',4),room('П3-b',1,corpus:'П3',floor:2,female:true)]);
      final r=checked(m,{},listOf([row('a',sex:'Ж'),row('b',sex:'Ж')]));
      expect(r.placed.single.bedId,'П3-b-1');expect(r.noPlace.length,1);
    });
    test('R4 female flag on wrong floor cannot override P3 floor 2',(){
      final m=fixture([room('П3-a',2,corpus:'П3',floor:1,female:true)]);
      expect(checked(m,{},listOf([row('a',sex:'Ж')])).noPlace.length,1);
    });
    test('R5 own bed in repair never occupied',(){
      final m=fixture([room('П2-a',1,repair:true),room('П2-b',1)],beds:[
        const Bed(id:'П2-a-1',roomId:'П2-a',fixedTab:'a'),const Bed(id:'П2-b-1',roomId:'П2-b')],people:[person('a')]);
      final r=checked(m,{},listOf([row('a')]));
      expect(r.stays.containsKey('П2-a-1'),isFalse);
    });
    test('R6 full compatible room produces shortage without eviction',(){
      final m=fixture([room('П2-a',1)],people:[person('a')]);
      final initial={'П2-a-1':resident('П2-a-1','a')};
      final r=checked(m,initial,listOf([row('b')]));
      expect(snapshot(r.stays),snapshot(initial));expect(r.noPlace.single.reason,isNotEmpty);
    });
    test('Appendix 1 policy manual day worker cannot use L2 night building',(){
      final m=fixture([room('Л2-a',2,corpus:'Л2',camp:kCamp2700)]);
      expect(Allocator(m,{}).moveBlock(person('a',camp:kCamp2700),m.rooms.single),isNotNull);
    });
    for(final field in ['sex','shift']){
      test('manual candidates reject missing $field',(){
        final m=fixture([room('П2-a',1)]);
        final p=person('a',sex:field=='sex'?'':'М',shift:field=='shift'?'':'Дневная');
        expect(Allocator(m,{}).candidates(p,'П2'),isEmpty);
      });
      test('manual move rejects missing $field',(){
        final m=fixture([room('П2-a',1)]);
        final p=person('a',sex:field=='sex'?'':'М',shift:field=='shift'?'':'Дневная');
        expect(Allocator(m,{}).moveBlock(p,m.rooms.single),isNotNull);
      });
    }
    test('departure removes only named employee',(){
      final m=fixture([room('П2-a',2)],people:[person('a'),person('b')]);
      final r=checked(m,{'П2-a-1':resident('П2-a-1','a'),'П2-a-2':resident('П2-a-2','b')},listOf([],departures:[row('a')]));
      expect(r.stays.values.map((s)=>s.personId),['b']);
    });
    test('audit flags unknown occupant',(){
      final m=fixture([room('П2-a',1)]);
      expect(Allocator(m,{'П2-a-1':resident('П2-a-1','unknown')}).audit(),isNotEmpty);
    });
    test('audit flags reversed occupancy interval',(){
      final m=fixture([room('П2-a',1)],people:[person('a')]);
      final invalid=Stay(bedId:'П2-a-1',personId:'a',from:DateTime(2027,1,9),to:DateTime(2027,1,1));
      expect(Allocator(m,{'П2-a-1':invalid}).audit(),isNotEmpty);
    });
    test('engine rejects directly supplied blocked rotation',(){
      final m=fixture([room('П2-a',1)]);
      final input=listOf([row('a')]);
      input.issues=[const ImportIssue(IssueLevel.block,'Заезд',2,'invalid')];
      final a=Allocator(m,{});
      try{expect(a.run(input).stays,isEmpty);}
      on StateError{expect(a.stays,isEmpty);}
      on ArgumentError{expect(a.stays,isEmpty);}
    });
  });
  group('Exact optimality oracle: same-profile empty zone',(){
    test('3+2 room beds: 2 day and 3 night can all fit',(){
      final r=checked(fixture([room('П2-a',3),room('П2-b',2)]),{},
        listOf([row('a'),row('b'),for(var i=0;i<3;i++)row('n$i',shift:'Ночная')]));
      expect(optimum([3,2],2,3),5);expect(r.placed.length,5);
    });
    test('301 small instances versus exact optimum',(){
      var cases=0,gaps=0,maxGap=0;final examples=<String>[];
      for(final sizes in [[1,2],[2,3],[3,2],[1,2,3],[2,2,3],[3,4,2]]){
        final total=sizes.reduce((a,b)=>a+b);
        for(var day=0;day<=total;day++)for(var night=0;night<=total;night++){
          final m=fixture([for(var i=0;i<sizes.length;i++)room('П2-$i',sizes[i])]);
          final input=listOf([for(var i=0;i<day;i++)row('d$i'),for(var i=0;i<night;i++)row('n$i',shift:'Ночная')]);
          final r=checked(m,{},input,context:'rooms=$sizes day=$day night=$night');
          final best=optimum(sizes,day,night),gap=best-r.placed.length;
          expect(gap,greaterThanOrEqualTo(0));cases++;
          if(gap>0){gaps++;maxGap=max(maxGap,gap);if(examples.length<8)examples.add('$sizes D=$day N=$night: actual=${r.placed.length} optimal=$best');}
        }
      }
      print('Exact oracle: cases=$cases suboptimal=$gaps max deficit=$maxGap examples=$examples');
      expect(cases,301);expect(gaps,0,reason:'$gaps/$cases suboptimal; max deficit $maxGap; $examples');
    });
  });
  group('One-session Excel and manual operations',(){
    late AdminStore store;
    setUp(()async{store=AdminStore();await store.load();expect(store.loadError,isNull);});
    tearDown(()=>store.dispose());
    void loadNew({String id='900001',String from='12.12.2026',String to='27.12.2026',String sex='М',String shift='Дневная'}){
      store.importBytes(xlsx([employee(id,from:from,to:to,sex:sex,shift:shift)]),'qa.xlsx');
    }
    void runNew(){loadNew();store.runAllocation();expect(store.draft,isNotNull);}
    test('preview leaves confirmed roster and counts unchanged',(){
      final before=snapshot(store.stays),counts=store.count();runNew();
      expect(snapshot(store.stays),before);expect(store.count(),counts);
    });
    test('same confirmed file cannot be reapplied',(){
      runNew();store.confirmDraft();final before=snapshot(store.stays),date=store.appliedUntil;
      loadNew();store.runAllocation();expect(store.draft,isNull);
      store.confirmDraft();expect(snapshot(store.stays),before);expect(store.appliedUntil,date);
    });
    test('older import cannot roll back confirmed date',(){
      runNew();store.confirmDraft();final before=snapshot(store.stays);
      loadNew(id:'900002',from:'11.12.2026',to:'26.12.2026');store.runAllocation();
      expect(store.draft,isNull);store.confirmDraft();expect(store.appliedUntil,DateTime(2026,12,12));expect(snapshot(store.stays),before);
    });
    test('two unknown consecutive files retain both newcomers',(){
      runNew();store.confirmDraft();final first=store.stayOf('900001')!.bedId;
      loadNew(id:'900002',from:'13.12.2026',to:'28.12.2026');store.runAllocation();store.confirmDraft();
      expect(store.stayOf('900001')?.bedId,first);expect(store.stayOf('900002'),isNotNull);
      verifyState(store.model,store.people,store.stays,'two files');
    });
    test('external later Excel must not silently apply bundled demo rotations',(){
      final before={for(final s in store.stays.values)if(store.people[s.personId]?.isGuest==false)s.personId};
      loadNew(id:'900003',from:'17.12.2026',to:'01.01.2027');store.runAllocation();final d=store.draft!;
      final actual={for(final s in d.stays.values)if((d.newPeople[s.personId]??store.people[s.personId])?.isGuest==false)s.personId};
      expect(actual,unorderedEquals({...before,'900003'}));
    });
    test('eviction after preview cannot be undone by stale confirmation',(){
      runNew();final s=store.stays.values.firstWhere((s)=>store.people[s.personId]?.isGuest==false);
      store.evict(s.bedId,reason:'QA');expect(store.stayOf(s.personId),isNull);
      store.confirmDraft();expect(store.stayOf(s.personId),isNull);
      verifyState(store.model,store.people,store.stays,'evict after draft');
    });
    test('manual move after preview cannot be undone by stale confirmation',(){
      runNew();final a=store.allocatorNow();
      final p=store.people.values.firstWhere((p)=>!p.isGuest&&a.bedOf.containsKey(p.id)&&store.model.rooms.any((r)=>a.moveBlock(p,r)==null));
      final target=store.model.rooms.firstWhere((r)=>a.moveBlock(p,r)==null);
      expect(store.moveTo(p.id,target.id,reason:'QA'),isNull);final bed=store.stayOf(p.id)!.bedId;
      store.confirmDraft();expect(store.stayOf(p.id)?.bedId,bed);
      verifyState(store.model,store.people,store.stays,'move after draft');
    });
    test('repair after preview cannot introduce occupied repair room',(){
      final entry=employee('900004');entry[3]='Подрядная организация QA';
      store.importBytes(xlsx([entry]),'repair.xlsx');store.runAllocation();
      final d=store.draft!,p=d.placed.singleWhere((p)=>p.person.id=='900004');
      final r=store.model.rooms.firstWhere((r)=>r.corpus=='П4'&&!r.repair&&store.model.bedsByRoom[r.id]!.every((b)=>!store.stays.containsKey(b.id)));
      // Place draft in a currently empty, compatible room to construct
      // a controlled race between the preview and repair decision.
      final bed=store.model.bedsByRoom[r.id]!.first,old=d.stays.remove(p.bedId)!;
      d.stays[bed.id]=Stay(bedId:bed.id,personId:p.person.id,from:old.from,to:old.to);
      d.placed.remove(p);d.placed.add(Placement(person:p.person,bedId:bed.id,why:['QA target']));
      verifyState(store.model,{...store.people,...d.newPeople},d.stays,'before repair');
      expect(store.toggleRepair(r,reason:'QA'),isNull);store.confirmDraft();
      expect(store.model.bedsByRoom[r.id]!.any((b)=>store.stays.containsKey(b.id)),isFalse);
      verifyState(store.model,store.people,store.stays,'after repair');
    });
    test('occupied room cannot be closed for repair',(){
      final r=store.model.roomOf(store.stays.values.first.bedId),before=snapshot(store.stays);
      expect(store.toggleRepair(r,reason:'QA'),isNotNull);expect(r.repair,isFalse);expect(snapshot(store.stays),before);
    });
    for(final field in ['sex','shift']){
      test('unknown $field cannot be bypassed by manual exception',(){
        loadNew(sex:field=='sex'?'?':'М',shift:field=='shift'?'?':'Дневная');
        store.runAllocation();final d=store.draft!,n=d.noPlace.single,before=snapshot(d.stays);
        expect(store.placeByException(n,'П4','QA'),isNotNull);
        expect(snapshot(d.stays),before);expect(d.noPlace,contains(n));
      });
    }
    test('manual exception preserves HR departure date',(){
      loadNew(to:'20.12.2026');store.runAllocation();final d=store.draft!,p=d.newPeople['900001']!;
      final placement=[...d.placed,...d.returned].firstWhere((x)=>x.person.id==p.id);
      d.stays.remove(placement.bedId);d.placed.remove(placement);d.returned.remove(placement);
      final n=NoPlace(person:p,corpus:'П2',reason:'QA fixture',why:[],options:[]);d.noPlace.add(n);
      expect(store.placeByException(n,'П4','QA'),isNull);
      expect(d.stays.values.singleWhere((s)=>s.personId==p.id).to,DateTime(2026,12,20));
    });
    test('invalid replacement import does not change occupancy',(){
      runNew();final before=snapshot(store.stays);
      store.importBytes(xlsx([employee('900002',from:'31.02.2027')]),'bad.xlsx');
      expect(store.imported!.blocked,isTrue);store.runAllocation();store.confirmDraft();
      expect(store.draft,isNull);expect(snapshot(store.stays),before);
    });
    test('policy all-invalid arrival-only file cannot be confirmed',(){
      loadNew(sex:'?');store.runAllocation();final before=snapshot(store.stays),date=store.appliedUntil;
      store.confirmDraft();expect(snapshot(store.stays),before);expect(store.appliedUntil,date);
      expect(store.activationCodes.containsKey('900001'),isFalse);
    });
    test('valid departure-only list frees named person',(){
      final s=store.stays.values.firstWhere((s)=>store.people[s.personId]?.isGuest==false);
      store.importBytes(buildCustomXlsx({'Выезд':[['Таб. №','Дата выезда'],[s.personId,'12.12.2026']]}),'departures.xlsx');
      expect(store.imported!.blocked,isFalse);store.runAllocation();
      expect(store.draft!.departed.single.bedId,s.bedId);store.confirmDraft();expect(store.stayOf(s.personId),isNull);
    });
  });
}
