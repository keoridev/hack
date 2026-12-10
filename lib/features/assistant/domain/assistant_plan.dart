import 'package:app_base/features/admin/domain/camp_models.dart';
import 'assistant_engine.dart';

/// Model output is untrusted data, never executable code or an authority grant.
class AssistantPlan {
  const AssistantPlan({required this.intent, this.count, this.date,
    this.camp, this.sex, this.shift, this.department, this.position, this.category});

  final AssistantIntent intent;
  final int? count;
  final String? date, camp, sex, shift, department, position, category;

  static const fields = ['intent', 'count', 'date', 'camp', 'sex', 'shift',
    'department', 'position', 'category'];

  static const schema = <String, Object>{
    'type': 'object',
    'additionalProperties': false,
    'required': fields,
    'properties': {
      'intent': {'type': 'string', 'enum': ['occupancy','forecast','draft','import','simulation','unknown'], 'description': 'Choose simulation for any hypothetical additional arrival or changed group size, even if the question mentions available beds. Occupancy is current state only.'},
      'count': {'anyOf': [{'type': 'null'}, {'type': 'integer'}], 'description': 'Explicit number of additional arrivals, otherwise null.'},
      'date': {'anyOf': [{'type': 'null'}, {'type': 'string'}], 'description': 'next or explicit YYYY-MM-DD; null when not specified.'},
      'camp': {'anyOf': [{'type': 'null'}, {'type': 'string', 'enum': [kPioneer, kCamp2700]}], 'description': 'Explicit camp only, otherwise null.'},
      'sex': {'anyOf': [{'type': 'null'}, {'type': 'string', 'enum': ['М', 'Ж']}], 'description': 'Explicit sex only, otherwise null.'},
      'shift': {'anyOf': [{'type': 'null'}, {'type': 'string', 'enum': ['Дневная', 'Ночная']}], 'description': 'Explicit shift only, otherwise null.'},
      'department': {'anyOf': [{'type': 'null'}, {'type': 'string'}], 'description': 'Explicit department only, not inferred from occupation.'},
      'position': {'anyOf': [{'type': 'null'}, {'type': 'string'}], 'description': 'Explicit occupation in singular nominative Russian; otherwise null.'},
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
    if (count != null && (count is! int || count < 1 || count > 200)) {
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
    if (date != null && date != 'next' && !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date)) {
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
    if (intent != AssistantIntent.simulation &&
        [count,date,camp,sex,shift,department,position,category].any((x) => x != null)) {
      throw const FormatException('Unexpected arguments');
    }
    return AssistantPlan(intent: intent, count: count as int?, date: date, camp: camp,
      sex: sex, shift: shift, department: department, position: position, category: category);
  }

  Map<String,Object?> toJson() => {'intent': intent.name, 'count': count, 'date': date,
    'camp': camp, 'sex': sex, 'shift': shift, 'department': department,
    'position': position, 'category': category};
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
  if (plan.intent != AssistantIntent.simulation) return engine.report(plan.intent);
  final s = engine.store;
  if (s.loading || s.loadError != null) return engine.report(AssistantIntent.unknown);
  AssistantReport clarify(String detail) => AssistantReport(AssistantIntent.simulation,
    'Уточните сценарий', detail + ' Можно также воспользоваться формой «Что, если».', {});
  if (plan.count == null) return clarify('Сколько новых сотрудников (от 1 до 200)?');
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
  return engine.simulate(count: plan.count!, profile: profiles.single, afterForecast: forecast);
}
