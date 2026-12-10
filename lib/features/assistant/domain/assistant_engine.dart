import 'package:app_base/features/admin/domain/allocator.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/admin/state/admin_store.dart';

enum AssistantIntent { occupancy, forecast, draft, import, simulation, unknown }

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

AssistantIntent classifyQuestion(String question) {
  final q = question.toLowerCase().replaceAll('ё', 'е');
  if (RegExp(r'удали|подтверди|сохрани|отмени|назначь|пересели|измени|закрой|открой доступ').hasMatch(q)) return AssistantIntent.unknown;
  if (RegExp(r'что,? если|моделир|гипотет|дополнительн|новых сотрудник|приезжа|приед|сможем ли|хватит ли').hasMatch(q)) return AssistantIntent.simulation;
  if (RegExp(r'excel|xlsx|эксел|импорт|ошибк|таблиц').hasMatch(q)) return AssistantIntent.import;
  if (RegExp(r'черновик|почему|объясни|решени|результат рассел').hasMatch(q)) return AssistantIntent.draft;
  if (RegExp(r'прогноз|пересмен|будущ|риски|нехват|дефицит|завтра').hasMatch(q)) return AssistantIntent.forecast;
  if (RegExp(r'мест|занят|свобод|загрузк|состояни|кроват|лагер|ремонт').hasMatch(q)) return AssistantIntent.occupancy;
  return AssistantIntent.unknown;
}

int? arrivalCount(String question) {
  final matches = RegExp(r'(?<![\d.,-])(\d{1,3})\s*(?:новых\s+|дополнительных\s+)?(?:сотрудник|человек|чел\b|вахтовик|работник)', caseSensitive: false).allMatches(question).toList();
  if (matches.length != 1) return null;
  final n = int.tryParse(matches.single.group(1)!);
  return n != null && n >= 1 && n <= 200 ? n : null;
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
  const AssistantEngine(this.store);
  final AdminStore store;

  AssistantReport report(AssistantIntent intent) {
    if (store.loading || store.loadError != null) {
      return AssistantReport(AssistantIntent.unknown, 'Данные недоступны', 'Дождитесь загрузки лагеря.', {});
    }
    switch (intent) {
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
          'Доступны свободные места, прогноз, черновик, ошибки Excel и сценарий заезда. Помощник не изменяет данные.', {});
    }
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
