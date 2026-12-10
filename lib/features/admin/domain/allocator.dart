import 'dart:math' as math;

import 'package:app_base/features/admin/domain/camp_models.dart';

String _d(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

String _shiftWord(String s) => s == 'Ночная' ? 'ночная' : 'дневная';
String _shiftGen(String s) => s == 'Ночная' ? 'ночной' : 'дневной';

/// Services whose workers live on the 1st floor of П3 (from the case data).
const _p3Depts = {'Транспорт', 'Хозслужба', 'Служба безопасности', 'Медслужба'};

/// Static camp structure, indexes and the corpus rule table derived from who lives where.
class CampModel {
  CampModel({required this.rooms, required this.beds, required this.people}) {
    for (final b in beds) {
      bedsByRoom.putIfAbsent(b.roomId, () => []).add(b);
      bedById[b.id] = b;
      if (b.fixedTab != null) pinnedBed[b.fixedTab!] = b;
      if (b.partnerTab != null) pinnedBed.putIfAbsent(b.partnerTab!, () => b);
    }
    for (final r in rooms) {
      roomById[r.id] = r;
      roomsByZone.putIfAbsent('${r.camp}|${r.corpus}', () => []).add(r);
      roomsByCamp.putIfAbsent(r.camp, () => []).add(r);
    }
    _deriveRules();
  }

  final List<Room> rooms;
  final List<Bed> beds;
  final Map<String, Person> people;
  final Map<String, List<Bed>> bedsByRoom = {};
  final Map<String, Bed> bedById = {};
  final Map<String, Room> roomById = {};

  /// camp|corpus → rooms. Candidate search looks only here, not at all 250 rooms.
  final Map<String, List<Room>> roomsByZone = {};
  final Map<String, List<Room>> roomsByCamp = {};

  /// Personnel number → the bed pinned to that person or their shift partner (rule 3).
  final Map<String, Bed> pinnedBed = {};

  /// (camp|dept|category|sex|shift) → corpus, with the number of residents behind it.
  final Map<String, ({String corpus, int count})> rules = {};
  final Map<String, String> _loose = {};
  final Map<String, String> positionCategory = {};

  Room roomOf(String bedId) => roomById[bedById[bedId]!.roomId]!;

  List<Room> zone(String camp, String corpus) => roomsByZone['$camp|$corpus'] ?? const [];

  bool campHasWomenFloor(String camp) => (roomsByCamp[camp] ?? const []).any((r) => r.female);

  static String key(String camp, String dept, String cat, String sex, String shift) =>
      '$camp|$dept|$cat|$sex|$shift';

  void _deriveRules() {
    final counts = <String, Map<String, int>>{};
    final loose = <String, Map<String, int>>{};
    for (final p in people.values) {
      if (!p.isGuest) positionCategory[p.position] = p.category;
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

  String categoryOf(String position) {
    final known = positionCategory[position];
    if (known != null) return known;
    final l = position.toLowerCase();
    if (l.contains('инженер') ||
        l.contains('начальник') ||
        l.contains('руковод') ||
        l.contains('директор') ||
        l.contains('главн') ||
        l.contains('мастер') ||
        l.contains('геолог') ||
        l.contains('маркшейдер') ||
        l.contains('технолог') ||
        l.contains('механик') ||
        l.contains('энергетик') ||
        l.contains('специалист') ||
        l.contains('эколог')) {
      return 'ИТР';
    }
    return 'Рабочий';
  }

  String corpusFor(Person p) {
    if (p.female && p.camp == kPioneer) return 'П3';
    final r = rules[key(p.camp, p.dept, p.category, p.sex, p.shift)];
    if (r != null) return r.corpus;
    final l = _loose['${p.camp}|${p.dept}|${p.sex}|${p.shift}'];
    if (l != null) return l;
    if (p.camp == kCamp2700) return p.night ? 'Л2' : 'Л1';
    final dl = '${p.dept} ${p.position} ${p.category}'.toLowerCase();
    if (p.isGuest || dl.contains('гост') || dl.contains('подряд')) return 'П4';
    if (_p3Depts.contains(p.dept) ||
        dl.contains('трансп') ||
        dl.contains('хоз') ||
        dl.contains('ахч') ||
        dl.contains('безопасн') ||
        dl.contains('охран') ||
        dl.contains('мед')) {
      return 'П3';
    }
    return p.category == 'ИТР' ? 'П1' : 'П2';
  }
}

/// A broken rule found by [Allocator.audit].
class Violation {
  const Violation(this.rule, this.text);

  final int rule;
  final String text;
}

/// Allocator with hard rules 1–7 and the soft goals:
/// own bed first, then pack rooms of the same shift, then colleagues together.
///
/// Works on indexes kept up to date on every move:
/// person → bed, room → busy beds, room → shift. A placement is O(rooms in one
/// corpus), so 1000 arrivals take a few milliseconds.
class Allocator {
  Allocator(this.m, Map<String, Stay> stays, {Map<String, Person>? extra})
      : stays = Map.of(stays),
        people = {...m.people, ...?extra} {
    for (final s in this.stays.values) {
      _index(s, 1);
    }
  }

  final CampModel m;
  final Map<String, Stay> stays;
  final Map<String, Person> people;

  final Map<String, String> bedOf = {}; // personId → bedId
  final Map<String, int> _busy = {}; // roomId → occupied beds
  final Map<String, int> _guestCount = {}; // roomId → guest residents
  final Map<String, Map<String, int>> _shifts = {}; // roomId → shift → residents
  final Map<String, Map<String, int>> _depts = {}; // roomId → department → residents

  void _index(Stay s, int d) {
    final roomId = m.bedById[s.bedId]?.roomId;
    if (roomId == null) return;
    if (d > 0) {
      bedOf[s.personId] = s.bedId;
    } else {
      bedOf.remove(s.personId);
    }
    _busy[roomId] = (_busy[roomId] ?? 0) + d;
    final p = people[s.personId];
    if (p?.isGuest == true) {
      final n = (_guestCount[roomId] ?? 0) + d;
      if (n <= 0) { _guestCount.remove(roomId); } else { _guestCount[roomId] = n; }
    }
    if (p != null) {
      final dp = _depts.putIfAbsent(roomId, () => {});
      dp[p.dept] = (dp[p.dept] ?? 0) + d;
    }
    if (p != null && !p.isGuest && p.shift.isNotEmpty) {
      final sh = _shifts.putIfAbsent(roomId, () => {});
      final n = (sh[p.shift] ?? 0) + d;
      if (n <= 0) {
        sh.remove(p.shift);
      } else {
        sh[p.shift] = n;
      }
    }
  }

  void put(Stay s) {
    final old = stays[s.bedId];
    if (old != null) _index(old, -1);
    final prev = bedOf[s.personId];
    if (prev != null && prev != s.bedId) remove(prev); // never two beds for one person
    stays[s.bedId] = s;
    _index(s, 1);
  }

  Stay? remove(String bedId) {
    final s = stays.remove(bedId);
    if (s != null) _index(s, -1);
    return s;
  }

  Person? personOf(Stay s) => people[s.personId];

  int busyIn(String roomId) => _busy[roomId] ?? 0;
  int bedsIn(String roomId) => m.bedsByRoom[roomId]?.length ?? 0;

  /// Shift a room "belongs" to: set by whoever lives there (rule 2).
  String? roomShift(String roomId, {String? except}) {
    final sh = _shifts[roomId];
    if (sh == null || sh.isEmpty) return null;
    if (except != null && bedOf[except] != null && people[except] != null && m.bedById[bedOf[except]]!.roomId == roomId) {
      final p = people[except]!;
      final rest = {...sh}..update(p.shift, (v) => v - 1, ifAbsent: () => 0);
      rest.removeWhere((_, v) => v <= 0);
      return rest.keys.firstOrNull;
    }
    return sh.keys.first;
  }

  bool validPerson(Person p) => _okSex(p.sex) && _okCamp(p.camp) && (p.isGuest || _okShift(p.shift));

  bool _zoneAllowed(Room r, Person p) =>
      (p.female ? r.female && r.corpus == 'П3' && r.floor == 2 : !r.female) &&
      (p.isGuest || r.camp != kCamp2700 || r.corpus == (p.night ? 'Л2' : 'Л1'));

  bool bedAllowed(Bed b, Person p) =>
      (b.fixedTab == null && b.partnerTab == null) || b.isFixedFor(p.id);

  bool partnerPresent(Person p) {
    final own = m.pinnedBed[p.id];
    final partner = own == null ? p.partner :
        (own.fixedTab == p.id ? own.partnerTab : own.fixedTab);
    return partner != null && partner != p.id && bedOf.containsKey(partner);
  }

  /// Rule 7: guests and rotation workers never share a room. Count unknown
  /// occupants as non-guests (audit separately reports unknown identities).
  /// Exclude the person's current stay when validating a draft bed in that room.
  bool roomTypeAllowed(Room r, Person p) {
    var guests = _guestCount[r.id] ?? 0;
    var busy = busyIn(r.id);
    final own = bedOf[p.id];
    if (own != null && m.bedById[own]?.roomId == r.id) {
      busy--;
      if (people[p.id]?.isGuest == true) guests--;
    }
    return p.isGuest ? busy == guests : guests == 0;
  }

  /// Hard-rule check of one room for one person. Null — the room is admissible.
  String? whyNot(Room r, Person p) {
    if (!validPerson(p)) return 'Уточните пол, смену и лагерь в ОК';
    if (r.repair) return '${r.id}: на ремонте (правило 5)';
    if (r.camp != p.camp) return '${r.id}: другой лагерь (правило 1)';
    if (p.female != r.female) {
      return p.female ? '${r.id}: не женский этаж (правило 4)' : '${r.id}: женский этаж (правило 4)';
    }
    if (!_zoneAllowed(r, p)) return '${r.id}: не соответствует этажу или смене корпуса';
    if (!roomTypeAllowed(r,p)) return '${r.id}: гости и вахтовики проживают раздельно (правило 7)';
    final sh = roomShift(r.id, except: p.id);
    if (sh != null && !p.isGuest && sh != p.shift) {
      return '${r.id}: в комнате живёт ${_shiftWord(sh)} смена (правило 2)';
    }
    return null;
  }

  /// Same as [whyNot] == null, without building text (hot path).
  bool admissible(Room r, Person p) {
    if (!validPerson(p) || r.repair || r.camp != p.camp || !_zoneAllowed(r,p) || !roomTypeAllowed(r,p)) return false;
    if (p.isGuest) return true;
    final sh = _shifts[r.id];
    if (sh == null || sh.isEmpty) return true;
    return sh.length == 1 && sh.containsKey(p.shift);
  }

  Iterable<Bed> freeBeds(Room r) => (m.bedsByRoom[r.id] ?? const <Bed>[]).where((b) => !stays.containsKey(b.id));

  Iterable<Bed> eligibleBeds(Room r, Person p) => freeBeds(r).where((b) => bedAllowed(b,p));

  List<Bed> candidates(Person p, String corpus) => [
        for (final r in m.zone(p.camp, corpus))
          if (!partnerPresent(p) && admissible(r, p)) ...eligibleBeds(r,p),
      ];

  /// Number of admissible free beds, without building lists.
  int candidateCount(Person p, String corpus) {
    var n = 0;
    for (final r in m.zone(p.camp, corpus)) {
      if (admissible(r,p) && !partnerPresent(p)) n += eligibleBeds(r,p).length;
    }
    return n;
  }

  /// Best room by the soft goals, from indexes: O(rooms in one corpus).
  Room? _bestRoom(Person p, String corpus, Map<String,String> plan) {
    Room? best;
    var bestScore = -1;
    for (final r in m.zone(p.camp, corpus)) {
      final busy = busyIn(r.id);
      if (busy >= bedsIn(r.id) || !admissible(r,p) || eligibleBeds(r,p).isEmpty ||
          (plan[r.id] != null && plan[r.id] != p.shift)) continue;
      var s = 0;
      if (busy > 0) s += 100; // pack rooms of the same shift, keep empty rooms
      s += 20 * (_depts[r.id]?[p.dept] ?? 0); // colleagues together
      if (s > bestScore) {
        best = r;
        bestScore = s;
      }
    }
    return best;
  }

  Bed _bedIn(Room r, Person p) => eligibleBeds(r,p).first;

  /// Exact capacity partition for the still-empty rooms in each independent
  /// camp/corpus/sex zone, after fixed-bed handovers. Existing occupied rooms
  /// have an immutable shift. DP tracks attainable day capacities; the
  /// complement is night capacity. O(rooms * beds), deterministic.
  Map<String,String> _planShifts(List<(RotationRow,Person,String?)> rest) {
    final groups = <String,List<Person>>{};
    for (final (_,p,_) in rest) {
      if (p.isGuest) continue; // guests do not consume day/night capacity
      groups.putIfAbsent('${p.camp}|${m.corpusFor(p)}|${p.sex}',()=>[]).add(p);
    }
    final plan = <String,String>{};
    for (final group in groups.values) {
      final p=group.first;
      var day=group.where((x)=>!x.night).length;
      var night=group.length-day;
      if(day==0 || night==0) continue;
      final empty = <(Room, int)>[];
      for(final r in m.zone(p.camp,m.corpusFor(p))){
        if(r.repair || !_zoneAllowed(r,p) || !roomTypeAllowed(r,p)) continue;
        final free=freeBeds(r).where((b)=>b.fixedTab==null&&b.partnerTab==null).length;
        if(free==0) continue;
        final sh=roomShift(r.id);
        if(sh=='Дневная'){day=math.max(0,day-free).toInt();}
        else if(sh=='Ночная'){night=math.max(0,night-free).toInt();}
        else if(sh==null){empty.add((r,free));}
      }
      final total=empty.fold<int>(0,(n,e)=>n+e.$2);
      if(total==0) continue;
      final prev=List<int>.filled(total+1,-1),choice=List<int>.filled(total+1,-1);
      prev[0]=0;
      for(var i=0;i<empty.length;i++){
        final cap=empty[i].$2;
        for(var v=total;v>=cap;v--){
          if(prev[v]==-1&&prev[v-cap]!=-1){prev[v]=v-cap;choice[v]=i;}
        }
      }
      var best=0,bestScore=-1,bestDay=-1;
      for(var v=0;v<=total;v++){
        if(prev[v]==-1) continue;
        final int d = math.min(day,v).toInt();
        final int score = d + math.min(night,total-v).toInt();
        if(score>bestScore || (score==bestScore && d>bestDay)){
          best=v;bestScore=score;bestDay=d;
        }
      }
      final selected=<int>{};
      for(var v=best;v>0;v=prev[v]){selected.add(choice[v]);}
      for(var i=0;i<empty.length;i++){
        plan[empty[i].$1.id]=selected.contains(i)?'Дневная':'Ночная';
      }
    }
    return plan;
  }

  static bool _okSex(String s) => s == 'М' || s == 'Ж';
  static bool _okShift(String s) => s == 'Дневная' || s == 'Ночная';
  static bool _okCamp(String s) => s == kPioneer || s == kCamp2700;

  /// HR list is the newest source: its sex / shift / camp win over the directory
  /// (a partner may have moved to another shift). Empty cells fall back to the directory.
  Person personFromRow(RotationRow r) {
    final known = people[r.tab];
    final sex = _okSex(r.sex) ? r.sex : (r.sex.isEmpty ? known?.sex ?? '' : '');
    final shift = _okShift(r.shift) ? r.shift : (r.shift.isEmpty ? known?.shift ?? '' : '');
    final camp = _okCamp(r.camp) ? r.camp : (r.camp.isEmpty ? known?.camp ?? '' : '');
    if (known != null && known.sex == sex && known.shift == shift && known.camp == camp) return known;
    return Person(
      id: r.tab,
      name: r.name.isNotEmpty ? r.name : known?.name ?? r.tab,
      sex: sex,
      dept: r.dept.isNotEmpty ? r.dept : known?.dept ?? '',
      position: r.position.isNotEmpty ? r.position : known?.position ?? '',
      category: known?.category ?? m.categoryOf(r.position),
      camp: camp,
      shift: shift,
      group: known?.group ?? '',
      partner: known?.partner,
      isNew: known == null,
      isGuest: known?.isGuest ?? false,
    );
  }

  AllocationResult run(RotationList list) {
    if (list.blocked) throw StateError('Список содержит блокирующие ошибки');
    final date = list.date;
    final departed = <Departure>[];
    final returned = <Placement>[];
    final placed = <Placement>[];
    final noPlace = <NoPlace>[];
    final newPeople = <String, Person>{};

    // Guests whose booking ended leave on their own.
    for (final e in stays.entries.toList()) {
      if (personOf(e.value)?.isGuest == true && !e.value.to.isAfter(date)) remove(e.key);
    }

    // 1. Departures free the beds first.
    final departing = <String>{};
    for (final r in list.departures) {
      departing.add(r.tab);
      final bed = bedOf[r.tab];
      if (bed != null) remove(bed);
      departed.add(Departure(person: people[r.tab] ?? personFromRow(r), bedId: bed));
    }

    // 2. Arrivals: shift partners go back to their pinned bed (rule 3).
    final rest = <(RotationRow, Person, String?)>[];
    for (final r in list.arrivals) {
      final previous = people[r.tab];
      final p = personFromRow(r);
      final existingBed = bedOf[p.id];
      if (existingBed != null) {
        // A repeated arrival does not create a second stay, extend dates, or
        // silently change an existing resident's attributes. Account for it.
        final resident = people[p.id] ?? p;
        final conflict = resident.camp != p.camp || resident.shift != p.shift || resident.sex != p.sex;
        final mixed = !roomTypeAllowed(m.roomOf(existingBed),resident);
        final why = [
          'Уже проживает на кровати $existingBed: размещение и даты не изменены',
          if (conflict)
            'Данные ОК отличаются от текущего проживания: требуется решение коменданта',
          if (mixed) 'Нарушение правила 7: гости и вахтовики в одной комнате; требуется переселение',
        ];
        final placement = Placement(person: resident, bedId: existingBed, why: why, requiresReview: conflict || mixed);
        final bed = m.bedById[existingBed]!;
        (bed.isFixedFor(p.id) ? returned : placed).add(placement);
        continue;
      }
      people[p.id] = p;
      // Store revised allocation-critical attributes as well as newcomers.
      if (p.isNew || !identical(p, previous)) newPeople[p.id] = p;
      final missing = [
        if (p.sex.isEmpty) 'пол',
        if (p.shift.isEmpty) 'смена',
        if (p.camp.isEmpty) 'лагерь',
      ];
      if (!validPerson(p)) {
        final what = missing.join(', ');
        noPlace.add(NoPlace(
          person: p,
          corpus: '—',
          requiresClarification: true,
          reason: 'В списке ОК не указано: $what. Без этого нельзя выбрать лагерь, этаж и комнату',
          why: const ['Правило 6: наугад не селим'],
          options: const ['Уточнить данные в отделе кадров и загрузить список заново'],
        ));
        continue;
      }
      final to = r.to ?? date.add(const Duration(days: 15));
      final own = m.pinnedBed[p.id];
      if (partnerPresent(p)) {
        noPlace.add(NoPlace(person:p, corpus:m.corpusFor(p),
          requiresClarification:true, reason:'Сменщик уже проживает: одновременная вахта требует уточнения в ОК',
          why:const ['Правило 3: совместно закреплённая кровать'],options:const ['Уточнить даты вахты']));
        continue;
      }
      if (own != null) {
        final room = m.roomById[own.roomId]!;
        final holder = stays[own.id];
        final block = holder != null
            ? 'Своя кровать ${own.id} занята: ${personOf(holder)?.name ?? holder.personId}'
            : whyNot(room, p);
        if (block == null) {
          final partner = own.fixedTab == p.id ? own.partnerTab : own.fixedTab;
          final why = [
            'Кровать ${own.id} закреплена за парой ${own.fixedTab}/${own.partnerTab ?? '—'} (правило 3)',
            if (partner != null && departing.contains(partner))
              'Сменщик $partner уезжает ${_d(date)} и освобождает её'
            else
              'Кровать свободна',
            '${p.dept}, ${p.category} · ${_shiftWord(p.shift)} смена → ${room.corpus}',
          ];
          put(Stay(bedId: own.id, personId: p.id, from: date, to: to, source: StaySource.ownBed, why: why));
          returned.add(Placement(person: p, bedId: own.id, why: why));
          continue;
        }
        rest.add((r, p, holder != null ? block : 'Своя кровать ${own.id} не подходит — $block. Пару разрываем, подбираем другую'));
      } else {
        rest.add((r, p, null));
      }
    }

    final plan = _planShifts(rest);
    // 3. Everybody else: hardest first (fewest admissible beds), counted once.
    final hardness = {for (final x in rest) x.$2.id: candidateCount(x.$2, m.corpusFor(x.$2))};
    rest.sort((a, b) {
      final c = hardness[a.$2.id]!.compareTo(hardness[b.$2.id]!);
      return c != 0 ? c : a.$2.id.compareTo(b.$2.id);
    });
    for (final (row, p, note) in rest) {
      if (partnerPresent(p)) {
        noPlace.add(NoPlace(person:p,corpus:m.corpusFor(p),requiresClarification:true, reason:'Сменщик уже проживает: уточните даты в ОК',
            why:const ['Правило 3'],options:const ['Уточнить даты вахты']));
        continue;
      }
      final corpus = m.corpusFor(p);
      final profile = p.female
          ? 'Женщина → женский этаж П3, 2 этаж (правило 4 сильнее профиля)'
          : '${p.dept}, ${p.category} · ${_shiftWord(p.shift)} смена → $corpus (профиль)';
      final room = _bestRoom(p, corpus, plan);
      if (room == null) {
        noPlace.add(_noPlace(p, corpus, profile, note, date));
        continue;
      }
      final best = _bedIn(room,p);
      final mates = busyIn(room.id);
      final why = [
        ?note,
        'Лагерь ${campShort(p.camp)}: работает там (правило 1)',
        profile,
        if (p.isGuest)
          (mates > 0 ? 'В ${room.id} проживают только гости (правило 7)' : 'Занята пустая комната для гостя (правило 7)')
        else
          (mates > 0
            ? 'В ${room.id} уже живёт ${_shiftWord(p.shift)} смена: уплотняем, пустые комнаты бережём (правило 2)'
            : 'Комнат с той же сменой и свободной кроватью нет, занята пустая комната'),
        if (p.isNew) 'Новый сотрудник: своей кровати ещё нет, поэтому подбираем комнату по правилам',
      ];
      put(Stay(
        bedId: best.id,
        personId: p.id,
        from: date,
        to: row.to ?? date.add(const Duration(days: 15)),
        source: StaySource.algorithm,
        why: why,
      ));
      placed.add(Placement(person: p, bedId: best.id, why: why));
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

  /// One clear sentence for the commandant, then details and options.
  NoPlace _noPlace(Person p, String corpus, String profile, String? note, DateTime date) {
    final why = <String>[?note, profile];
    final options = <String>[];

    if (p.female && !m.campHasWomenFloor(p.camp)) {
      return NoPlace(
        person: p,
        corpus: corpus,
        reason: 'В лагере ${campShort(p.camp)} нет женского этажа: женщин селим только на 2 этаж П3 '
            'Пионерского лагеря, а сотрудница работает в лагере ${campShort(p.camp)} (правила 1 и 4)',
        why: [...why, 'Правило 6: наугад не селим, решение за комендантом'],
        options: const ['Согласовать проживание в Пионерском лагере с отделом кадров'],
      );
    }

    final zone = m.zone(p.camp, corpus).where((r) => r.female == p.female).toList();
    var total = 0, busy = 0, repairBeds = 0, otherShiftBeds = 0, reservedBeds = 0, separatedBeds = 0;
    final repairRooms = <String>[], otherShiftRooms = <String>[], separatedRooms = <String>[];
    for (final r in zone) {
      final n = bedsIn(r.id);
      final b = busyIn(r.id);
      total += n;
      busy += b;
      final eligible = eligibleBeds(r,p).length;
      if (r.repair) {
        if (eligible > 0) { repairBeds += eligible; repairRooms.add(r.id); }
      } else {
        reservedBeds += n - b - eligible;
        if (eligible > 0 && _zoneAllowed(r,p) && !roomTypeAllowed(r,p)) {
          separatedBeds += eligible;
          separatedRooms.add(r.id);
        } else if (eligible > 0 && !admissible(r,p) && _zoneAllowed(r,p)) {
          otherShiftBeds += eligible;
          otherShiftRooms.add(r.id);
        }
      }
    }
    final where = p.female
        ? 'на женском этаже (П3, 2 этаж)'
        : p.camp == kCamp2700
            ? 'в лагере 2700 ($corpus)'
            : 'в корпусе $corpus';
    final String reason;
    if (separatedBeds > 0) {
      reason = 'Нет подходящих мест $where: $separatedBeds ${_beds(separatedBeds)} недоступны из-за раздельного проживания гостей и вахтовиков (правило 7; ${separatedRooms.take(3).join(', ')})'
          '${otherShiftBeds > 0 ? '; ещё $otherShiftBeds недоступны из-за смены' : ''}'
          '${repairBeds > 0 ? '; ещё $repairBeds на ремонте' : ''}';
      why.add('Правило 7: свободная кровать в комнате другой категории жильцов не считается доступной');
    } else if (otherShiftBeds > 0) {
      reason = '${where[0].toUpperCase()}${where.substring(1)} нет свободных комнат для ${_shiftGen(p.shift)} смены: свободно ещё $otherShiftBeds '
          '${_beds(otherShiftBeds)}, но только там, где живёт ${_shiftWord(p.shift == 'Ночная' ? 'Дневная' : 'Ночная')} смена '
          '(${otherShiftRooms.take(3).join(', ')})${repairBeds > 0 ? '; ещё $repairBeds ${_beds(repairBeds)} на ремонте (${repairRooms.join(', ')})' : ''}';
    } else if (repairBeds > 0) {
      reason = 'Все подходящие комнаты $where заполнены или закрыты на ремонт: занято $busy/$total, '
          'на ремонте $repairBeds ${_beds(repairBeds)} (${repairRooms.join(', ')})';
    } else if (reservedBeds > 0) {
      reason = 'Нет доступных мест $where: свободно $reservedBeds ${_beds(reservedBeds)}, но они закреплены за другими сменщиками';
    } else if (p.female) {
      reason = 'Нет свободных мест на женском этаже (П3, 2 этаж) — занято $busy/$total мест';
    } else {
      reason = 'Все подходящие комнаты $where заполнены — занято $busy/$total мест';
    }
    why.add('Правило 6: наугад не селим и сверх вместимости не кладём, решение за комендантом');

    for (final r in repairRooms) {
      options.add('Снять с ремонта $r (${m.roomById[r]!.places} места)');
    }
    // Exception: another corpus of the same camp where all hard rules hold.
    final other = <String, int>{};
    for (final r in m.roomsByCamp[p.camp] ?? const <Room>[]) {
      if (r.corpus == corpus || r.corpus == 'П4' || busyIn(r.id) >= bedsIn(r.id) || whyNot(r, p) != null) continue;
      final count = eligibleBeds(r,p).length;
      if (count > 0) other[r.corpus] = (other[r.corpus] ?? 0) + count;
    }
    for (final e in other.entries.take(2)) {
      options.add('Исключение: ${e.key}, свободно ${e.value} (с причиной в журнале)');
    }
    // When does a bed of the right shift free up?
    DateTime? soon;
    for (final r in zone) {
      if (r.repair) continue;
      final sh = roomShift(r.id);
      if (sh != null && sh != p.shift && busyIn(r.id) > 1) continue;
      for (final b in m.bedsByRoom[r.id]!) {
        final s = stays[b.id];
        if (s != null && s.to.isAfter(date) && (soon == null || s.to.isBefore(soon))) soon = s.to;
      }
    }
    if (soon != null) options.add('Уточнить плановый выезд на ${_d(soon)} в ОК');
    return NoPlace(person: p, corpus: corpus, reason: reason, why: why, options: options);
  }

  static String _beds(int n) => n % 10 == 1 && n % 100 != 11
      ? 'место'
      : (n % 10 >= 2 && n % 10 <= 4 && (n % 100 < 12 || n % 100 > 14))
          ? 'места'
          : 'мест';

  // ---------------------------------------------------------------- manual move

  /// Why the commandant cannot move [p] into [r]. Null — allowed.
  String? moveBlock(Person p, Room r) {
    if (!validPerson(p)) return 'Уточните пол, смену и лагерь в ОК';
    if (partnerPresent(p)) return 'Сменщик уже проживает: уточните данные ОК';
    final cur = bedOf[p.id];
    if (cur != null && m.bedById[cur]!.roomId == r.id) return 'Сотрудник уже живёт в этой комнате';
    if (r.repair) return 'Нельзя переселить: комната закрыта на ремонт';
    if (r.camp != p.camp) {
      return p.camp == kCamp2700
          ? 'Нельзя переселить: сотрудник работает на руднике (Лагерь 2700), а это Пионерский лагерь'
          : 'Нельзя переселить: сотрудник работает в Пионерском лагере, а это лагерь 2700';
    }
    if (r.female && !p.female) return 'Нельзя переселить: женский этаж (П3, 2 этаж)';
    if (!r.female && p.female) return 'Нельзя переселить: женщины живут только на женском этаже (П3, 2 этаж)';
    if (!roomTypeAllowed(r,p)) return 'Нельзя переселить: гости и вахтовики проживают раздельно (правило 7)';
    final sh = roomShift(r.id, except: p.id);
    if (sh != null && !p.isGuest && sh != p.shift) {
      return 'Нельзя переселить: в этой комнате живёт ${_shiftWord(sh)} смена (у сотрудника — ${_shiftWord(p.shift)})';
    }
    if (!_zoneAllowed(r,p)) return 'Корпус или этаж не соответствует правилам';
    if (busyIn(r.id) >= bedsIn(r.id)) return 'Все кровати в комнате заняты на эту вахту';
    if (eligibleBeds(r,p).isEmpty) return 'Свободные кровати закреплены за другими сменщиками';
    return null;
  }

  /// Soft warning for an allowed move (profile corpus differs).
  String? moveWarning(Person p, Room r) {
    final c = m.corpusFor(p);
    return c == r.corpus ? null : 'Не по профилю: обычно $c. Причина попадёт в журнал';
  }

  // ---------------------------------------------------------------- audit

  /// Checks the whole occupancy against the hard rules. Empty list — all rules hold.
  List<Violation> audit() {
    final out = <Violation>[];
    final seen = <String, String>{};
    for (final s in stays.values) {
      final prev = seen[s.personId];
      if (prev != null) out.add(Violation(3, '${s.personId} занимает две кровати: $prev и ${s.bedId}'));
      seen[s.personId] = s.bedId;
      final bed = m.bedById[s.bedId];
      if (bed == null) {
        out.add(Violation(6, 'Кровати ${s.bedId} нет в номерном фонде'));
        continue;
      }
      final r = m.roomById[bed.roomId]!;
      final p = people[s.personId];
      if (r.repair) out.add(Violation(5, '${s.bedId}: живут в комнате на ремонте'));
      if (!s.from.isBefore(s.to)) out.add(Violation(6,'${s.bedId}: неверные даты проживания'));
      if (p == null) {out.add(Violation(6,'${s.personId}: нет в справочнике'));continue;}
      if (!validPerson(p)) out.add(Violation(6,'${p.id}: неполные данные'));
      if (!_zoneAllowed(r,p)) out.add(Violation(4,'${p.id}: неверный этаж или корпус смены'));
      if (!bedAllowed(bed,p)) out.add(Violation(3,'${p.id}: кровать закреплена за другой парой'));
      if (p.camp != r.camp) out.add(Violation(1,'${p.id}: другой лагерь'));
      if (partnerPresent(p)) out.add(Violation(3,'${p.id}: оба сменщика проживают одновременно'));
      if (p.isGuest) continue;
      if (p.camp != r.camp) out.add(Violation(1, '${p.id} ${p.name}: работает в ${campShort(p.camp)}, живёт в ${campShort(r.camp)}'));
      if (p.female != r.female) {
        out.add(Violation(4, p.female ? '${p.id} ${p.name}: женщина вне женского этажа (${s.bedId})' : '${p.id} ${p.name}: мужчина на женском этаже (${s.bedId})'));
      }
    }
    for (final r in m.rooms) {
      if (busyIn(r.id) > bedsIn(r.id) || bedsIn(r.id) > r.places) {
        out.add(Violation(6, '${r.id}: жильцов ${busyIn(r.id)}, кроватей ${bedsIn(r.id)}, мест ${r.places}'));
      }
      final guests = _guestCount[r.id] ?? 0;
      if (guests > 0 && busyIn(r.id) > guests) out.add(Violation(7, '${r.id}: гости и вахтовики проживают в одной комнате'));
      final sh = _shifts[r.id];
      if (sh != null && sh.length > 1) out.add(Violation(2, '${r.id}: в одной комнате дневная и ночная смена'));
    }
    return out;
  }
}
