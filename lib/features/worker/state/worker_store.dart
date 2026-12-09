import 'dart:async';

import 'package:app_base/features/worker/data/mock_data.dart';
import 'package:app_base/features/worker/domain/models.dart';
import 'package:app_base/features/worker/l10n/strings.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum LoginResult { ok, unknownTab, wrongPin }

enum BookResult { booked, queued, conflict, limit, past }

enum ThemePref { auto, light, dark }

/// One-off message for the shell to show as a snackbar.
enum NoticeKind { success, warning }

/// Important change shown as a banner above «Моя комната» until closed.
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

/// App state for the worker app. Mock data stands in for the camp server;
/// the rules (capacity, waitlist, weekly limit) are enforced here the same
/// way the server would enforce them.
class WorkerStore extends ChangeNotifier {
  WorkerStore(this._prefs) {
    lang = _prefs.getString(_kLang) ?? 'ru';
    textScale = _prefs.getDouble(_kScale) ?? 1.0;
    themePref = ThemePref.values[_prefs.getInt(_kTheme) ?? ThemePref.light.index];
    final saved = _prefs.getString(_kUser);
    if (saved != null) {
      user = kWorkers.where((w) => w.tabNo == saved).firstOrNull;
      if (user != null) notices.addAll(_seedNotices(user!));
    }
  }

  static const maxActivePerWeek = 4;
  static const _kLang = 'w.lang';
  static const _kScale = 'w.scale';
  static const _kTheme = 'w.theme';
  static const _kUser = 'w.user';

  final SharedPreferences _prefs;
  final Map<String, SportSession> _sessions = {};
  final Map<String, Booking> _bookings = {};
  final _events = StreamController<StoreEvent>.broadcast();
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

  // ---------------------------------------------------------------- session

  bool isKnownTab(String tab) => kWorkers.any((w) => w.tabNo == tab);

  LoginResult login(String tab, String pin) {
    final w = kWorkers.where((w) => w.tabNo == tab).firstOrNull;
    if (w == null) return LoginResult.unknownTab;
    if (pin != kDemoPin) return LoginResult.wrongPin;
    user = w;
    _bookings.clear();
    notices
      ..clear()
      ..addAll(_seedNotices(w));
    _prefs.setString(_kUser, tab);
    notifyListeners();
    return LoginResult.ok;
  }

  final List<HomeNotice> notices = [];

  /// Demo: the commandant closed a room, the worker was moved (data from the admin).
  static List<HomeNotice> _seedNotices(Worker w) => [
        if (w.tabNo == '1022')
          HomeNotice(NoticeKind.warning, 'notice.moveTitle', 'notice.move',
              {'old': 'П1-205', 'corpus': w.corpus, 'room': w.room, 'bed': w.bed}),
      ];

  void dismissNotice(HomeNotice n) {
    notices.remove(n);
    notifyListeners();
  }

  /// Bookings left this week under the limit of [maxActivePerWeek].
  int get weekLeft {
    final weekEnd = today.add(const Duration(days: 7));
    final active = _bookings.values
        .where((b) => b.session.start.isAfter(now) && b.session.start.isBefore(weekEnd))
        .length;
    return (maxActivePerWeek - active).clamp(0, maxActivePerWeek);
  }

  void logout() {
    _demoPromotion?.cancel();
    user = null;
    _bookings.clear();
    _prefs.remove(_kUser);
    notifyListeners();
  }

  void setLang(String value) {
    lang = value;
    _prefs.setString(_kLang, value);
    notifyListeners();
  }

  void setTextScale(double value) {
    textScale = value;
    _prefs.setDouble(_kScale, value);
    notifyListeners();
  }

  void setTheme(ThemePref value) {
    themePref = value;
    _prefs.setInt(_kTheme, value.index);
    notifyListeners();
  }

  // ---------------------------------------------------------------- schedule

  /// Days the worker can book: only while on site, at most a week ahead.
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
        template: tpl, date: day, othersBooked: 0, othersWaiting: 0);
    return _sessions.putIfAbsent(probe.id, () {
      final (booked, waiting) = _mockLoad(tpl, day);
      probe
        ..othersBooked = booked
        ..othersWaiting = waiting;
      return probe;
    });
  }

  /// Deterministic mock occupancy that mirrors real demand: the only
  /// night-shift slot at 2700 is always full, mornings are quiet.
  (int, int) _mockLoad(SportSlotTemplate tpl, DateTime day) {
    final seed = (tpl.startMin * 31 + day.day * 17 + day.month * 7 +
            tpl.kind.index * 13 + tpl.camp.index * 5) %
        100;
    final cap = tpl.capacity;
    if (tpl.camp == Camp.camp2700 && tpl.startMin == 17 * 60) {
      return (cap, 2 + seed % 3);
    }
    // Demo scenario: today's football is full, so the waitlist can be shown.
    if (tpl.kind == SportKind.football && day == today) return (cap, 1);
    final share = switch (tpl.startMin) {
      < 8 * 60 => 0.25 + seed / 400, // 06:00
      < 19 * 60 => 0.55 + seed / 300, // 17:00
      _ => 0.70 + seed / 400, // evening
    };
    final booked = (cap * share).round().clamp(0, cap - 1);
    return (booked, 0);
  }

  bool fitsShift(SportSession s) =>
      !(user?.overlapsWork(s.template.startMin, s.template.endMin) ?? false);

  bool isPast(SportSession s) => !s.start.isAfter(now);

  Booking? bookingFor(SportSession s) => _bookings[s.id];

  int bookedCount(SportSession s) =>
      s.othersBooked + (_bookings[s.id]?.status == BookingStatus.booked ? 1 : 0);

  int freePlaces(SportSession s) => s.capacity - bookedCount(s);

  int queueLength(SportSession s) =>
      s.othersWaiting + (_bookings[s.id]?.status == BookingStatus.waitlist ? 1 : 0);

  List<Booking> get myBookings {
    final list = _bookings.values.where((b) => b.session.end.isAfter(now)).toList()
      ..sort((a, b) => a.session.start.compareTo(b.session.start));
    return list;
  }

  Booking? get nextBooking => myBookings
      .where((b) => b.status == BookingStatus.booked)
      .firstOrNull;

  // ---------------------------------------------------------------- booking

  BookResult book(SportSession s) {
    if (isPast(s)) return BookResult.past;
    if (_bookings.containsKey(s.id)) return BookResult.conflict;
    final overlaps = _bookings.values.any((b) =>
        b.session.start.isBefore(s.end) && s.start.isBefore(b.session.end));
    if (overlaps) return BookResult.conflict;
    final weekEnd = today.add(const Duration(days: 7));
    final active = _bookings.values
        .where((b) => b.session.start.isAfter(now) && b.session.start.isBefore(weekEnd))
        .length;
    if (active >= maxActivePerWeek) return BookResult.limit;

    // The capacity check and the write happen together, as in one server
    // transaction: the last free place can only be taken once.
    if (freePlaces(s) > 0) {
      _bookings[s.id] = Booking(session: s, status: BookingStatus.booked);
      notifyListeners();
      return BookResult.booked;
    }
    _bookings[s.id] = Booking(
        session: s, status: BookingStatus.waitlist, position: s.othersWaiting + 1);
    _scheduleDemoPromotion(s);
    notifyListeners();
    return BookResult.queued;
  }

  /// Cancels a booking or leaves the queue. Returns an undo callback.
  VoidCallback cancel(SportSession s) {
    final removed = _bookings.remove(s.id);
    if (removed == null) return () {};
    if (removed.status == BookingStatus.booked && s.othersWaiting > 0) {
      // The freed place goes to the first person in the queue.
      s.othersWaiting -= 1;
      s.othersBooked += 1;
    }
    notifyListeners();
    return () {
      if (_bookings.containsKey(s.id)) return;
      if (removed.status == BookingStatus.booked && freePlaces(s) <= 0) {
        // Someone took the place meanwhile: rejoin as queue instead.
        _bookings[s.id] = Booking(
            session: s, status: BookingStatus.waitlist, position: s.othersWaiting + 1);
      } else {
        _bookings[s.id] = removed;
      }
      notifyListeners();
    };
  }

  /// Demo only: somebody ahead cancels after a few seconds, so the jury can
  /// watch the place move to the user automatically.
  void _scheduleDemoPromotion(SportSession s) {
    _demoPromotion?.cancel();
    _demoPromotion = Timer(const Duration(seconds: 8), () {
      final b = _bookings[s.id];
      if (b == null || b.status != BookingStatus.waitlist) return;
      // Those ahead in the queue gave up their turn (demo simplification).
      s
        ..othersWaiting = 0
        ..othersBooked = s.capacity - 1;
      b
        ..status = BookingStatus.booked
        ..position = 0;
      notices.insert(0, HomeNotice(NoticeKind.success, 'notice.promotedTitle', 'notice.promoted', {
        'what': '${t('kind.${s.template.kind.name}')} (${s.date == today ? t('sport.today').toLowerCase() : Strings.short(s.date)}, ${Strings.hm(s.template.startMin)})',
      }));
      _events.add(StoreEvent(t('res.promoted', {
        'what':
            '${t('kind.${s.template.kind.name}')}, ${Strings.hm(s.template.startMin)}',
      })));
      notifyListeners();
    });
  }

  void emit(StoreEvent e) => _events.add(e);

  @override
  void dispose() {
    _demoPromotion?.cancel();
    _events.close();
    super.dispose();
  }
}

/// Exposes [WorkerStore] to the widget tree and rebuilds on change.
class WorkerScope extends InheritedNotifier<WorkerStore> {
  const WorkerScope({required WorkerStore store, required super.child, super.key})
      : super(notifier: store);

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
