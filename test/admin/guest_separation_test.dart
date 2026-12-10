import 'package:app_base/features/admin/domain/allocator.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/admin/domain/decision_engine.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:flutter_test/flutter_test.dart';

final date = DateTime(2026,12,12);
Person worker(String id,{String shift='Дневная',String sex='М'}) =>
  Person(id:id,name:id,sex:sex,dept:'ЗИФ',position:'Слесарь',category:'Рабочий',camp:kPioneer,shift:shift);
Person guest(String id,{String sex='М'}) =>
  Person(id:id,name:id,sex:sex,dept:'Гость',position:'Визит',category:'Гость',camp:kPioneer,shift:'—',isGuest:true);
Room room(String id,{String corpus='П2',bool female=false,int places=2}) =>
  Room(id:id,corpus:corpus,camp:kPioneer,floor:female?2:1,places:places,female:female,repair:false);
Stay stay(String bed,Person p,{DateTime? end}) => Stay(bedId:bed,personId:p.id,
  from:date.subtract(const Duration(days:2)),to:end??date.add(const Duration(days:7)),
  source:p.isGuest?StaySource.guest:StaySource.initial);
CampModel model(List<Room> rooms,List<Person> people,{List<Bed>? beds}) => CampModel(
  rooms:rooms,beds:beds??[for(final r in rooms) for(var i=1;i<=r.places;i++) Bed(id:r.id+'-'+i.toString(),roomId:r.id)],
  people:{for(final p in people)p.id:p});
RotationRow row(Person p)=>RotationRow(line:1,tab:p.id,name:p.name,sex:p.sex,dept:p.dept,
  position:p.position,shift:p.isGuest?'':p.shift,camp:p.camp,from:date,to:date.add(const Duration(days:15)),note:'');
RotationList rotation(List<Person> arrivals,{List<Person> departures=const []})=>RotationList(
  fileName:'synthetic',date:date,arrivals:arrivals.map(row).toList(),departures:departures.map(row).toList(),columns:{});

void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  final w=worker('w'), w2=worker('w2'), g=guest('g'), g2=guest('g2');
  test('rule 7 is symmetric across candidate, manual and diagnostic paths',(){
    final r=room('r'),m=model([r],[w,w2,g,g2]);
    for(final pair in [(g,w),(w,g)]){
      final a=Allocator(m,{'r-1':stay('r-1',pair.$1)});
      expect(a.roomTypeAllowed(r,pair.$2),isFalse);
      expect(a.admissible(r,pair.$2),isFalse);
      expect(a.whyNot(r,pair.$2),contains('правило 7'));
      expect(a.moveBlock(pair.$2,r),contains('правило 7'));
      expect(a.candidates(pair.$2,'П2'),isEmpty);
      expect(a.candidateCount(pair.$2,'П2'),0);
      expect(a.audit(),isEmpty);
    }
  });
  test('same category remains compatible, including guests without shift',(){
    final r=room('r'),m=model([r],[w,w2,g,g2]);
    for(final pair in [(g,g2),(w,w2)]){
      final a=Allocator(m,{'r-1':stay('r-1',pair.$1)});
      expect(a.whyNot(r,pair.$2),isNull);
      expect(a.admissible(r,pair.$2),isTrue);
      expect(a.moveBlock(pair.$2,r),isNull);
      expect(a.candidateCount(pair.$2,'П2'),1);
    }
    expect(Allocator(m,{}).roomTypeAllowed(r,g),isTrue);
  });
  test('female guest and female worker also cannot share floor room',(){
    final r=room('f',corpus:'П3',female:true),f=guest('f',sex:'Ж'),x=worker('x',sex:'Ж');
    final a=Allocator(model([r],[f,x]),{'f-1':stay('f-1',f)});
    expect(a.whyNot(r,x),contains('правило 7'));
    expect(a.candidates(x,'П3'),isEmpty);
  });
  test('automatic allocation prefers lawful empty room over guest room',(){
    final m=model([room('a'),room('b')],[g,w]);
    final initial={'a-1':stay('a-1',g)};
    final r=Allocator(m,initial).run(rotation([w]));
    expect(r.placed.single.bedId,startsWith('b-'));
    expect(r.stays['a-1']!.personId,g.id);
    expect(initial.length,1);
    expect(Allocator(m,r.stays,extra:r.newPeople).audit(),isEmpty);
  });
  test('no alternative means no placement, accurate reason, no eviction',(){
    final m=model([room('a')],[g,w]);
    final r=Allocator(m,{'a-1':stay('a-1',g)}).run(rotation([w]));
    expect(r.noPlace.single.reason,contains('раздельного проживания'));
    expect(r.noPlace.single.reason,contains('правило 7'));
    expect(r.placed,isEmpty);
    expect(r.stays.length,1);
    expect(r.stays['a-1']!.personId,g.id);
  });
  test('pinned bed cannot bypass room separation',(){
    final m=model([room('a')],[g,w],beds:[
      const Bed(id:'a-1',roomId:'a'),const Bed(id:'a-2',roomId:'a',fixedTab:'w')]);
    final r=Allocator(m,{'a-1':stay('a-1',g)}).run(rotation([w]));
    expect(r.returned,isEmpty);expect(r.noPlace.length,1);expect(r.stays.containsKey('a-2'),isFalse);
  });
  test('last guest checkout releases room immediately, later guests keep it blocked',(){
    final m=model([room('a')],[g,g2,w]);
    final one=Allocator(m,{'a-1':stay('a-1',g,end:date)}).run(rotation([w]));
    expect(one.placed.length,1);
    expect(one.stays.values.map((s)=>s.personId),[w.id]);
    final two=Allocator(m,{'a-1':stay('a-1',g,end:date),'a-2':stay('a-2',g2)}).run(rotation([w]));
    expect(two.noPlace.length,1);expect(two.stays.values.map((s)=>s.personId),[g2.id]);
  });
  test('index updates after remove, put and same-room bed validation',(){
    final r=room('a'),m=model([r,room('b')],[g,w]);
    final a=Allocator(m,{'a-1':stay('a-1',g)});
    expect(a.whyNot(r,g),isNull);
    a.put(stay('b-1',g));
    expect(a.whyNot(r,w),isNull);
    expect(a.whyNot(m.rooms.last,w),contains('правило 7'));
    a.remove('b-1');
    expect(a.whyNot(m.rooms.last,w),isNull);
    a.put(stay('a-2',w));
    expect(a.whyNot(r,g),contains('правило 7'));
    expect(a.audit(),isEmpty);
  });
  test('existing mixed occupancy audited once and duplicate arrival flagged',(){
    final m=model([room('a',places:3)],[g,w,w2]);
    final initial={'a-1':stay('a-1',g),'a-2':stay('a-2',w)};
    final a=Allocator(m,initial);
    expect(a.audit().where((v)=>v.rule==7).length,1);
    expect(a.whyNot(m.rooms.single,g),contains('правило 7'));
    expect(a.whyNot(m.rooms.single,w2),contains('правило 7'));
    final r=a.run(rotation([w]));
    expect(r.placed.single.requiresReview,isTrue);
    expect(r.stays.length,2);
    a.remove('a-1');expect(a.audit().where((v)=>v.rule==7),isEmpty);
  });
  test('shift capacity planning does not treat guest room as empty',(){
    final n=worker('n',shift:'Ночная');
    final m=model([room('a',places:3),room('b',places:2),room('c',places:1)],[g,w,w2,n]);
    final r=Allocator(m,{'a-1':stay('a-1',g)}).run(rotation([w,w2,n]));
    expect(r.placed.length,3);
    expect(r.stays.values.where((s)=>s.bedId.startsWith('a-')).map((s)=>s.personId),[g.id]);
    expect(Allocator(m,r.stays,extra:r.newPeople).audit(),isEmpty);
  });
  test('known guest remains a guest when HR attributes change',(){
    final m=model([room('a',corpus:'П4')],[g]);
    final updated=RotationRow(line:1,tab:g.id,name:g.name,sex:g.sex,dept:g.dept,
      position:g.position,shift:'Дневная',camp:g.camp,from:date,to:date.add(const Duration(days:1)),note:'');
    expect(Allocator(m,{}).personFromRow(updated).isGuest,isTrue);
  });
  test('guest arrival cannot enter worker room; guest-only room remains usable',(){
    final m=model([room('a',corpus:'П4'),room('b',corpus:'П4')],[g,g2,w]);
    final r=Allocator(m,{'a-1':stay('a-1',w),'b-1':stay('b-1',g)}).run(rotation([g2]));
    expect(r.placed.single.bedId,'b-2');
    expect(r.placed.single.person.isGuest,isTrue);
    expect(Allocator(m,r.stays,extra:r.newPeople).audit(),isEmpty);
  });
  test('decision center cannot suggest a mixed-room exception',(){
    final m=model([room('a'),room('b',corpus:'П1')],[g,g2,w]);
    final initial={'a-1':stay('a-1',g),'b-1':stay('b-1',g2)};
    final list=rotation([w]);
    final r=Allocator(m,initial).run(list);
    expect(r.noPlace.length,1);
    final engine=DecisionEngine();
    expect(engine.alternatives(m,engine.frame(m,list,r,m.people)),isEmpty);
  });
  test('store rejects manual move into guest room and preserves occupancy',(){
    final m=model([room('a'),room('b')],[g,w]);
    final s=AdminStore()..loading=false..model=m;
    s.stays={'a-1':stay('a-1',g),'b-1':stay('b-1',w)};
    expect(s.moveTo(w.id,'a',reason:'test'),contains('правило 7'));
    expect(s.stayOf(w.id)!.bedId,'b-1');
    expect(s.moveTo(g.id,'b',reason:'test'),contains('правило 7'));
    expect(s.stayOf(g.id)!.bedId,'a-1');
    s.dispose();
  });
}
