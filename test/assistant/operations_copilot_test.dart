import 'dart:convert';
import 'package:app_base/features/admin/domain/allocator.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:app_base/features/assistant/domain/assistant_engine.dart';
import 'package:app_base/features/assistant/domain/assistant_plan.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
  final p=Person(id:'PRIVATE',name:'PRIVATE',sex:'М',dept:'Транспорт',position:'Водитель',category:'Рабочий',camp:kPioneer,shift:'Дневная');
  late AdminStore s;
  late AssistantEngine e;
  setUp((){
    s=AdminStore()..loading=false..model=CampModel(rooms:[
      Room(id:'П3-1',corpus:'П3',camp:kPioneer,floor:1,places:2,female:false,repair:false),
      Room(id:'П3-2',corpus:'П3',camp:kPioneer,floor:1,places:2,female:false,repair:true),
      Room(id:'П2-1',corpus:'П2',camp:kPioneer,floor:1,places:2,female:false,repair:false),
    ],beds:[
      const Bed(id:'a1',roomId:'П3-1',fixedTab:'PRIVATE'),const Bed(id:'a2',roomId:'П3-1'),
      const Bed(id:'b1',roomId:'П3-2'),const Bed(id:'b2',roomId:'П3-2'),
      const Bed(id:'c1',roomId:'П2-1'),const Bed(id:'c2',roomId:'П2-1'),
    ],people:{p.id:p});
    s.stays['a1']=Stay(bedId:'a1',personId:p.id,from:DateTime(2026,12,10),to:DateTime(2026,12,25));
    e=AssistantEngine(s);
  });
  tearDown(()=>s.dispose());
  test('briefing labels missing reports and does not expose personal data',(){
    final r=e.report(AssistantIntent.briefing);
    expect(r.facts['Без доступа'],1);
    expect(r.facts.containsKey('Открытые заявки'),isFalse);
    expect(r.detail,contains('неизвестно'));
    expect(jsonEncode(r.cloudPayload),isNot(contains('PRIVATE')));
    expect(s.version,0);
  });
  test('compound conserves affected residents and compares same arrivals',(){
    final r=e.compound(corpus:'П3',count:2,profile:p);
    expect(r.facts['Жильцов к переселению'],1);
    expect(r.facts['Жильцам найдены места'],1);
    expect(r.facts['Жильцов без места'],0);
    expect(r.facts['Без закрытия: без места'],1);
    expect(r.facts['При закрытии: без места'],2);
    expect(r.facts['Всего без места при закрытии'],2);
    expect(r.facts['Переносов вне профиля'],1);
    expect(r.facts['Нарушения правил'],0);
    expect(s.stays['a1']!.personId,p.id);
    expect(s.model.rooms.first.repair,isFalse);
    expect(s.extra,isEmpty);expect(s.version,0);
    expect(jsonEncode(r.cloudPayload),isNot(contains('PRIVATE')));
  });
  test('closure only; unsupported corpus/date fail closed',(){
    final r=e.compound(corpus:'П2',count:0);
    expect(r.facts['Новые сотрудники'],0);expect(r.facts['Всего без места при закрытии'],0);
    expect(e.compound(corpus:'П99',count:0).facts,isEmpty);
    expect(e.compound(corpus:'П2',count:0,afterForecast:DateTime(2030)).facts,isEmpty);
    expect(e.compound(corpus:'П2',count:2).facts,isEmpty);
  });
  test('strict new plan rejects write and cross-intent arguments',(){
    final valid=AssistantPlan(intent:AssistantIntent.scenario,closeCorpus:'П2',count:0,date:'next');
    expect(AssistantPlan.fromJson(valid.toJson()).closeCorpus,'П2');
    expect(executeAssistantPlan(e,valid).facts['Новые сотрудники'],0);
    for(final x in [
      {...valid.toJson(),'closeCorpus':'../../etc'},
      {...valid.toJson(),'intent':'confirm'},
      {...valid.toJson(),'intent':'briefing'},
      {...valid.toJson(),'sex':'М'},
      {...valid.toJson(),'count':-1},
    ]){expect(()=>AssistantPlan.fromJson(x),throwsFormatException);}
  });
  test('decision compares actual draft options without mutation',(){
    final date=DateTime(2026,12,12);
    final rows=[for(var i=0;i<2;i++)RotationRow(line:i+1,tab:'NEW'+i.toString(),name:'Synthetic',sex:p.sex,dept:p.dept,position:p.position,shift:p.shift,camp:p.camp,from:date,to:date.add(const Duration(days:15)),note:'новый')];
    final list=RotationList(fileName:'test',date:date,arrivals:rows,departures:[],columns:{});
    s.imported=list;
    s.draft=Allocator(s.model,s.stays).run(list);
    final before=s.draft;
    final r=e.decisions(target:'draft');
    expect(r.facts['Дефицит мест'],1);
    expect(r.facts['Можно дополнительно разместить'],1);
    expect(r.facts['Остаток дефицита'],0);
    expect(s.draft,same(before));expect(s.model.rooms[1].repair,isTrue);expect(s.stays.length,1);expect(s.version,0);
  });
}
