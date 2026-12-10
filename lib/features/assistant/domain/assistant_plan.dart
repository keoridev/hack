import 'package:app_base/features/admin/domain/camp_models.dart';
import 'assistant_engine.dart';

/// Model output is untrusted data, never executable code or an authority grant.
class AssistantPlan {
  const AssistantPlan({required this.intent, this.count, this.date,
    this.camp, this.sex, this.shift, this.department, this.position, this.category, this.closeCorpus});

  final AssistantIntent intent;
  final int? count;
  final String? date, camp, sex, shift, department, position, category, closeCorpus;

  static const fields = ['intent', 'count', 'date', 'camp', 'sex', 'shift',
    'department', 'position', 'category', 'closeCorpus'];

  static const schema = <String, Object>{
    'type': 'object',
    'additionalProperties': false,
    'required': fields,
    'properties': {
      'intent': {'type': 'string', 'enum': ['occupancy','forecast','draft','import','simulation','briefing','decisions','scenario','reports','unknown'], 'description': 'Choose simulation for any hypothetical additional arrival or changed group size, even if the question mentions available beds. Occupancy is current state only.'},
      'count': {'anyOf': [{'type': 'null'}, {'type': 'integer'}], 'description': 'Explicit number of additional arrivals, otherwise null.'},
      'date': {'anyOf': [{'type': 'null'}, {'type': 'string'}], 'description': 'next or explicit YYYY-MM-DD; null when not specified.'},
      'camp': {'anyOf': [{'type': 'null'}, {'type': 'string', 'enum': [kPioneer, kCamp2700]}], 'description': 'Explicit camp only, otherwise null.'},
      'sex': {'anyOf': [{'type': 'null'}, {'type': 'string', 'enum': ['М', 'Ж']}], 'description': 'Explicit sex only, otherwise null.'},
      'shift': {'anyOf': [{'type': 'null'}, {'type': 'string', 'enum': ['Дневная', 'Ночная']}], 'description': 'Explicit shift only, otherwise null.'},
      'department': {'anyOf': [{'type': 'null'}, {'type': 'string'}], 'description': 'Explicit department only, not inferred from occupation.'},
      'position': {'anyOf': [{'type': 'null'}, {'type': 'string'}], 'description': 'Explicit occupation in singular nominative Russian; otherwise null.'},
      'closeCorpus': {'anyOf': [{'type': 'null'}, {'type': 'string'}], 'description': 'Building for hypothetical closure, e.g. П2 or Л1, otherwise null.'},
      'category': {'anyOf': [{'type': 'null'}, {'type': 'string'}], 'description': 'Explicit staff category only; never infer from occupation.'},
    },
  };

  factory AssistantPlan.fromJson(Object? value) {
    if (value is! Map || value.length != fields.length ||
        fields.any((f) => !value.containsKey(f))) {
      throw const FormatException('Invalid plan shape');
    }
    final intent = AssistantIntent.values.where((i) => i.name == value['intent']).firstOrNull;
    if (intent == null) throw const FormatException('Invalid intent');
    final count = value['count'];
    if (count != null && (count is! int || count < (intent==AssistantIntent.scenario?0:1) || count > 200)) {
      throw const FormatException('Invalid count');
    }
    String? text(String field) {
      final v = value[field];
      if (v == null) return null;
      if (v is! String || v.trim().isEmpty || v.length > 120 ||
          v.contains('\n') || v.contains('\r')) throw const FormatException('Invalid parameter');
      return v.trim();
    }
    final date = text('date');
    if (date != null && date != 'next' && !(intent==AssistantIntent.decisions&&date=='draft') && !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date)) {
      throw const FormatException('Invalid date format');
    }
    final camp = text('camp');
    final sex = text('sex');
    final shift = text('shift');
    if (camp != null && camp != kPioneer && camp != kCamp2700 ||
        sex != null && sex != 'М' && sex != 'Ж' ||
        shift != null && shift != 'Дневная' && shift != 'Ночная') {
      throw const FormatException('Invalid profile enum');
    }
    final department = text('department'), position = text('position'), category = text('category');
    final closeCorpus=text('closeCorpus');
    if(closeCorpus!=null&&!RegExp(r'^[ПЛ][1-9][0-9]?$').hasMatch(closeCorpus))throw const FormatException('Invalid parameter');
    final scenario=intent==AssistantIntent.scenario;
    final group=intent==AssistantIntent.simulation||scenario;
    if((!group&&[count,camp,sex,shift,department,position,category].any((x)=>x!=null))||
       (!group&&intent!=AssistantIntent.decisions&&date!=null)||(!scenario&&closeCorpus!=null)||
       (scenario&&count==0&&[camp,sex,shift,department,position,category].any((x)=>x!=null))){
      throw const FormatException('Unexpected arguments');
    }
    return AssistantPlan(intent: intent, count: count as int?, date: date, camp: camp,
      sex: sex, shift: shift, department: department, position: position, category: category, closeCorpus:closeCorpus);
  }

  Map<String,Object?> toJson() => {'intent': intent.name, 'count': count, 'date': date,
    'camp': camp, 'sex': sex, 'shift': shift, 'department': department,
    'position': position, 'category': category, 'closeCorpus':closeCorpus};
}

String _day(DateTime d) => d.toIso8601String().split('T').first;
String _norm(String s) => s.trim().toLowerCase().replaceAll('ё', 'е');

bool _match(String value, String? query) {
  if (query == null) return true;
  final q = _norm(query), v = _norm(value);
  return v == q || (q.length >= 3 && v.contains(q));
}

/// Resolve only against the local directory. No roster or matching profiles
/// are uploaded. Refuse ambiguous, unsupported or missing assumptions.
AssistantReport executeAssistantPlan(AssistantEngine engine, AssistantPlan plan) {
  if(plan.intent==AssistantIntent.decisions)return engine.decisions(target:plan.date);
  final compound=plan.intent==AssistantIntent.scenario;
  if(plan.intent!=AssistantIntent.simulation&&!compound)return engine.report(plan.intent);
  final s = engine.store;
  if (s.loading || s.loadError != null) return engine.report(AssistantIntent.unknown);
  AssistantReport clarify(String detail) => AssistantReport(plan.intent,
    'Уточните сценарий', detail + ' Можно также воспользоваться формой «Что, если».', {});
  if(compound&&plan.closeCorpus==null)return clarify('Какой корпус предполагается закрыть?');
  if(plan.count==null)return clarify(compound?'Сколько новых сотрудников дополнительно заезжает (0 — только закрытие корпуса)?':'Сколько новых сотрудников (от 1 до 200)?');
  if (plan.date == null) return clarify('На какую дату выполнить расчёт? Укажите следующий учётный день или дату загруженной пересменки.');
  DateTime? forecast;
  if (plan.date != 'next') {
    for (final f in s.forecast) {
      if (_day(f.result.date) == plan.date) { forecast = f.result.date; break; }
    }
    if (forecast == null && plan.date != _day(s.appliedUntil.add(const Duration(days: 1)))) {
      return clarify('На указанную дату нет расчётной основы. Выберите следующую учётную дату или загруженную пересменку.');
    }
  }
  if(compound&&plan.count==0)return engine.compound(corpus:plan.closeCorpus!,count:0,afterForecast:forecast);
  if (plan.camp == null || plan.sex == null || plan.shift == null ||
      (plan.department == null && plan.position == null && plan.category == null)) {
    return clarify('Укажите лагерь, пол, смену и подразделение или должность/категорию группы.');
  }
  final profiles = engine.profiles.where((p) => p.camp == plan.camp && p.sex == plan.sex &&
    p.shift == plan.shift && _match(p.dept, plan.department) &&
    _match(p.position, plan.position) && _match(p.category, plan.category)).toList();
  if (profiles.length != 1) {
    return clarify(profiles.isEmpty ? 'Такой профиль не найден в справочнике. Проверьте названия.'
      : 'Подходит несколько профилей. Уточните должность или категорию.');
  }
  return compound?engine.compound(corpus:plan.closeCorpus!,count:plan.count!,profile:profiles.single,afterForecast:forecast):engine.simulate(count:plan.count!,profile:profiles.single,afterForecast:forecast);
}
