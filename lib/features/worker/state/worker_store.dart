import 'dart:async';
import 'dart:convert';

import 'package:app_base/core/auth/activation_code.dart';
import 'package:app_base/features/worker/data/mock_data.dart';
import 'package:app_base/features/worker/domain/models.dart';
import 'package:app_base/features/worker/l10n/strings.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum LoginResult { ok, unknownTab, unknownPhone, wrongPin, blocked }

enum ActivationResult { ok, invalidOrExpired, alreadyUsed, weakPin }

enum RegisterResult { ok, invalidPhone, phoneTaken, emptyName }

enum BookResult { booked, queued, conflict, limit, past }

enum ThemePref { auto, light, dark }

enum NoticeKind { success, warning }

class HomeNotice {
  HomeNotice(this.kind, this.titleKey, this.textKey, this.args);

  final NoticeKind kind;
  final String titleKey;
  final String textKey;
  final Map<String, Object> args;
}

class StoreEvent {
  StoreEvent(this.text, {this.undo});

  final String text;
  final VoidCallback? undo;
}

class WorkerStore extends ChangeNotifier {
  WorkerStore(this._prefs) {
    lang = _prefs.getString(_kLang) ?? 'ru';
    textScale = _prefs.getDouble(_kScale) ?? 1.0;
    final savedTheme = (_prefs.getInt(_kTheme) ?? ThemePref.light.index)
        .clamp(0, ThemePref.values.length - 1);
    themePref = ThemePref.values[savedTheme];
    _loadRegistered();
    final saved = _prefs.getString(_kUser);
    if (saved != null) {
      user = findByTab(saved);
      if (user != null) {
        notices.addAll(_seedNotices(user!));
      }
    }
  }

  static const maxActivePerWeek = 4;
  static const _kLang = 'w.lang';
  static const _kScale = 'w.scale';
  static const _kTheme = 'w.theme';
  static const _kUser = 'w.user';
  static const _kPhones = 'w.phones';
  static const _kRegistered = 'w.registered_workers';
  static const _kPins = 'w.pins';

  final SharedPreferences _prefs;
  final Map<String, SportSession> _sessions = {};
  final Map<String, Booking> _bookings = {};
  final Map<String, Worker> _customWorkers = {};
  final Map<String, String> _phonesByTab = {};
  final _events = StreamController<StoreEvent>.broadcast();
  final List<HomeNotice> notices = [];
  Timer? _demoPromotion;

  Worker? user;
  late String lang;
  late double textScale;
  late ThemePref themePref;

  DateTime get now => kDemoNow;

  DateTime get today => DateTime(now.year, now.month, now.day);

  Stream<StoreEvent> get events => _events.stream;

  String t(String key, [Map<String, Object> args = const {}]) =>
      Strings.tr(lang, key, args);

  ThemeMode get themeMode => switch (themePref) {
        ThemePref.light => ThemeMode.light,
        ThemePref.dark => ThemeMode.dark,
        ThemePref.auto =>
          user?.shift == Shift.night ? ThemeMode.dark : ThemeMode.light,
      };

  static String _defaultDemoPhone(String tabNo) {
    final digits = tabNo.replaceAll(RegExp(r'\D'), '').padLeft(4, '0');
    return '55500${digits.substring(digits.length - 4)}';
  }

  void _loadRegistered() {
    final rawPhones = _prefs.getString(_kPhones);
    if (rawPhones != null) {
      final map = jsonDecode(rawPhones) as Map<String, dynamic>;
      map.forEach((k, v) => _phonesByTab[k] = '$v');
    }
    final rawWorkers = _prefs.getString(_kRegistered);
    if (rawWorkers != null) {
      final list = jsonDecode(rawWorkers) as List<dynamic>;
      for (final item in list) {
        final w = Worker.fromJson(item as Map<String, dynamic>);
        _customWorkers[w.tabNo] = w;
        if (w.phone.isNotEmpty) {
          _phonesByTab[w.tabNo] = normalizePhoneDigits(w.phone);
        }
      }
    }
  }

  void _saveRegistered() {
    unawaited(_prefs.setString(_kPhones, jsonEncode(_phonesByTab)));
    unawaited(
      _prefs.setString(
        _kRegistered,
        jsonEncode([for (final w in _customWorkers.values) w.toJson()]),
      ),
    );
  }

  Worker _withPhone(Worker w) {
    final p = _phonesByTab[w.tabNo] ??
        (w.phone.isNotEmpty ? normalizePhoneDigits(w.phone) : _defaultDemoPhone(w.tabNo));
    return w.copyWith(phone: p);
  }

  List<Worker> get allWorkers {
    final map = <String, Worker>{
      for (final w in kWorkers) w.tabNo: _withPhone(w),
      for (final e in _customWorkers.entries) e.key: _withPhone(e.value),
    };
    return map.values.toList();
  }

  Worker? findByTab(String tab) {
    final clean = tab.trim();
    if (clean.isEmpty) return null;
    final custom = _customWorkers[clean];
    if (custom != null) return _withPhone(custom);
    final base = kWorkers.where((w) => w.tabNo == clean).firstOrNull;
    return base == null ? null : _withPhone(base);
  }

  Worker? findByPhone(String rawPhone) {
    final norm = normalizePhoneDigits(rawPhone);
    if (norm.length != 9) return null;
    for (final w in allWorkers) {
      if (normalizePhoneDigits(w.phone) == norm) return w;
    }
    return null;
  }

  ({String pin, bool blocked})? _issuedPin(String tab) {
    final raw = _prefs.getString(_kPins);
    if (raw == null) return null;
    final r =
        (jsonDecode(raw) as Map<String, dynamic>)[tab] as Map<String, dynamic>?;
    return r == null
        ? null
        : (pin: r['pin'] as String, blocked: r['blocked'] == true);
  }

  void _savePin(String tab, String pin) {
    final raw = _prefs.getString(_kPins);
    final map = raw == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(jsonDecode(raw) as Map<String, dynamic>);
    map[tab] = {
      'pin': pin,
      'at': DateTime.now().toIso8601String(),
      'blocked': false,
    };
    unawaited(_prefs.setString(_kPins, jsonEncode(map)));
  }

  bool isKnownTab(String tab) => findByTab(tab) != null;

  bool isKnownPhone(String phone) => findByPhone(phone) != null;

  LoginResult login(String tab, String pin) {
    final w = findByTab(tab);
    if (w == null) return LoginResult.unknownTab;
    final issued = _issuedPin(w.tabNo);
    if (issued != null && issued.blocked) return LoginResult.blocked;
    if (pin != (issued?.pin ?? kDemoPin)) return LoginResult.wrongPin;
    _activateSession(w);
    return LoginResult.ok;
  }

  LoginResult loginByPhone(String rawPhone, String pin) {
    final w = findByPhone(rawPhone);
    if (w == null) return LoginResult.unknownPhone;
    return login(w.tabNo, pin);
  }

  Map<String, ActivationCode> _readActivationCodes() {
    final raw = _prefs.getString(kActivationCodesKey);
    if (raw == null) return {};
    final map = jsonDecode(raw) as Map<String, dynamic>;
    return map.map(
      (k, v) => MapEntry(k, ActivationCode.fromJson(v as Map<String, dynamic>)),
    );
  }

  /// Active (unused, non-expired) QR codes issued on this device.
  List<ActivationCode> get availableActivationCodes {
    final now = DateTime.now();
    return _readActivationCodes().values.where((c) => c.isValidAt(now)).toList()
      ..sort((a, b) => b.issuedAt.compareTo(a.issuedAt));
  }

  /// Looks up a one-time activation code either by QR URI (`jailoo://activate?...`)
  /// or by short 6-char code (`XXX-XXX`).
  ActivationCode? lookupActivationCode(String rawInput) {
    final now = DateTime.now();
    final stored = _readActivationCodes();

    final parsedQr = ActivationCode.tryParseQrPayload(rawInput);
    if (parsedQr != null) {
      final saved = stored[parsedQr.tabNo];
      if (saved != null && saved.code == parsedQr.code) {
        return saved.isValidAt(now) ? saved : null;
      }
      return parsedQr.isValidAt(now) ? parsedQr : null;
    }

    final normalized = ActivationCode.normalizeCode(rawInput);
    if (normalized.isEmpty) return null;
    for (final c in stored.values) {
      if (ActivationCode.normalizeCode(c.code) == normalized) {
        return c.isValidAt(now) ? c : null;
      }
    }
    return null;
  }

  static bool isWeakPin(String pin) {
    if (pin.length != 4 || int.tryParse(pin) == null) return true;
    if (pin.split('').toSet().length == 1) return true;
    const seq = '0123456789012';
    const rev = '9876543210987';
    return seq.contains(pin) || rev.contains(pin) || pin == '1111';
  }

  /// Consumes a one-time QR activation code, saves the worker's self-chosen PIN,
  /// and signs the worker in immediately.
  ActivationResult activateWithCode({
    required ActivationCode code,
    required String pin,
  }) {
    final now = DateTime.now();
    if (code.isExpiredAt(now)) return ActivationResult.invalidOrExpired;
    if (isWeakPin(pin)) return ActivationResult.weakPin;

    final stored = _readActivationCodes();
    final existing = stored[code.tabNo];
    if (existing != null && existing.code == code.code && existing.used) {
      return ActivationResult.alreadyUsed;
    }

    stored[code.tabNo] = code.copyWith(used: true);
    unawaited(
      _prefs.setString(
        kActivationCodesKey,
        jsonEncode(stored.map((k, v) => MapEntry(k, v.toJson()))),
      ),
    );
    _savePin(code.tabNo, pin);

    var worker = findByTab(code.tabNo);
    if (worker == null) {
      final camp = code.camp.contains('2700') ? Camp.camp2700 : Camp.pioneer;
      final shift = code.shift.toLowerCase().contains('ноч') ? Shift.night : Shift.day;
      worker = Worker(
        tabNo: code.tabNo,
        fullName: code.fullName,
        isFemale: false,
        department: code.dept.isEmpty ? 'Вахтовый персонал' : code.dept,
        position: 'Сотрудник',
        camp: camp,
        shift: shift,
        corpus: camp == Camp.camp2700 ? 'Л1' : 'П2',
        room: camp == Camp.camp2700 ? 'Л1-104' : 'П2-204',
        bed: 1,
        floor: 2,
        partnerName: '—',
        shiftStart: today,
        shiftEnd: today.add(const Duration(days: 15)),
        status: StayStatus.onSite,
        assignedBy: Assignment.algorithm,
        phone: _defaultDemoPhone(code.tabNo),
      );
      _customWorkers[worker.tabNo] = worker;
      _saveRegistered();
    }

    _activateSession(worker);
    return ActivationResult.ok;
  }

  RegisterResult registerWithPhone({
    required String rawPhone,
    required String fullName,
    required String pin,
    String? tabNo,
    Camp camp = Camp.pioneer,
    Shift shift = Shift.day,
    bool isFemale = false,
  }) {
    final norm = normalizePhoneDigits(rawPhone);
    if (norm.length != 9) return RegisterResult.invalidPhone;
    final cleanTab = (tabNo ?? '').trim();
    final existingByPhone = findByPhone(norm);
    if (existingByPhone != null && existingByPhone.tabNo != cleanTab) {
      return RegisterResult.phoneTaken;
    }

    final existingByTab = cleanTab.isEmpty ? null : findByTab(cleanTab);
    if (existingByTab != null) {
      final updatedName =
          fullName.trim().isEmpty ? existingByTab.fullName : fullName.trim();
      final updated = Worker(
        tabNo: existingByTab.tabNo,
        fullName: updatedName,
        isFemale: existingByTab.isFemale,
        department: existingByTab.department,
        position: existingByTab.position,
        camp: existingByTab.camp,
        shift: existingByTab.shift,
        corpus: existingByTab.corpus,
        room: existingByTab.room,
        bed: existingByTab.bed,
        floor: existingByTab.floor,
        partnerName: existingByTab.partnerName,
        shiftStart: existingByTab.shiftStart,
        shiftEnd: existingByTab.shiftEnd,
        status: existingByTab.status,
        assignedBy: existingByTab.assignedBy,
        phone: norm,
      );
      _phonesByTab[updated.tabNo] = norm;
      _customWorkers[updated.tabNo] = updated;
      _saveRegistered();
      _savePin(updated.tabNo, pin);
      _activateSession(updated);
      return RegisterResult.ok;
    }

    final name = fullName.trim();
    if (name.isEmpty) return RegisterResult.emptyName;

    var nextNum = 3001 + _customWorkers.length;
    while (findByTab('$nextNum') != null) {
      nextNum++;
    }
    final assignedTab =
        cleanTab.isNotEmpty && findByTab(cleanTab) == null ? cleanTab : '$nextNum';
    final corpus = isFemale && camp == Camp.pioneer
        ? 'П3'
        : camp == Camp.camp2700
            ? (shift == Shift.night ? 'Л2' : 'Л1')
            : 'П2';
    final floor = isFemale && camp == Camp.pioneer ? 2 : 1;
    final room = isFemale && camp == Camp.pioneer
        ? '204'
        : shift == Shift.night
            ? '108'
            : '104';

    final created = Worker(
      tabNo: assignedTab,
      fullName: name,
      isFemale: isFemale,
      department: camp == Camp.camp2700 ? 'Рудник' : 'ЗИФ',
      position: 'Сотрудник вахты',
      camp: camp,
      shift: shift,
      corpus: corpus,
      room: room,
      bed: 1,
      floor: floor,
      partnerName: '',
      shiftStart: today,
      shiftEnd: today.add(const Duration(days: 15)),
      status: StayStatus.onSite,
      assignedBy: Assignment.algorithm,
      phone: norm,
    );
    _phonesByTab[created.tabNo] = norm;
    _customWorkers[created.tabNo] = created;
    _saveRegistered();
    _savePin(created.tabNo, pin);
    _activateSession(created);
    return RegisterResult.ok;
  }

  void _activateSession(Worker w) {
    _demoPromotion?.cancel();
    user = w;
    _sessions.clear();
    _bookings.clear();
    notices
      ..clear()
      ..addAll(_seedNotices(w));
    unawaited(_prefs.setString(_kUser, w.tabNo));
    notifyListeners();
  }

  static List<HomeNotice> _seedNotices(Worker w) => [
        if (w.tabNo == '1022')
          HomeNotice(
            NoticeKind.warning,
            'notice.moveTitle',
            'notice.move',
            {
              'old': 'П1-205',
              'corpus': w.corpus,
              'room': w.room,
              'bed': w.bed,
            },
          ),
      ];

  void dismissNotice(HomeNotice n) {
    notices.remove(n);
    notifyListeners();
  }

  int get weekLeft {
    final weekEnd = today.add(const Duration(days: 7));
    final active = _bookings.values
        .where(
          (b) =>
              b.session.start.isAfter(now) && b.session.start.isBefore(weekEnd),
        )
        .length;
    return (maxActivePerWeek - active).clamp(0, maxActivePerWeek);
  }

  void logout() {
    _demoPromotion?.cancel();
    user = null;
    _sessions.clear();
    _bookings.clear();
    notices.clear();
    unawaited(_prefs.remove(_kUser));
    notifyListeners();
  }

  void setLang(String value) {
    lang = value;
    unawaited(_prefs.setString(_kLang, value));
    notifyListeners();
  }

  void setTextScale(double value) {
    textScale = value;
    unawaited(_prefs.setDouble(_kScale, value));
    notifyListeners();
  }

  void setTheme(ThemePref value) {
    themePref = value;
    unawaited(_prefs.setInt(_kTheme, value.index));
    notifyListeners();
  }

  List<DateTime> get bookableDays {
    final u = user;
    if (u == null || u.status != StayStatus.onSite) return const [];
    final days = <DateTime>[];
    for (var i = 0; i < 7; i++) {
      final d = today.add(Duration(days: i));
      if (d.isBefore(u.shiftStart) || !d.isBefore(u.shiftEnd)) continue;
      days.add(d);
    }
    return days;
  }

  List<SportSession> sessionsOn(DateTime day) {
    final u = user;
    if (u == null) return const [];
    final list = kSchedule
        .where((s) => s.camp == u.camp && s.weekday == day.weekday)
        .map((tpl) => _session(tpl, day))
        .toList()
      ..sort((a, b) => a.template.startMin.compareTo(b.template.startMin));
    return list;
  }

  SportSession _session(SportSlotTemplate tpl, DateTime day) {
    final probe = SportSession(
      template: tpl,
      date: day,
      othersBooked: 0,
      othersWaiting: 0,
    );
    return _sessions.putIfAbsent(probe.id, () {
      final (booked, waiting) = _mockLoad(tpl, day);
      probe
        ..othersBooked = booked
        ..othersWaiting = waiting;
      return probe;
    });
  }

  (int, int) _mockLoad(SportSlotTemplate tpl, DateTime day) {
    final seed = (tpl.startMin * 31 +
            day.day * 17 +
            day.month * 7 +
            tpl.kind.index * 13 +
            tpl.camp.index * 5) %
        100;
    final cap = tpl.capacity;
    if (tpl.camp == Camp.camp2700 && tpl.startMin == 17 * 60) {
      return (cap, 2 + seed % 3);
    }
    if (tpl.kind == SportKind.football && day == today) return (cap, 1);
    final share = switch (tpl.startMin) {
      < 8 * 60 => 0.25 + seed / 400,
      < 19 * 60 => 0.55 + seed / 300,
      _ => 0.70 + seed / 400,
    };
    final booked = (cap * share).round().clamp(0, cap - 1);
    return (booked, 0);
  }

  bool fitsShift(SportSession s) =>
      !(user?.overlapsWork(s.template.startMin, s.template.endMin) ?? false);

  bool isPast(SportSession s) => !s.start.isAfter(now);

  Booking? bookingFor(SportSession s) => _bookings[s.id];

  int bookedCount(SportSession s) =>
      s.othersBooked +
      (_bookings[s.id]?.status == BookingStatus.booked ? 1 : 0);

  int freePlaces(SportSession s) => s.capacity - bookedCount(s);

  int queueLength(SportSession s) =>
      s.othersWaiting +
      (_bookings[s.id]?.status == BookingStatus.waitlist ? 1 : 0);

  List<Booking> get myBookings {
    final list = _bookings.values
        .where((b) => b.session.end.isAfter(now))
        .toList()
      ..sort((a, b) => a.session.start.compareTo(b.session.start));
    return list;
  }

  Booking? get nextBooking => myBookings
      .where((b) => b.status == BookingStatus.booked)
      .firstOrNull;

  BookResult book(SportSession s) {
    if (user == null) return BookResult.past;
    if (isPast(s)) return BookResult.past;
    if (_bookings.containsKey(s.id)) return BookResult.conflict;
    final overlaps = _bookings.values.any(
      (b) =>
          b.session.start.isBefore(s.end) && s.start.isBefore(b.session.end),
    );
    if (overlaps) return BookResult.conflict;
    final weekEnd = today.add(const Duration(days: 7));
    final active = _bookings.values
        .where(
          (b) =>
              b.session.start.isAfter(now) && b.session.start.isBefore(weekEnd),
        )
        .length;
    if (active >= maxActivePerWeek) return BookResult.limit;

    if (freePlaces(s) > 0) {
      _bookings[s.id] = Booking(session: s, status: BookingStatus.booked);
      notifyListeners();
      return BookResult.booked;
    }
    _bookings[s.id] = Booking(
      session: s,
      status: BookingStatus.waitlist,
      position: s.othersWaiting + 1,
    );
    _scheduleDemoPromotion(s);
    notifyListeners();
    return BookResult.queued;
  }

  VoidCallback cancel(SportSession s) {
    final removed = _bookings.remove(s.id);
    if (removed == null) return () {};
    if (removed.status == BookingStatus.booked && s.othersWaiting > 0) {
      s.othersWaiting -= 1;
      s.othersBooked += 1;
    }
    notifyListeners();
    return () {
      if (user == null || _bookings.containsKey(s.id)) return;
      if (removed.status == BookingStatus.booked && freePlaces(s) <= 0) {
        _bookings[s.id] = Booking(
          session: s,
          status: BookingStatus.waitlist,
          position: s.othersWaiting + 1,
        );
      } else {
        _bookings[s.id] = removed;
      }
      notifyListeners();
    };
  }

  void _scheduleDemoPromotion(SportSession s) {
    _demoPromotion?.cancel();
    _demoPromotion = Timer(const Duration(seconds: 8), () {
      if (user == null) return;
      final b = _bookings[s.id];
      if (b == null || b.status != BookingStatus.waitlist) return;
      s
        ..othersWaiting = 0
        ..othersBooked = s.capacity - 1;
      b
        ..status = BookingStatus.booked
        ..position = 0;
      notices.insert(
        0,
        HomeNotice(
          NoticeKind.success,
          'notice.promotedTitle',
          'notice.promoted',
          {
            'what':
                '${t('kind.${s.template.kind.name}')} (${s.date == today ? t('sport.today').toLowerCase() : Strings.short(s.date)}, ${Strings.hm(s.template.startMin)})',
          },
        ),
      );
      _events.add(
        StoreEvent(
          t('res.promoted', {
            'what':
                '${t('kind.${s.template.kind.name}')}, ${Strings.hm(s.template.startMin)}',
          }),
        ),
      );
      notifyListeners();
    });
  }

  void emit(StoreEvent e) => _events.add(e);

  @override
  void dispose() {
    _demoPromotion?.cancel();
    unawaited(_events.close());
    super.dispose();
  }
}

class WorkerScope extends InheritedNotifier<WorkerStore> {
  const WorkerScope({
    required WorkerStore store,
    required super.child,
    super.key,
  }) : super(notifier: store);

  static WorkerStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WorkerScope>()!.notifier!;

  static WorkerStore read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<WorkerScope>()!.notifier!;
}

extension WorkerContext on BuildContext {
  WorkerStore get store => WorkerScope.of(this);

  String tr(String key, [Map<String, Object> args = const {}]) =>
      WorkerScope.of(this).t(key, args);
}
