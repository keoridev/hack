import 'package:app_base/features/admin/domain/camp_models.dart';

String _d(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

class CampModel {
  CampModel({required this.rooms, required this.beds, required this.people}) {
    for (final b in beds) {
      bedsByRoom.putIfAbsent(b.roomId, () => []).add(b);
      bedById[b.id] = b;
    }
    for (final r in rooms) {
      roomById[r.id] = r;
    }
    _deriveRules();
  }

  final List<Room> rooms;
  final List<Bed> beds;
  final Map<String, Person> people;
  final Map<String, List<Bed>> bedsByRoom = {};
  final Map<String, Bed> bedById = {};
  final Map<String, Room> roomById = {};

  final Map<String, ({String corpus, int count})> rules = {};
  final Map<String, String> _loose = {};
  final Map<String, String> positionCategory = {};

  Room roomOf(String bedId) => roomById[bedById[bedId]!.roomId]!;

  static String key(String camp, String dept, String cat, String sex, String shift) =>
      '$camp|$dept|$cat|$sex|$shift';

  void _deriveRules() {
    final counts = <String, Map<String, int>>{};
    final loose = <String, Map<String, int>>{};
    for (final p in people.values) {
      if (p.isGuest) continue;
      positionCategory[p.position] = p.category;
    }
    for (final b in beds) {
      final p = people[b.fixedTab];
      if (p == null || p.isGuest) continue;
      final corpus = roomById[b.roomId]!.corpus;
      final k = key(p.camp, p.dept, p.category, p.sex, p.shift);
      (counts[k] ??= {})[corpus] = (counts[k]![corpus] ?? 0) + 1;
      final lk = '${p.camp}|${p.dept}|${p.sex}|${p.shift}';
      (loose[lk] ??= {})[corpus] = (loose[lk]![corpus] ?? 0) + 1;
    }
    for (final e in counts.entries) {
      final best = e.value.entries.reduce((a, b) => a.value >= b.value ? a : b);
      rules[e.key] = (corpus: best.key, count: e.value.values.fold(0, (a, b) => a + b));
    }
    for (final e in loose.entries) {
      _loose[e.key] = e.value.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    }
  }

  String categoryOf(String position) => positionCategory[position] ?? 'Рабочий';

  String corpusFor(Person p) {
    final r = rules[key(p.camp, p.dept, p.category, p.sex, p.shift)];
    if (r != null) return r.corpus;
    final l = _loose['${p.camp}|${p.dept}|${p.sex}|${p.shift}'];
    if (l != null) return l;
    if (p.female) return 'П3';
    if (p.camp == kCamp2700) return p.night ? 'Л2' : 'Л1';
    return p.category == 'ИТР' ? 'П1' : 'П2';
  }
}

class Allocator {
  Allocator(this.m, Map<String, Stay> stays, {Map<String, Person>? extra})
      : stays = Map.of(stays),
        people = {...m.people, ...?extra};

  final CampModel m;
  final Map<String, Stay> stays;
  final Map<String, Person> people;

  Person? personOf(Stay s) => people[s.personId];

  Iterable<Stay> staysInRoom(String roomId) =>
      (m.bedsByRoom[roomId] ?? const []).map((b) => stays[b.id]).whereType<Stay>();

  String? roomShift(String roomId) {
    for (final s in staysInRoom(roomId)) {
      final p = personOf(s);
      if (p != null && !p.isGuest) return p.shift;
    }
    return null;
  }

  String? _whyNot(Room r, Person p) {
    if (r.repair) return '${r.id}: на ремонте (правило 5)';
    if (p.female != r.female) {
      return p.female ? '${r.id}: не женский этаж (правило 4)' : '${r.id}: женский этаж (правило 4)';
    }
    final sh = roomShift(r.id);
    if (sh != null && sh != p.shift) {
      return '${r.id}: в комнате живёт ${sh == 'Ночная' ? 'ночная' : 'дневная'} смена (правило 2)';
    }
    return null;
  }

  List<Bed> candidates(Person p, String corpus) => [
        for (final r in m.rooms)
          if (r.camp == p.camp && r.corpus == corpus && _whyNot(r, p) == null)
            for (final b in m.bedsByRoom[r.id] ?? const <Bed>[])
              if (!stays.containsKey(b.id)) b,
      ];

  int _score(Bed b, Person p) {
    final inRoom = staysInRoom(b.roomId).toList();
    var s = 0;
    if (inRoom.isNotEmpty) s += 100;
    s += 20 * inRoom.where((x) => personOf(x)?.dept == p.dept).length;
    if (b.fixedTab == null) s += 5;
    return s;
  }

  Person personFromRow(RotationRow r) {
    final known = people[r.tab];
    if (known != null) return known;
    return Person(
      id: r.tab,
      name: r.name,
      sex: r.sex,
      dept: r.dept,
      position: r.position,
      category: m.categoryOf(r.position),
      camp: r.camp,
      shift: r.shift,
      isNew: true,
    );
  }

  AllocationResult run(RotationList list) {
    final date = list.date;
    final departed = <Departure>[];
    final returned = <Placement>[];
    final placed = <Placement>[];
    final noPlace = <NoPlace>[];
    final newPeople = <String, Person>{};

    stays.removeWhere((_, s) => personOf(s)?.isGuest == true && !s.to.isAfter(date));

    final departing = {for (final r in list.departures) r.tab};
    for (final r in list.departures) {
      final e = stays.entries.where((e) => e.value.personId == r.tab).firstOrNull;
      if (e != null) stays.remove(e.key);
      departed.add(Departure(person: personFromRow(r), bedId: e?.key));
    }

    final rest = <(RotationRow, Person, String?)>[];
    for (final r in list.arrivals) {
      final p = personFromRow(r);
      if (p.isNew) newPeople[p.id] = p;
      people[p.id] = p;
      if (stays.values.any((s) => s.personId == p.id)) continue;
      final to = r.to ?? date.add(const Duration(days: 15));
      final own = m.beds.where((b) => b.isFixedFor(p.id)).firstOrNull;
      if (own != null) {
        final holder = stays[own.id];
        final room = m.roomById[own.roomId]!;
        if (holder == null && !room.repair) {
          final partner = own.fixedTab == p.id ? own.partnerTab : own.fixedTab;
          final why = [
            'Кровать ${own.id} закреплена за парой ${own.fixedTab}/${own.partnerTab} (правило 3)',
            if (partner != null && departing.contains(partner))
              'Сменщик $partner уезжает ${_d(date)} и освобождает её'
            else
              'Кровать свободна',
            '${p.dept}, ${p.category} · ${p.shift.toLowerCase()} смена → ${room.corpus}',
          ];
          stays[own.id] = Stay(bedId: own.id, personId: p.id, from: date, to: to, source: StaySource.ownBed, why: why);
          returned.add(Placement(person: p, bedId: own.id, why: why));
          continue;
        }
        rest.add((r, p, holder != null
            ? 'Своя кровать ${own.id} занята: ${personOf(holder)?.name ?? holder.personId}'
            : 'Своя кровать ${own.id} в комнате на ремонте (правило 5)'));
      } else {
        rest.add((r, p, null));
      }
    }

    while (rest.isNotEmpty) {
      rest.sort((a, b) => candidates(a.$2, m.corpusFor(a.$2)).length
          .compareTo(candidates(b.$2, m.corpusFor(b.$2)).length));
      final (row, p, note) = rest.removeAt(0);
      final corpus = m.corpusFor(p);
      final profile = p.female
          ? 'Женщина → женский этаж $corpus (правило 4 сильнее профиля)'
          : '${p.dept}, ${p.category} · ${p.shift.toLowerCase()} смена → $corpus (профиль)';
      final cands = candidates(p, corpus);
      if (cands.isEmpty) {
        noPlace.add(_noPlace(p, corpus, profile, note, date));
        continue;
      }
      cands.sort((a, b) {
        final c = _score(b, p).compareTo(_score(a, p));
        return c != 0 ? c : a.id.compareTo(b.id);
      });
      final bed = cands.first;
      final room = m.roomById[bed.roomId]!;
      final mates = staysInRoom(room.id).length;
      final why = [
        ?note,
        'Лагерь ${campShort(p.camp)}: работает там (правило 1)',
        profile,
        mates > 0
            ? 'В ${room.id} уже живёт ${p.shift == 'Ночная' ? 'ночная' : 'дневная'} смена: уплотняем, пустые комнаты бережём (правило 2)'
            : 'Комнат с той же сменой и свободной кроватью нет, занята пустая комната',
        if (p.isNew) 'Новый сотрудник: кровать за ним не закреплена',
      ];
      stays[bed.id] = Stay(
        bedId: bed.id,
        personId: p.id,
        from: date,
        to: row.to ?? date.add(const Duration(days: 15)),
        source: StaySource.algorithm,
        why: why,
      );
      placed.add(Placement(person: p, bedId: bed.id, why: why));
    }

    return AllocationResult(
      date: date,
      fileName: list.fileName,
      returned: returned,
      placed: placed,
      noPlace: noPlace,
      departed: departed,
      stays: stays,
      newPeople: newPeople,
    );
  }

  NoPlace _noPlace(Person p, String corpus, String profile, String? note, DateTime date) {
    final why = <String>[?note, profile];
    final blocked = <String>[];
    var free = 0;
    for (final r in m.rooms.where((r) => r.camp == p.camp && r.corpus == corpus)) {
      final bedsFree = (m.bedsByRoom[r.id] ?? const <Bed>[]).where((b) => !stays.containsKey(b.id)).length;
      if (bedsFree == 0) continue;
      free += bedsFree;
      final w = _whyNot(r, p);
      if (w != null) blocked.add(w);
    }
    if (free == 0) {
      why.add('В $corpus нет свободных кроватей');
    } else {
      why.add('Свободно в $corpus: $free, но не подходят: ${blocked.take(4).join('; ')}');
    }
    why.add('Правило 6: наугад не селим, решение за комендантом');

    final options = <String>[];
    for (final r in m.rooms.where((r) => r.camp == p.camp && r.corpus == corpus && r.repair && r.female == p.female)) {
      options.add('Снять с ремонта ${r.id} (${r.places} места)');
    }
    final other = <String, int>{};
    for (final r in m.rooms.where((r) => r.camp == p.camp && r.corpus != corpus && r.corpus != 'П4')) {
      if (_whyNot(r, p) != null) continue;
      final f = (m.bedsByRoom[r.id] ?? const <Bed>[]).where((b) => !stays.containsKey(b.id)).length;
      if (f > 0) other[r.corpus] = (other[r.corpus] ?? 0) + f;
    }
    for (final e in other.entries.take(2)) {
      options.add('Исключение: ${e.key}, свободно ${e.value} (с причиной в журнале)');
    }
    DateTime? soon;
    for (final r in m.rooms.where((r) => r.camp == p.camp && r.corpus == corpus && !r.repair && r.female == p.female)) {
      final sh = roomShift(r.id);
      final inRoom = staysInRoom(r.id).toList();
      if (sh != null && sh != p.shift && inRoom.length > 1) continue;
      for (final s in inRoom) {
        if (s.to.isAfter(date) && (soon == null || s.to.isBefore(soon))) soon = s.to;
      }
    }
    if (soon != null) options.add('Сдвинуть заезд на ${_d(soon)}: освобождается кровать в $corpus');
    return NoPlace(person: p, corpus: corpus, why: why, options: options);
  }
}
