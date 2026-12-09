import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:app_base/core/auth/activation_code.dart';
import 'package:app_base/features/admin/data/parsers.dart';
import 'package:app_base/features/admin/domain/allocator.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/worker/data/mock_data.dart';
import 'package:app_base/features/worker/domain/models.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

final kAdminNow = DateTime(2026, 12, 10, 13, 0);

String kindTitle(SportKind k) => switch (k) {
      SportKind.gym => 'Фитнес-зал',
      SportKind.football => 'Футбол',
      SportKind.volleyball => 'Волейбол',
    };
const kAdminUser = 'Комендант';

const kRotationFiles = [
  '2026-12-12', '2026-12-16', '2026-12-20', '2026-12-23', '2026-12-27', '2026-12-31',
  '2027-01-04', '2027-01-07', '2027-01-11', '2027-01-15', '2027-01-19', '2027-01-22',
  '2027-01-26', '2027-01-30', '2027-02-03', '2027-02-06',
];

class ForecastRow {
  const ForecastRow(this.result);

  final AllocationResult result;
}

class AttendanceSlot {
  AttendanceSlot(this.template, this.names);

  final SportSlotTemplate template;
  final List<(String tab, String name)> names;
  final Map<String, bool?> marks = {};
}

enum PinStatus { none, active, blocked }

class PinRecord {
  const PinRecord({required this.pin, required this.issued, this.blocked = false});

  final String pin;
  final DateTime issued;
  final bool blocked;

  Map<String, Object> toJson() => {'pin': pin, 'at': issued.toIso8601String(), 'blocked': blocked};

  static PinRecord fromJson(Map<String, dynamic> j) =>
      PinRecord(pin: j['pin'] as String, issued: DateTime.parse(j['at'] as String), blocked: j['blocked'] == true);
}

/// Shared with the worker app through local storage (same key on one device).
const kPinsKey = 'w.pins';

/// All admin state in memory: camp, current occupancy, imports, draft, log.
class AdminStore extends ChangeNotifier {
  AdminStore([this._prefs]);

  final SharedPreferences? _prefs;
  late CampModel model;
  Map<String, Stay> stays = {};
  final Map<String, Person> extra = {}; // newcomers placed by the algorithm
  final List<GuestBooking> guests = [];
  final List<LogEntry> log = [];
  final Map<String, Uint8List> _demoFiles = {};
  DateTime appliedUntil = DateTime(2026, 12, 10);

  bool loading = true;
  String? loadError;

  RotationList? imported;
  AllocationResult? draft;
  List<ForecastRow> forecast = [];

  // Sport
  late List<SportSlotTemplate> schedule;
  final Map<String, int> capacityOverride = {};
  final Map<String, AttendanceSlot> attendance = {};

  Map<String, Person>? _peopleCache;
  int version = 0;

  Map<String, Person> get people => _peopleCache ??= {...model.people, ...extra};

  final Map<String, RotationList> _lists = {};
  List<Violation>? _violations;

  List<Violation> get violations => _violations ??= Allocator(model, stays, extra: extra).audit();

  void _changed() {
    version++;
    _peopleCache = null;
    _violations = null;
    notifyListeners();
  }

  bool _started = false;

  /// Loads the camp data the first time the admin is opened.
  void ensureLoaded() {
    if (_started) return;
    _started = true;
    load();
  }

  Future<void> load() async {
    try {
      Future<List<Map<String, String>>> csv(String n) async => parseCsv(await rootBundle.loadString('assets/data/$n.csv'));
      final rooms = [
        for (final r in await csv('rooms'))
          Room(
            id: r['Комната']!,
            corpus: r['Корпус']!,
            camp: r['Лагерь']!,
            floor: int.tryParse(r['Этаж'] ?? '') ?? 1,
            places: int.tryParse(r['Мест'] ?? '') ?? 1,
            female: r['Женский этаж'] == 'да',
            repair: (r['Статус'] ?? '').contains('ремонт'),
          ),
      ];
      final beds = [
        for (final r in await csv('beds'))
          Bed(
            id: r['Койко-место']!,
            roomId: r['Комната']!,
            fixedTab: _nz(r['Закреплено за (таб. №)']),
            partnerTab: _nz(r['Сменщик (таб. №)']),
          ),
      ];
      final ppl = <String, Person>{
        for (final r in await csv('employees'))
          r['Таб. №']!: Person(
            id: r['Таб. №']!,
            name: r['ФИО']!,
            sex: r['Пол']!,
            dept: r['Подразделение']!,
            position: r['Должность']!,
            category: r['Категория']!,
            camp: r['Лагерь']!,
            shift: r['Смена']!,
            group: r['Вахтовая группа'] ?? '',
            partner: _nz(r['Сменщик (таб. №)']),
          ),
      };
      for (final r in await csv('guests')) {
        final g = GuestBooking(
          id: r['ID']!,
          name: r['ФИО']!,
          sex: r['Пол']!,
          org: r['Организация'] ?? '',
          purpose: r['Цель'] ?? '',
          from: parseDate(r['Дата заезда'])!,
          to: parseDate(r['Дата выезда'])!,
        );
        guests.add(g);
        ppl[g.id] = Person(
          id: g.id, name: g.name, sex: g.sex, dept: g.org, position: g.purpose,
          category: 'Гость', camp: kPioneer, shift: '—', isGuest: true,
        );
      }
      model = CampModel(rooms: rooms, beds: beds, people: ppl);
      for (final r in await csv('occupancy')) {
        final id = r['Таб. № / ID']!;
        stays[r['Койко-место']!] = Stay(
          bedId: r['Койко-место']!,
          personId: id,
          from: parseDate(r['Заехал']) ?? kAdminNow,
          to: parseDate(r['Плановый выезд']) ?? kAdminNow,
          source: r['Кто'] == 'Гость' ? StaySource.guest : StaySource.initial,
        );
      }
      schedule = List.of(kSchedule);
      for (final f in kRotationFiles) {
        final b = await rootBundle.load('assets/excel/rotation_$f.xlsx');
        final name = 'Вахта_$f.xlsx';
        _demoFiles[name] = b.buffer.asUint8List();
        _lists[f] = parseRotationXlsx(_demoFiles[name]!, name, directory: model.people);
      }
      _loadPins();
      _buildAttendance();
      log.add(LogEntry(kAdminNow.subtract(const Duration(hours: 4)), 'Система',
          'Загружено состояние лагерей на 10.12.2026: ${stays.length} занятых кроватей из ${beds.length}'));
      loading = false;
      _changed();
      await recomputeForecast();
    } catch (e, st) {
      loadError = '$e';
      debugPrint('$e $st');
      loading = false;
      _changed();
    }
  }

  static String? _nz(String? s) => (s == null || s.isEmpty || s == '—' || s == '-') ? null : s;

  // ------------------------------------------------------------ numbers

  Iterable<Bed> bedsOf({String? camp, String? corpus}) => model.beds.where((b) {
        final r = model.roomById[b.roomId]!;
        return (camp == null || r.camp == camp) && (corpus == null || r.corpus == corpus);
      });

  ({int total, int busy, int repair, int free}) count({String? camp, String? corpus}) {
    var total = 0, busy = 0, repair = 0;
    for (final b in bedsOf(camp: camp, corpus: corpus)) {
      total++;
      if (stays.containsKey(b.id)) {
        busy++;
      } else if (model.roomById[b.roomId]!.repair) {
        repair++;
      }
    }
    return (total: total, busy: busy, repair: repair, free: total - busy - repair);
  }

  List<String> corpora(String camp) =>
      {for (final r in model.rooms) if (r.camp == camp) r.corpus}.toList()..sort();

  Stay? stayOf(String personId) => stays.values.where((s) => s.personId == personId).firstOrNull;

  int get guestsToday => guests.where((g) => !g.from.isAfter(kAdminNow) && g.to.isAfter(kAdminNow)).length;

  List<String> get demoFileNames => _demoFiles.keys.toList();

  // ------------------------------------------------------------- import

  void importBytes(Uint8List bytes, String name) {
    imported = parseRotationXlsx(bytes, name, directory: people);
    draft = null;
    log.add(LogEntry(DateTime.now(), kAdminUser,
        'Загружен файл $name: заезд ${imported!.arrivals.length}, выезд ${imported!.departures.length}, '
        'ошибок ${imported!.issues.where((i) => i.level == IssueLevel.block).length}, '
        'предупреждений ${imported!.issues.where((i) => i.level == IssueLevel.warn).length}'));
    _changed();
  }

  /// Which of sex / shift / camp are still unknown for this arrival: not valid in the
  /// file and not known from the directory either. Such a person would land in «Без места».
  List<String> missingFields(RotationRow r) {
    final known = people[r.tab];
    return [
      if (!(r.sex == 'М' || r.sex == 'Ж') && (known?.sex.isEmpty ?? true)) 'sex',
      if (!(r.shift == 'Дневная' || r.shift == 'Ночная') && (known?.shift.isEmpty ?? true)) 'shift',
      if (!(r.camp == kPioneer || r.camp == kCamp2700) && (known?.camp.isEmpty ?? true)) 'camp',
    ];
  }

  /// Arrivals the commandant can complete right here instead of fixing the Excel.
  List<RotationRow> get incompleteRows => [
        for (final r in imported?.arrivals ?? const <RotationRow>[])
          if (missingFields(r).isNotEmpty) r,
      ];

  /// Fills a missing cell of one arrival. The Excel file itself is not changed;
  /// the draft is dropped, so the allocation is run again on the completed data.
  void fillRow(String tab, {String? sex, String? shift, String? camp}) {
    final list = imported;
    if (list == null) return;
    final i = list.arrivals.indexWhere((r) => r.tab == tab);
    if (i < 0) return;
    final row = list.arrivals[i].copyWith(sex: sex, shift: shift, camp: camp);
    list.arrivals[i] = row;
    if (missingFields(row).isEmpty) {
      list.issues = [
        for (final x in list.issues)
          if (!(x.code == IssueCode.fields && x.text.startsWith('$tab '))) x,
      ];
    }
    draft = null;
    log.add(LogEntry(DateTime.now(), kAdminUser,
        'Дозаполнено в файле ${list.fileName}: ${row.name} ($tab) — '
        '${[if (sex != null) 'пол $sex', if (shift != null) 'смена ${shift.toLowerCase()}', if (camp != null) campShort(camp)].join(', ')}'));
    _changed();
  }

  void importDemo(String name) => importBytes(_demoFiles[name]!, name);

  void clearImport() {
    imported = null;
    draft = null;
    _changed();
  }

  /// Lists between the last applied rotation and [until] (exclusive) that were not applied.
  List<String> skippedBefore(DateTime until) => [
        for (final f in kRotationFiles)
          if (parseDate(f)!.isAfter(appliedUntil) && parseDate(f)!.isBefore(until)) f,
      ];

  /// Runs the allocator. Earlier rotations that were not confirmed are applied
  /// first, so the draft is computed on the real state of that day.
  void runAllocation() {
    final list = imported;
    if (list == null || list.blocked) return;
    var state = stays;
    final ex = Map.of(extra);
    for (final f in skippedBefore(list.date)) {
      final r = Allocator(model, state, extra: ex).run(_lists[f]!);
      state = r.stays;
      ex.addAll(r.newPeople);
    }
    draft = Allocator(model, state, extra: ex).run(list);
    _draftExtra = ex;
    _changed();
  }

  Map<String, Person> _draftExtra = {};

  void confirmDraft() {
    final d = draft;
    if (d == null) return;
    stays = d.stays;
    extra
      ..addAll(_draftExtra)
      ..addAll(d.newPeople);
    appliedUntil = d.date;
    final codes = issueCodesForSettled([...d.returned, ...d.placed].map((x) => x.person));
    log.add(LogEntry(DateTime.now(), kAdminUser,
        'Подтверждено расселение ${_dmy(d.date)}: на свою кровать ${d.returned.length}, '
        'алгоритмом ${d.placed.length}, без места ${d.noPlace.length}, выехали ${d.departed.length}. '
        'Вахтовики видят комнату в приложении.'
        '${codes > 0 ? ' Коды доступа подготовлены автоматически: $codes.' : ''}'));
    imported = null;
    draft = null;
    _changed();
    recomputeForecast();
  }

  /// Commandant decision for a person without a bed: lift repair and re-run.
  void liftRepairAndRerun(String roomId) {
    final room = model.roomById[roomId];
    if (room == null || !room.repair) return;
    room.repair = false;
    log.add(LogEntry(DateTime.now(), kAdminUser, 'Комната $roomId снята с ремонта', reason: 'Нехватка мест в пересменку'));
    runAllocation();
    recomputeForecast();
  }

  String? placeByException(NoPlace n, String corpus, String reason) {
    final d = draft;
    if (d == null) return null;
    final a = Allocator(model, d.stays, extra: {..._draftExtra, ...d.newPeople});
    final cands = a.candidates(n.person, corpus);
    if (cands.isEmpty) return 'В $corpus нет подходящей кровати';
    cands.sort((b1, b2) {
      final occ1 = a.busyIn(b1.roomId) > 0 ? 1 : 0;
      final occ2 = a.busyIn(b2.roomId) > 0 ? 1 : 0;
      if (occ1 != occ2) return occ2.compareTo(occ1);
      final free1 = b1.fixedTab == null ? 1 : 0;
      final free2 = b2.fixedTab == null ? 1 : 0;
      return free2.compareTo(free1);
    });
    final bed = cands.first;
    final why = [
      'Исключение коменданта: $corpus вместо ${n.corpus}',
      'Причина: $reason',
      'Правила 1, 2, 4, 5 соблюдены, нарушен только профиль корпуса',
    ];
    a.put(Stay(
      bedId: bed.id,
      personId: n.person.id,
      from: d.date,
      to: d.date.add(const Duration(days: 15)),
      source: StaySource.manual,
      why: why,
    ));
    d.stays
      ..clear()
      ..addAll(a.stays);
    d.noPlace.remove(n);
    d.placed.add(Placement(person: n.person, bedId: bed.id, why: why));
    log.add(LogEntry(DateTime.now(), kAdminUser, '${n.person.name} (${n.person.id}) заселён по исключению в ${bed.id}', reason: reason));
    _changed();
    return null;
  }

  // ---------------------------------------------------------- manual move

  Allocator allocatorNow() => Allocator(model, stays, extra: extra);

  /// Moves a person into [roomId] if the hard rules allow. Returns an error text otherwise.
  String? moveTo(String personId, String roomId, {required String reason}) {
    final a = allocatorNow();
    final p = people[personId];
    final room = model.roomById[roomId];
    if (p == null || room == null) return 'Нет такого сотрудника или комнаты';
    final block = a.moveBlock(p, room);
    if (block != null) return block;
    final bed = a.freeBeds(room).first;
    final old = a.bedOf[personId];
    final prev = old == null ? null : a.stays[old];
    a.put(Stay(
      bedId: bed.id,
      personId: personId,
      from: kAdminNow,
      to: prev?.to ?? kAdminNow.add(const Duration(days: 15)),
      source: StaySource.manual,
      why: ['Переселён комендантом${old == null ? '' : ' из $old'}', if (reason.isNotEmpty) 'Причина: $reason'],
    ));
    stays = a.stays;
    log.add(LogEntry(DateTime.now(), kAdminUser, '${p.name} (${p.id}) переселён ${old ?? 'без места'} → ${bed.id}',
        reason: reason.isEmpty ? null : reason));
    _changed();
    recomputeForecast();
    return null;
  }

  // ----------------------------------------------------------------- PINs

  final Map<String, PinRecord> pins = {};
  final Map<String, ActivationCode> activationCodes = {};

  void _loadPins() {
    final raw = _prefs?.getString(kPinsKey);
    if (raw != null) {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      pins.addAll(m.map((k, v) => MapEntry(k, PinRecord.fromJson(v as Map<String, dynamic>))));
    }
    final rawCodes = _prefs?.getString(kActivationCodesKey);
    if (rawCodes != null) {
      final m = jsonDecode(rawCodes) as Map<String, dynamic>;
      activationCodes.addAll(
        m.map((k, v) => MapEntry(k, ActivationCode.fromJson(v as Map<String, dynamic>))),
      );
    }
  }

  void _savePins() => _prefs?.setString(kPinsKey, jsonEncode(pins.map((k, v) => MapEntry(k, v.toJson()))));

  void _saveActivationCodes() => _prefs?.setString(
        kActivationCodesKey,
        jsonEncode(activationCodes.map((k, v) => MapEntry(k, v.toJson()))),
      );

  ActivationCode? activeCodeFor(String tab) {
    final c = activationCodes[tab];
    if (c == null || !c.isValidAt(DateTime.now())) return null;
    return c;
  }

  /// Issues a one-time 24-hour QR activation code. Commandant never sees or sets the PIN.
  ActivationCode issueActivationCode(String tab) {
    final p = people[tab];
    final now = DateTime.now();
    final had = pins.containsKey(tab) || activationCodes.containsKey(tab);
    final code = ActivationCode(
      code: ActivationCode.generateShortCode(_rnd),
      tabNo: tab,
      fullName: p?.name ?? tab,
      dept: p?.dept ?? '',
      camp: p?.camp ?? kPioneer,
      shift: p?.shift ?? 'Дневная',
      issuedAt: now,
      expiresAt: now.add(const Duration(hours: 24)),
    );
    activationCodes[tab] = code;
    _saveActivationCodes();
    log.add(LogEntry(
      now,
      kAdminUser,
      '${had ? 'Перевыпущен' : 'Выдан'} одноразовый QR-код активации (${code.code}): ${code.fullName} ($tab), действует 24 ч.',
    ));
    _changed();
    return code;
  }

  /// Codes that wait for the worker to scan them.
  List<ActivationCode> get pendingCodes {
    final now = DateTime.now();
    return activationCodes.values.where((c) => c.isValidAt(now)).toList()..sort((a, b) => a.fullName.compareTo(b.fullName));
  }

  /// Settlement already knows who arrives, so access is prepared in the same step:
  /// everyone without a working PIN or a live code gets a one-time code. Nobody is
  /// issued one by hand. Returns how many were created.
  int issueCodesForSettled(Iterable<Person> settled) {
    final now = DateTime.now();
    var n = 0;
    for (final p in settled) {
      if (p.isGuest || pins.containsKey(p.id) || activeCodeFor(p.id) != null) continue;
      activationCodes[p.id] = ActivationCode(
        code: ActivationCode.generateShortCode(_rnd),
        tabNo: p.id,
        fullName: p.name,
        dept: p.dept,
        camp: p.camp,
        shift: p.shift,
        issuedAt: now,
        expiresAt: now.add(const Duration(hours: 24)),
      );
      n++;
    }
    if (n > 0) _saveActivationCodes();
    return n;
  }

  /// Completes activation after the worker scans the QR and chooses their own 4-digit PIN.
  void completeWorkerActivation(ActivationCode code, String workerPin) {
    final now = DateTime.now();
    activationCodes[code.tabNo] = code.copyWith(used: true);
    pins[code.tabNo] = PinRecord(pin: workerPin, issued: now);
    _saveActivationCodes();
    _savePins();
    log.add(LogEntry(
      now,
      'Вахтовик',
      'Активирован доступ по QR-коду: ${code.fullName} (${code.tabNo}). ПИН задан сотрудником лично.',
    ));
    _changed();
  }

  static bool isWeakPin(String p) => _weak(p);

  PinStatus pinStatus(String tab) {
    final r = pins[tab];
    if (r == null) return PinStatus.none;
    return r.blocked ? PinStatus.blocked : PinStatus.active;
  }

  static final _rnd = Random.secure();

  /// New 4-digit PIN; avoids 0000-style and 1234-style codes. Shown once, never logged.
  String issuePin(String tab) {
    String pin;
    do {
      pin = List.generate(4, (_) => _rnd.nextInt(10)).join();
    } while (_weak(pin));
    final had = pins.containsKey(tab);
    pins[tab] = PinRecord(pin: pin, issued: DateTime.now());
    _savePins();
    log.add(LogEntry(DateTime.now(), kAdminUser,
        '${had ? 'Сброшен и выдан новый' : 'Выдан'} ПИН: ${people[tab]?.name ?? tab} ($tab)'));
    _changed();
    return pin;
  }

  static bool _weak(String p) {
    if (p.split('').toSet().length == 1) return true;
    const seq = '0123456789012';
    const rev = '9876543210987';
    return seq.contains(p) || rev.contains(p) || p == '1111' || p.startsWith('19') || p.startsWith('20');
  }

  void setBlocked(String tab, bool blocked, {required String reason}) {
    final r = pins[tab];
    if (r == null) return;
    pins[tab] = PinRecord(pin: r.pin, issued: r.issued, blocked: blocked);
    _savePins();
    log.add(LogEntry(DateTime.now(), kAdminUser,
        '${blocked ? 'Заблокирован' : 'Разблокирован'} вход: ${people[tab]?.name ?? tab} ($tab)',
        reason: reason.isEmpty ? null : reason));
    _changed();
  }

  // ----------------------------------------------------------- forecast

  Future<void> recomputeForecast() async {
    var state = stays;
    final ex = Map.of(extra);
    final rows = <ForecastRow>[];
    for (final f in kRotationFiles) {
      final date = parseDate(f)!;
      if (!date.isAfter(appliedUntil)) continue;
      final r = Allocator(model, state, extra: ex).run(_lists[f]!);
      state = r.stays;
      ex.addAll(r.newPeople);
      rows.add(ForecastRow(r));
    }
    forecast = rows;
    _changed();
  }

  // -------------------------------------------------------------- rooms

  String? toggleRepair(Room room, {required String reason}) {
    final busy = (model.bedsByRoom[room.id] ?? const <Bed>[]).where((b) => stays.containsKey(b.id)).length;
    if (!room.repair && busy > 0) return 'В комнате живут $busy чел. Сначала переселите их.';
    room.repair = !room.repair;
    log.add(LogEntry(DateTime.now(), kAdminUser,
        room.repair ? 'Комната ${room.id} закрыта на ремонт' : 'Комната ${room.id} снята с ремонта',
        reason: reason.isEmpty ? null : reason));
    _changed();
    recomputeForecast();
    return null;
  }

  void evict(String bedId, {required String reason}) {
    final s = stays.remove(bedId);
    if (s == null) return;
    log.add(LogEntry(DateTime.now(), kAdminUser, 'Выселен ${people[s.personId]?.name ?? s.personId} из $bedId',
        reason: reason.isEmpty ? null : reason));
    _changed();
    recomputeForecast();
  }

  // -------------------------------------------------------------- sport

  int capacityOf(SportSlotTemplate t) => capacityOverride[_slotKey(t)] ?? t.capacity;

  String _slotKey(SportSlotTemplate t) => '${t.camp.name}|${t.weekday}|${t.startMin}|${t.kind.name}';

  void setCapacity(SportSlotTemplate t, int v) {
    final old = capacityOf(t);
    capacityOverride[_slotKey(t)] = v.clamp(1, 60);
    log.add(LogEntry(DateTime.now(), kAdminUser,
        'Вместимость «${kindTitle(t.kind)}» (${_wd(t.weekday)} ${_hm(t.startMin)}): $old → ${capacityOf(t)}'));
    _changed();
  }

  List<SportSlotTemplate> todaySlots() =>
      schedule.where((t) => t.weekday == kAdminNow.weekday).toList()..sort((a, b) => a.startMin.compareTo(b.startMin));

  AttendanceSlot attendanceOf(SportSlotTemplate t) => attendance[_slotKey(t)]!;

  void _buildAttendance() {
    var seed = 7;
    for (final t in schedule) {
      final camp = t.camp == Camp.camp2700 ? kCamp2700 : kPioneer;
      final pool = stays.values
          .map((s) => model.people[s.personId])
          .whereType<Person>()
          .where((p) => !p.isGuest && p.camp == camp && (t.startMin >= 20 * 60 || t.startMin < 8 * 60 ? !p.night : p.night || t.startMin == 17 * 60))
          .toList();
      final n = (t.capacity * (0.55 + (seed % 5) / 10)).round().clamp(0, pool.length);
      seed = (seed * 31 + 11) % 97;
      final picked = <(String, String)>[];
      for (var i = 0; i < n; i++) {
        final p = pool[(i * 37 + seed) % pool.length];
        if (picked.any((x) => x.$1 == p.id)) continue;
        picked.add((p.id, p.name));
      }
      attendance[_slotKey(t)] = AttendanceSlot(t, picked);
    }
  }

  void mark(SportSlotTemplate t, String tab, bool? came) {
    attendanceOf(t).marks[tab] = came;
    _changed();
  }

  void closeSession(SportSlotTemplate t) {
    final a = attendanceOf(t);
    var absent = 0;
    for (final n in a.names) {
      if (a.marks[n.$1] == null) {
        a.marks[n.$1] = false;
        absent++;
      }
    }
    final came = a.marks.values.where((v) => v == true).length;
    log.add(LogEntry(DateTime.now(), 'Инструктор ${t.instructor}',
        'Закрыто занятие «${kindTitle(t.kind)}» ${_hm(t.startMin)}: пришли $came, не пришли ${a.names.length - came}'
        '${absent > 0 ? ' (из них $absent не отмечены — записаны как неявка)' : ''}'));
    _changed();
  }

  static String _dmy(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
  static String _hm(int m) => '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
  static String _wd(int w) => const ['', 'Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'][w];
}

class AdminScope extends InheritedNotifier<AdminStore> {
  const AdminScope({required AdminStore store, required super.child, super.key}) : super(notifier: store);

  static AdminStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOrThrow<AdminScope>().notifier!;
}

extension on BuildContext {
  T dependOnInheritedWidgetOrThrow<T extends InheritedWidget>() => dependOnInheritedWidgetOfExactType<T>()!;
}

extension AdminContext on BuildContext {
  AdminStore get admin => AdminScope.of(this);
}
