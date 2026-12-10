import 'package:app_base/features/admin/domain/allocator.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:app_base/features/admin/domain/decision_engine.dart';
import 'package:app_base/features/reports/domain/report.dart';
import 'package:app_base/features/reports/state/reports_store.dart';

enum AssistantIntent { occupancy, forecast, draft, import, simulation, briefing, decisions, scenario, reports, unknown }

class AssistantReport {
  AssistantReport(this.intent, this.title, this.detail, Map<String, int> facts)
      : facts = Map.unmodifiable(facts);
  final AssistantIntent intent;
  final String title;
  final String detail;
  final Map<String, int> facts;
  // Only fixed metric labels, counts and intent. Never pass question or detail.
  Map<String, Object> get cloudPayload => {'intent': intent.name, 'metrics': facts};
}

String _date(DateTime d) => d.toIso8601String().split('T').first;

Map<String, int> _allocationFacts(AllocationResult r) => {
  'На свою кровать': r.returned.length,
  'Подобраны места': r.placed.length,
  'Без места': r.noPlace.length,
  'Требуют уточнения': r.noPlace.where((n) => n.requiresClarification).length,
  'Требуют проверки': [...r.returned, ...r.placed].where((p) => p.requiresReview).length,
  'Выездов в списке': r.departed.length,
};

String _reasons(AllocationResult r) {
  final counts = <String, int>{};
  for (final n in r.noPlace) {
    counts.update(n.reason, (v) => v + 1, ifAbsent: () => 1);
  }
  if (counts.isEmpty) return 'Неразмещённых записей нет.';
  final entries = counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  return entries.take(6).map((e) => e.value.toString() + ' × ' + e.key).join('\n');
}

/// Read-only facade: no confirmation, importing, PINs or store writes.
class AssistantEngine {
  const AssistantEngine(this.store,{this.reports});
  final AdminStore store;
  final ReportsStore? reports;

  AssistantReport report(AssistantIntent intent) {
    if (store.loading || store.loadError != null) {
      return AssistantReport(AssistantIntent.unknown, 'Данные недоступны', 'Дождитесь загрузки лагеря.', {});
    }
    switch (intent) {
      case AssistantIntent.briefing: return briefing();
      case AssistantIntent.decisions: return decisions();
      case AssistantIntent.reports: return reportInbox();
      case AssistantIntent.scenario: return AssistantReport(intent,'Уточните сценарий','Укажите корпус, дату и дополнительную группу, если она планируется.',{});
      case AssistantIntent.occupancy:
        final c = store.count();
        return AssistantReport(intent, 'Состояние лагерей',
          'Учётное расселение, последняя применённая дата: ' + _date(store.appliedUntil) +
          '. Свободные места не равны местам, подходящим конкретной группе.',
          {'Всего мест': c.total, 'Занято': c.busy, 'Свободно': c.free,
          'На ремонте (незанятые)': c.repair,
          'Свободно в Пионерском': store.count(camp: kPioneer).free,
          'Свободно в 2700': store.count(camp: kCamp2700).free,
          'Нарушения правил': store.violations.length});
      case AssistantIntent.forecast:
        final rs = store.forecast.map((f) => f.result).toList();
        if (rs.isEmpty) return AssistantReport(intent, 'Нет прогноза', 'Нет рассчитанных пересменок.', {});
        return AssistantReport(intent, 'Прогноз пересменок',
          'По существующим спискам, без учёта незагруженных событий.\n' +
          rs.map((r) => _date(r.date) + ': без места ' + r.noPlace.length.toString() +
            ', размещено ' + (r.returned.length + r.placed.length).toString()).join('\n'),
          {'Пересменок': rs.length, 'Пересменок с нехваткой': rs.where((r) => r.noPlace.isNotEmpty).length,
          'Неразмещённых записей': rs.fold<int>(0, (n, r) => n + r.noPlace.length)});
      case AssistantIntent.draft:
        final r = store.draft;
        if (r == null) return AssistantReport(intent, 'Нет черновика', 'Сначала рассчитайте расселение в разделе «Пересменка».', {});
        return AssistantReport(intent, 'Решение движка · ' + _date(r.date),
          'Неподтверждённый черновик.\n' + _reasons(r), _allocationFacts(r));
      case AssistantIntent.import:
        final r = store.imported;
        if (r == null) return AssistantReport(intent, 'Нет открытого импорта', 'Загрузите Excel в разделе «Пересменка».', {});
        return AssistantReport(intent, 'Проверка Excel',
          r.blocked ? 'Есть блокирующие ошибки. Подтверждение недоступно.' : 'Блокирующих ошибок нет. Проверьте предупреждения.',
          {'Заезд': r.arrivals.length, 'Выезд': r.departures.length, 'Задержано строк': r.held.length,
          'Блокирующих ошибок': r.issues.where((i) => i.level == IssueLevel.block).length,
          'Предупреждений': r.issues.where((i) => i.level == IssueLevel.warn).length});
      case AssistantIntent.simulation:
        return AssistantReport(intent, 'Нужны параметры сценария',
          'Выберите профиль группы, базовое расселение и количество сотрудников в блоке «Что, если».', {});
      case AssistantIntent.unknown:
        return AssistantReport(intent, 'Уточните запрос',
          'Могу подготовить брифинг, сравнить решения, разобрать заявки, проверить Excel или смоделировать заезд и закрытие корпуса. Данные не изменяю.', {});
    }
  }


  AssistantReport reportInbox() {
    final source=reports;
    if(source==null||!source.online)return AssistantReport(AssistantIntent.reports,'Заявки недоступны',
      'Нет подтверждённой связи с источником заявок. Отсутствие данных не означает отсутствие проблем.',{});
    final open=source.reports.where((r)=>r.status!=ReportStatus.done).toList();
    final priority=open.where((r)=>[ReportCategory.water,ReportCategory.power,ReportCategory.heat].contains(r.category)).length;
    final groups=<(String,ReportCategory),int>{};
    for(final r in open){
      final place=r.place.trim().split(',').first.trim();
      if(place.isNotEmpty)groups.update((place,r.category),(n)=>n+1,ifAbsent:()=>1);
    }
    final repeated=groups.values.where((n)=>n>1).length;
    return AssistantReport(AssistantIntent.reports,'Разбор заявок',[
      'По последнему полученному списку. Приоритет предварительный, без анализа текста и вложений.',
      if(priority>0)'Сначала проверьте воду, электричество и отопление: $priority открытых заявок.',
      if(repeated>0)'Проверьте $repeated групп повторных заявок по месту и категории: возможна общая причина.',
      if(open.isEmpty)'В полученном списке нет открытых заявок.',
      for(final c in ReportCategory.values)if(open.any((r)=>r.category==c))
        (kReportCategoryRu[c]??c.name)+': '+open.where((r)=>r.category==c).length.toString(),
    ].join('\n'),{'Открыто':open.length,'Новые':open.where((r)=>r.status==ReportStatus.sent).length,'Проверить в первую очередь':priority,'Групп повторов':repeated});
  }

  AssistantReport briefing(){
    if(store.loading||store.loadError!=null)return report(AssistantIntent.unknown);
    final rows=store.forecast.map((f)=>f.result).toList()..sort((a,b)=>a.date.compareTo(b.date));
    bool risky(AllocationResult r)=>r.noPlace.isNotEmpty||[...r.returned,...r.placed].any((p)=>p.requiresReview);
    final risk=rows.where(risky).firstOrNull,next=rows.firstOrNull;
    final violations=store.violations.length,access=store.onSiteWithoutAccess.length;
    final imp=store.imported,draft=store.draft;
    final held=imp?.held.length??0,blocks=imp?.issues.where((i)=>i.level==IssueLevel.block).length??0;
    final inbox=reportInbox();
    final lines=<String>['Учётное состояние на '+_date(store.appliedUntil)+'. Прогноз условен; заявки — по последнему доступному списку.'];
    var n=0;
    void action(String text){lines.add((++n).toString()+'. '+text);}
    if(violations>0)action('Устраните $violations нарушений правил размещения. Проверьте номерной фонд.');
    if((inbox.facts['Проверить в первую очередь']??0)>0)action('Сначала проверьте заявки на воду, электричество и отопление.');
    if(blocks>0||held>0)action('Исправьте Excel: блокирующих ошибок $blocks, задержанных строк $held.');
    if(draft!=null&&risky(draft))action('Разберите текущий черновик на '+_date(draft.date)+' до подтверждения.');
    if(risk!=null)action('Подготовьте решение к '+_date(risk.date)+': без места '+risk.noPlace.length.toString()+', требуют проверки '+[...risk.placed,...risk.returned].where((p)=>p.requiresReview).length.toString()+'.');
    if(access>0)action('Проверьте выдачу доступа $access проживающим без выданного доступа или кода.');
    if(inbox.facts.isEmpty)action('Проверьте соединение с заявками: их состояние неизвестно.');
    else if((inbox.facts['Открыто']??0)>0)action('Разберите открытые заявки: '+inbox.facts['Открыто'].toString()+'.');
    if(next!=null)lines.add('Ближайшая пересменка: '+_date(next.date)+', заезд '+(next.placed.length+next.returned.length+next.noPlace.length).toString()+', выездов в списке '+next.departed.length.toString()+'.');
    else lines.add('Будущих рассчитанных пересменок нет; загрузите список ОК.');
    if(n==0)lines.add('По доступным источникам срочных действий не выявлено.');
    return AssistantReport(AssistantIntent.briefing,'План работы коменданта',lines.join('\n'),{
      'Нарушения правил':violations,'Свободные места':store.count().free,'Без доступа':access,
      'Проблемные пересменки':rows.where(risky).length,'Блокирующие ошибки Excel':blocks,'Задержано строк':held,
      if(inbox.facts.containsKey('Открыто'))'Открытые заявки':inbox.facts['Открыто']!,
    });
  }

  AssistantReport decisions({String? target}){
    if(store.loading||store.loadError!=null)return report(AssistantIntent.unknown);
    const engine=DecisionEngine();
    final draft=store.draft,imp=store.imported;
    DecisionFrame? frame;
    var origin='Прогноз';
    if(draft!=null&&imp!=null&&!imp.blocked&&
        (target=='draft'||target==_date(draft.date)||(target==null&&draft.noPlace.isNotEmpty))){
      frame=engine.frame(store.model,imp,draft,store.people);origin='Текущий черновик';
    }else if(target=='draft'){
      return AssistantReport(AssistantIntent.decisions,'Нет черновика','Сначала рассчитайте пересменку.',{});
    }else{
      final rows=store.forecast.map((f)=>f.result).toList()..sort((a,b)=>a.date.compareTo(b.date));
      final selected=target=='next'?rows.firstOrNull:target==null?(rows.where((r)=>r.noPlace.isNotEmpty).firstOrNull??rows.firstOrNull):rows.where((r)=>_date(r.date)==target).firstOrNull;
      if(selected!=null){
        final list=store.demoPlanningLists.where((l)=>l.date==selected.date).firstOrNull;
        if(list==null)return AssistantReport(AssistantIntent.decisions,'Нет списка ОК','Нет исходного списка для выбранной даты.',{});
        final dir=<String,Person>{...store.people};
        for(final r in rows){dir.addAll(r.newPeople);if(r.date==selected.date)break;}
        frame=engine.frame(store.model,list,selected,dir);
      }else if(target==null&&draft!=null&&imp!=null&&!imp.blocked){
        frame=engine.frame(store.model,imp,draft,store.people);origin='Текущий черновик';
      }
    }
    if(frame==null)return AssistantReport(AssistantIntent.decisions,'Нет расчётной основы','Выберите дату загруженной пересменки или подготовьте черновик.',{});
    final f=frame;
    final audit=Allocator(store.model,f.result.stays,extra:f.directory).audit();
    if(audit.isNotEmpty)return AssistantReport(AssistantIntent.decisions,'Сначала исправьте нарушения','Исходное размещение не прошло аудит: '+audit.length.toString()+'. Безопасный вариант не предлагается.',{'Нарушения':audit.length});
    final options=engine.alternatives(store.model,f);
    final lines=<String>['$origin на '+_date(f.result.date)+'. Подтверждённые жильцы не перемещаются.'];
    if(f.clarification>0)lines.add('Сначала уточните '+f.clarification.toString()+' записей: нехватка мест и ошибки данных — разные проблемы.');
    if(f.shortage==0)lines.add('Дефицита мест в этом расчёте нет.');
    else if(options.isEmpty)lines.add('В пределах проверенных альтернатив безопасного улучшения не найдено. Проверьте данные, даты заезда и ремонт.');
    else{
      for(final (i,o) in options.take(3).indexed){
        lines.add((i+1).toString()+'. '+o.title+': дополнительно размещено '+o.resolved.toString()+', остаток дефицита '+o.remaining.toString()+', переносов '+o.moves.toString()+'.'+
          (o.kind==DecisionKind.repair?' Только после подтверждения окончания ремонта.':'')+
          (o.kind==DecisionKind.exception?' Требуется согласование исключения из мягкого профиля.':''));
      }
      lines.add('Первый вариант лучший среди проверенных по числу размещённых, затем по минимуму переносов. Глобальный оптимум не гарантируется.');
    }
    return AssistantReport(AssistantIntent.decisions,'Варианты решения · '+_date(f.result.date),lines.join('\n'),{
      'Дефицит мест':f.shortage,'Требуют уточнения':f.clarification,'Проверено полезных вариантов':options.length,
      if(options.isNotEmpty)'Можно дополнительно разместить':options.first.resolved,
      if(options.isNotEmpty)'Остаток дефицита':options.first.remaining,
      if(options.isNotEmpty)'Переносов':options.first.moves,
    });
  }

  /// Simulate building closure in a copied snapshot. Existing residents
  /// are assigned first, without moving anyone outside the affected building.
  AssistantReport compound({required String corpus,required int count,Person? profile,DateTime? afterForecast}){
    AssistantReport invalid(String detail)=>AssistantReport(AssistantIntent.scenario,'Уточните сценарий',detail,{});
    if(store.loading||store.loadError!=null)return report(AssistantIntent.unknown);
    if(count<0||count>200||count>0&&(profile==null||profile.isGuest||!profiles.any((p)=>profileLabel(p)==profileLabel(profile))))return invalid('Нужна однородная группа 1–200 или 0 для закрытия без нового заезда.');
    final rooms=store.model.rooms.where((r)=>r.corpus==corpus).toList();
    if(rooms.isEmpty||rooms.map((r)=>r.camp).toSet().length!=1)return invalid('Укажите однозначный существующий корпус.');
    final extra=<String,Person>{...store.extra};
    var state=store.stays;
    var date=store.appliedUntil.add(const Duration(days:1));
    if(afterForecast!=null){
      final rows=store.forecast.map((f)=>f.result).toList()..sort((a,b)=>a.date.compareTo(b.date));
      final selected=rows.where((r)=>r.date==afterForecast).firstOrNull;
      if(selected==null)return invalid('На эту дату нет расчётной основы.');
      for(final r in rows){extra.addAll(r.newPeople);if(r.date==selected.date)break;}
      state=selected.stays;date=selected.date;
    }
    final directory={...store.model.people,...extra};
    final baseline=<String,Stay>{for(final e in state.entries)
      if(!(directory[e.value.personId]?.isGuest==true&&!e.value.to.isAfter(date)))
        e.key:Stay(bedId:e.value.bedId,personId:e.value.personId,from:e.value.from,to:e.value.to,source:e.value.source,why:List.of(e.value.why))};
    if(Allocator(store.model,baseline,extra:extra).audit().isNotEmpty)return invalid('Исходное размещение содержит нарушения. Сначала устраните их.');
    final affected=baseline.values.where((s)=>store.model.roomOf(s.bedId).corpus==corpus).toList();
    if(affected.any((s)=>!s.to.isAfter(date)))return invalid('Есть жильцы с прошедшей датой выезда. Уточните их статус, прежде чем моделировать закрытие.');
    final closed=CampModel(rooms:[for(final r in store.model.rooms)Room(id:r.id,corpus:r.corpus,camp:r.camp,floor:r.floor,places:r.places,female:r.female,repair:r.repair||r.corpus==corpus)],
      beds:List.of(store.model.beds),people:Map.of(store.model.people));
    final remaining=Map<String,Stay>.of(baseline);
    for(final s in affected){remaining.remove(s.bedId);}
    final move=Allocator(closed,remaining,extra:extra);
    var relocated=0,exceptions=0;
    final displaced=<Stay>[];
    for(final old in affected..sort((a,b)=>a.personId.compareTo(b.personId))){
      final p=directory[old.personId]!;
      final corpora=closed.roomsByCamp[p.camp]?.map((r)=>r.corpus).toSet().toList()??<String>[];
      corpora.removeWhere((c)=>c==corpus||(!p.isGuest&&c=='П4'));
      corpora.sort((a,b){
        final pa=a==closed.corpusFor(p)?0:1,pb=b==closed.corpusFor(p)?0:1;
        return pa==pb?a.compareTo(b):pa.compareTo(pb);
      });
      final candidates=[for(final c in corpora)...move.candidates(p,c)];
      if(candidates.isEmpty){displaced.add(old);continue;}
      final bed=candidates.first;
      if(closed.roomOf(bed.id).corpus!=closed.corpusFor(p))exceptions++;
      move.put(Stay(bedId:bed.id,personId:p.id,from:old.from,to:old.to,source:old.source,why:List.of(old.why)));
      relocated++;
    }
    final arrivals=<RotationRow>[];
    var serial=0;
    for(var i=0;i<count;i++){
      String id;
      do{id='__copilot_scenario_'+(serial++).toString();}while(directory.containsKey(id)||extra.containsKey(id)||store.model.pinnedBed.containsKey(id));
      final p=profile!;
      final synthetic=Person(id:id,name:'Сценарий',sex:p.sex,dept:p.dept,position:p.position,category:p.category,camp:p.camp,shift:p.shift,isNew:true);
      extra[id]=synthetic;
      arrivals.add(RotationRow(line:i+1,tab:id,name:synthetic.name,sex:p.sex,dept:p.dept,position:p.position,shift:p.shift,camp:p.camp,from:date,to:date.add(const Duration(days:15)),note:'новый'));
    }
    AllocationResult run(CampModel m,Map<String,Stay> stays)=>Allocator(m,stays,extra:extra).run(RotationList(fileName:'assistant-scenario',date:date,arrivals:arrivals,departures:[],columns:{}));
    final normal=run(store.model,baseline),changed=run(closed,move.stays);
    final audit=Allocator(closed,changed.stays,extra:{...extra,...changed.newPeople}).audit();
    final baseMissing=normal.noPlace.length,newMissing=changed.noPlace.length,unplaced=displaced.length;
    final basePlaced=normal.placed.length+normal.returned.length,newPlaced=changed.placed.length+changed.returned.length;
    if(audit.isNotEmpty||basePlaced+baseMissing!=count||newPlaced+newMissing!=count||relocated+unplaced!=affected.length)
      return invalid('Сценарий не прошёл внутреннюю проверку. Результат не используется.');
    return AssistantReport(AssistantIntent.scenario,'Закрытие корпуса $corpus · '+_date(date),[
      'Расчёт на '+_date(date)+': '+(afterForecast==null?'следующий учётный день':'после загруженной пересменки')+'. Закрытие моделируется, а не выполняется.',
      'Без закрытия: из $count новых сотрудников размещено $basePlaced, без места $baseMissing.',
      'С закрытием: необходимо переселить '+affected.length.toString()+' жильцов, найдено мест для $relocated, без места $unplaced. Затем размещено $newPlaced из $count новых сотрудников.',
      if(exceptions>0)'Переносов вне мягкого профиля корпуса: $exceptions. Требуется согласование.',
      if(unplaced>0||newMissing>0)'Не закрывайте корпус до согласования дополнительных мест; это неполное решение.',
      if(unplaced==0&&newMissing==0)'В модели найдены места всем. Перед реальным закрытием проверьте актуальность данных и согласуйте перемещения.',
      'Приоритет — существующие жильцы. Будущие незагруженные события не моделируются; глобальный оптимум не гарантирован.',
      if(count>0)'Группа: '+profileLabel(profile!)+'; 15 дней.',
    ].join('\n'),{
      'Кроватей в закрываемом корпусе':rooms.fold<int>(0,(n,r)=>n+(store.model.bedsByRoom[r.id]?.length??0)),
      'Жильцов к переселению':affected.length,'Жильцам найдены места':relocated,'Жильцов без места':unplaced,
      'Новые сотрудники':count,'Без закрытия: без места':baseMissing,'При закрытии: без места':newMissing,
      'Всего без места при закрытии':unplaced+newMissing,'Переносов вне профиля':exceptions,'Нарушения правил':audit.length,
    });
  }

  static String profileLabel(Person p) => [campShort(p.camp), p.dept, p.position, p.sex, p.shift, p.category].join(' · ');

  List<Person> get profiles {
    if (store.loading || store.loadError != null) return [];
    final unique = <String, Person>{};
    final a = Allocator(store.model, const <String, Stay>{});
    for (final p in store.model.people.values) {
      if (!p.isGuest && a.validPerson(p)) unique.putIfAbsent(profileLabel(p), () => p);
    }
    return unique.values.toList()..sort((a, b) => profileLabel(a).compareTo(profileLabel(b)));
  }

  /// Additional homogeneous NEW arrivals. Existing forecast is not reoptimized.
  AssistantReport simulate({required int count, required Person profile, DateTime? afterForecast}) {
    if (store.loading || store.loadError != null || count < 1 || count > 200 ||
        profile.isGuest || !profiles.any((p) => profileLabel(p) == profileLabel(profile))) {
      return report(AssistantIntent.simulation);
    }
    var baseline = store.stays;
    final extra = Map<String, Person>.of(store.extra);
    var date = store.appliedUntil.add(const Duration(days: 1));
    if (afterForecast != null) {
      var found = false;
      for (final f in store.forecast) {
        final r = f.result;
        if (r.date.isAfter(afterForecast)) break;
        extra.addAll(r.newPeople);
        if (r.date == afterForecast) {
          baseline = r.stays;
          date = r.date;
          found = true;
          break;
        }
      }
      if (!found) return AssistantReport(AssistantIntent.simulation, 'Прогноз изменился', 'Выберите актуальную дату.', {});
    }
    final copied = {for (final e in baseline.entries)
      e.key: Stay(bedId: e.value.bedId, personId: e.value.personId, from: e.value.from,
        to: e.value.to, source: e.value.source, why: List.of(e.value.why))};
    final occupied = copied.values.map((s) => s.personId).toSet();
    final rows = <RotationRow>[];
    var serial = 0;
    for (var i = 0; i < count; i++) {
      String id;
      do { id = '__assistant_preview_' + (serial++).toString(); }
      while (store.model.people.containsKey(id) || extra.containsKey(id) ||
        occupied.contains(id) || store.model.pinnedBed.containsKey(id));
      final p = Person(id: id, name: 'Сценарий', sex: profile.sex, dept: profile.dept,
        position: profile.position, category: profile.category, camp: profile.camp, shift: profile.shift, isNew: true);
      extra[id] = p;
      rows.add(RotationRow(line: i + 1, tab: id, name: p.name, sex: p.sex, dept: p.dept,
        position: p.position, shift: p.shift, camp: p.camp, from: date,
        to: date.add(const Duration(days: 15)), note: 'новый'));
    }
    final r = Allocator(store.model, copied, extra: extra).run(RotationList(
      fileName: 'assistant-preview', date: date, arrivals: rows, departures: [], columns: {}));
    final audit = Allocator(store.model, r.stays, extra: {...extra, ...r.newPeople}).audit();
    return AssistantReport(AssistantIntent.simulation, 'Сценарий · ' + _date(date),
      (afterForecast == null ? 'Следующий учётный день, без иных заездов и выездов.' :
        'После рассчитанной пересменки, без её переоптимизации.') +
      '\nПрофиль: ' + profileLabel(profile) + '. Новые сотрудники на 15 дней. Это прогноз, не назначение мест.\n' + _reasons(r),
      {'Дополнительно заезжают': count, 'Подобраны места': r.returned.length + r.placed.length,
        'Без места': r.noPlace.length, 'Требуют проверки': [...r.returned, ...r.placed].where((p) => p.requiresReview).length,
        'Нарушений в итоговом сценарии': audit.length});
  }
}
