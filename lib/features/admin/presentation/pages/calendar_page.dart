import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/admin/presentation/admin_ui.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Календарь занятости «кровати × даты» — перенос features/timeline из Altyn-Alyans-Our-Era-soft
/// на данные десктопа: текущие проживания, плановые заезды по прогнозу пересменок
/// (и черновику загруженного списка), гости и нехватка мест на пересменку.
/// Строки строятся лениво (ListView.builder), полосы позиционируются абсолютно.

const double _rowH = 36;
const double _monthH = 22;
const double _dayH = 36;
const double _freeH = 28;
const double _headH = _monthH + _dayH + _freeH;
const double _labelW = 190;
const _periods = [7, 14, 30, 90];
const _freeFill = Color(0xFFDDF3F1);
const _freeLine = Color(0xFF8ACFCA);
const _plannedFill = Color(0xFFE6E6E6);
const _monthNames = ['', 'январь', 'февраль', 'март', 'апрель', 'май', 'июнь', 'июль', 'август', 'сентябрь', 'октябрь', 'ноябрь', 'декабрь'];
const _wd = ['', 'пн', 'вт', 'ср', 'чт', 'пт', 'сб', 'вс'];

DateTime _day(DateTime d) => DateTime.utc(d.year, d.month, d.day);
DateTime _add(DateTime d, int n) => DateTime.utc(d.year, d.month, d.day + n);
int _diff(DateTime a, DateTime b) => _day(b).difference(_day(a)).inDays;
bool _weekend(DateTime d) => d.weekday >= DateTime.saturday;

String _plural(int n, String one, String few, String many) {
  final m10 = n % 10, m100 = n % 100;
  if (m10 == 1 && m100 != 11) return one;
  if (m10 >= 2 && m10 <= 4 && (m100 < 12 || m100 > 14)) return few;
  return many;
}

enum _Filter { all, free }

String _filterLabel(_Filter f) => switch (f) {
      _Filter.all => 'Все кровати',
      _Filter.free => 'Только где есть места',
    };

/// Одно проживание на кровати: текущее или плановое (по прогнозу пересменок).
class _Item {
  const _Item(this.stay, this.person, {required this.planned});

  final Stay stay;
  final Person? person;
  final bool planned;
}

/// Нехватка мест на дату пересменки (в выбранном лагере).
class _Shortage {
  const _Shortage(this.date, this.kind, this.missing, this.file);

  final DateTime date;
  final String kind; // total | female | guest
  final int missing;
  final String file;
}

const _kindTitle = {'total': 'Всего', 'female': 'Женские кровати', 'guest': 'Гости'};

class _Data {
  _Data({
    required this.days,
    required this.beds,
    required this.items,
    required this.freeDays,
    required this.freeByDay,
    required this.shortages,
    required this.occ,
  });

  final List<DateTime> days;
  final List<Bed> beds;
  final Map<String, List<_Item>> items;
  final Map<String, int> freeDays;
  final List<int> freeByDay;
  final List<_Shortage> shortages;

  /// Per bed: 1 — occupied that day, 0 — free (repair rooms are all 1).
  final Map<String, Uint8List> occ;
}

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  // Период и масштаб запоминаются между переходами по меню
  static int _period = 30;

  String camp = kPioneer;
  String? corpus;
  DateTime from = _day(kAdminNow);
  static _Filter filter = _Filter.free;
  String q = '';
  Timer? _debounce;
  final _search = TextEditingController();
  final _h = ScrollController();
  final _v = ScrollController();
  final _hover = ValueNotifier<int?>(null);

  Object? _key;
  _Data? _data;

  DateTime get _today => _day(kAdminNow);

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _h.dispose();
    _v.dispose();
    _hover.dispose();
    super.dispose();
  }

  _Data _compute(AdminStore s) {
    final n = _period;
    final to = _add(from, n);
    final days = [for (var i = 0; i < n; i++) _add(from, i)];
    final beds = s.bedsOf(camp: camp, corpus: corpus).toList()
      ..sort((a, b) {
        final c = a.roomId.compareTo(b.roomId);
        return c != 0 ? c : a.number.compareTo(b.number);
      });
    final ids = {for (final b in beds) b.id};

    // Люди из прогноза ещё не в справочнике (новички) — берём из результатов распределения
    final newPeople = <String, Person>{
      for (final f in s.forecast) ...f.result.newPeople,
      if (s.draft != null) ...s.draft!.newPeople,
    };
    Person? personOf(String id) => s.people[id] ?? newPeople[id];

    final items = <String, List<_Item>>{};
    final seen = <String>{};
    void addFrom(Map<String, Stay> m, {required bool planned}) {
      for (final st in m.values) {
        if (!ids.contains(st.bedId)) continue;
        if (_diff(from, st.to) <= 0 || _diff(st.from, to) <= 0) continue; // вне периода
        if (!seen.add('${st.bedId}|${st.personId}|${_day(st.from)}')) continue;
        (items[st.bedId] ??= []).add(_Item(st, personOf(st.personId), planned: planned));
      }
    }

    addFrom(s.stays, planned: false);
    for (final f in s.forecast) {
      addFrom(f.result.stays, planned: true);
    }
    if (s.draft != null) addFrom(s.draft!.stays, planned: true);

    // Занятость по дням и свободные кровати
    final freeDays = <String, int>{};
    final freeByDay = List<int>.filled(n, 0);
    final occ = <String, Uint8List>{};
    for (final b in beds) {
      final repair = s.model.roomById[b.roomId]!.repair;
      final row = Uint8List(n);
      for (final it in items[b.id] ?? const <_Item>[]) {
        final a = math.max(0, _diff(from, it.stay.from));
        final e = math.min(n, _diff(from, it.stay.to));
        for (var d = a; d < e; d++) {
          row[d] = 1;
        }
      }
      if (repair) row.fillRange(0, n, 1);
      occ[b.id] = row;
      var free = 0;
      if (!repair) {
        for (var d = 0; d < n; d++) {
          if (row[d] == 0) {
            free++;
            freeByDay[d]++;
          }
        }
      }
      freeDays[b.id] = free;
    }

    // Нехватка мест: кому на пересменку не нашлось кровати в этом лагере
    final shortages = <_Shortage>[];
    for (final f in s.forecast) {
      final r = f.result;
      final d = _day(r.date);
      if (d.isBefore(from) || !d.isBefore(to)) continue;
      final here = r.noPlace.where((x) => x.person.camp == camp).toList();
      if (here.isEmpty) continue;
      shortages.add(_Shortage(d, 'total', here.length, r.fileName));
      final fem = here.where((x) => x.person.female).length;
      if (fem > 0) shortages.add(_Shortage(d, 'female', fem, r.fileName));
      final gst = here.where((x) => x.person.isGuest).length;
      if (gst > 0) shortages.add(_Shortage(d, 'guest', gst, r.fileName));
    }

    return _Data(days: days, beds: beds, items: items, freeDays: freeDays, freeByDay: freeByDay, shortages: shortages, occ: occ);
  }

  void _shift(int k) => setState(() => from = _add(from, k * math.max(7, (_period / 2).round())));

  void _openBed(Bed bed) {
    final room = context.admin.model.roomById[bed.roomId]!;
    context.go('/admin/rooms?camp=${Uri.encodeQueryComponent(room.camp)}&corpus=${Uri.encodeQueryComponent(room.corpus)}');
  }

  @override
  Widget build(BuildContext context) {
    final s = context.admin;
    final key = (s.version, camp, corpus, from, _period);
    if (key != _key || _data == null) {
      _key = key;
      _data = _compute(s);
    }
    final d = _data!;
    final ql = q.toLowerCase();
    final beds = d.beds.where((b) {
      final free = d.freeDays[b.id] ?? 0;
      if (filter == _Filter.free && free == 0) return false;
      if (ql.isEmpty) return true;
      return b.id.toLowerCase().contains(ql) ||
          b.roomId.toLowerCase().contains(ql) ||
          (d.items[b.id]?.any((i) => (i.person?.name.toLowerCase().contains(ql) ?? false) || i.stay.personId.contains(ql)) ?? false);
    }).toList();
    final last = _add(from, _period - 1);

    return AdminListPage(
      title: 'Календарь занятости',
      subtitle: 'Кровати × даты: проживания, плановые заезды по пересменкам, гости и нехватка мест',
      header: [
        Wrap(spacing: 12, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Segments<String>(
            values: const [kPioneer, kCamp2700],
            value: camp,
            label: campShort,
            onChanged: (v) => setState(() {
              camp = v;
              corpus = null;
            }),
          ),
          Segments<String?>(
            values: [null, ...s.corpora(camp)],
            value: corpus,
            label: (v) => v ?? 'Все корпуса',
            onChanged: (v) => setState(() => corpus = v),
          ),
          SizedBox(
            width: 320,
            child: TextField(
              controller: _search,
              onChanged: (v) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 140), () => setState(() => q = v.trim()));
              },
              decoration: InputDecoration(
                hintText: 'Комната, ФИО или таб. №',
                prefixIcon: const Icon(Icons.search, color: AA.gray),
                suffixIcon: q.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close, color: AA.gray),
                        onPressed: () {
                          _search.clear();
                          setState(() => q = '');
                        },
                      ),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 12, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
          _navButton(Icons.chevron_left, 'Раньше', () => _shift(-1)),
          SizedBox(
            width: 250,
            child: Text('${dmy(from)} — ${dmy(last)}',
                maxLines: 1,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, fontFeatures: AA.tnum)),
          ),
          _navButton(Icons.chevron_right, 'Позже', () => _shift(1)),
          if (from != _today) Btn('К сегодня', small: true, kind: BtnKind.dark, onPressed: () => setState(() => from = _today)),
          Segments<int>(
            values: _periods,
            value: _period,
            label: (p) => switch (p) { 7 => 'Неделя', 14 => '2 недели', 30 => 'Месяц', _ => '3 месяца' },
            onChanged: (p) => setState(() => _period = p),
          ),
          Segments<_Filter>(values: _Filter.values, value: filter, label: _filterLabel, onChanged: (f) => setState(() => filter = f)),
        ]),
        const SizedBox(height: 16),
        _summary(d),
        const SizedBox(height: 14),
        _legend(beds.length),
        const SizedBox(height: 10),
      ],
      table: _grid(s, d, beds),
    );
  }

  Widget _navButton(IconData icon, String tip, VoidCallback onTap) => Tooltip(
        message: tip,
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AA.rButton), side: const BorderSide(color: AA.gray300)),
          child: InkWell(
            borderRadius: BorderRadius.circular(AA.rButton),
            onTap: onTap,
            child: SizedBox(width: 44, height: 44, child: Icon(icon, color: AA.black)),
          ),
        ),
      );

  /// The three answers a commandant needs before looking at the grid.
  Widget _summary(_Data d) {
    final todayIdx = _diff(from, _today);
    final freeNow = todayIdx >= 0 && todayIdx < d.freeByDay.length ? d.freeByDay[todayIdx] : null;
    var minI = 0;
    for (var i = 1; i < d.freeByDay.length; i++) {
      if (d.freeByDay[i] < d.freeByDay[minI]) minI = i;
    }
    final minFree = d.freeByDay.isEmpty ? 0 : d.freeByDay[minI];
    final totals = d.shortages.where((x) => x.kind == 'total').toList();

    Widget card({required String label, required String value, required String note, Color color = AA.black, VoidCallback? onTap}) =>
        Expanded(
          child: Material(
            color: AA.gray100,
            borderRadius: BorderRadius.circular(AA.rInput),
            child: InkWell(
              borderRadius: BorderRadius.circular(AA.rInput),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label.toUpperCase(), style: AA.label(AA.orange)),
                  const SizedBox(height: 6),
                  Text(value, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w500, color: color, fontFeatures: AA.tnum)),
                  const SizedBox(height: 2),
                  Text(note, style: const TextStyle(fontSize: 13, color: AA.gray)),
                ]),
              ),
            ),
          ),
        );

    return Row(children: [
      card(
        label: freeNow != null ? 'Свободно сегодня' : 'Свободно ${dmy(from)}',
        value: '${freeNow ?? (d.freeByDay.isEmpty ? 0 : d.freeByDay.first)}',
        note: '${_plural(freeNow ?? 0, 'кровать', 'кровати', 'кроватей')} · ${campShort(camp)}${corpus != null ? ' · $corpus' : ''}',
        color: AA.norma,
      ),
      const SizedBox(width: 12),
      card(
        label: 'Меньше всего мест',
        value: '$minFree',
        note: d.days.isEmpty ? '' : '${dmy(d.days[minI])}, ${_wd[d.days[minI].weekday]}',
        color: minFree == 0 ? AA.avariya : minFree <= 5 ? AA.orange : AA.black,
        onTap: d.days.isEmpty ? null : () => setState(() => from = d.days[minI]),
      ),
      const SizedBox(width: 12),
      totals.isEmpty
          ? card(label: 'Нехватка мест', value: 'Нет', note: 'всем хватает за период', color: AA.norma)
          : card(
              label: 'Нехватка мест',
              value: '−${totals.first.missing}',
              note: 'пересменка ${dmy(totals.first.date)}${_extra(d, totals.first.date)}'
                  '${totals.length > 1 ? ' и ещё ${totals.length - 1}' : ''} · нажмите',
              color: AA.avariya,
              onTap: () => setState(() => from = totals.first.date),
            ),
    ]);
  }

  Widget _legend(int count) {
    Widget sw(Widget box, String text) => Row(mainAxisSize: MainAxisSize.min, children: [box, const SizedBox(width: 6), Text(text)]);
    Widget box(Color fill, {Color? border, IconData? icon}) => Container(
          width: 30,
          height: 16,
          decoration: BoxDecoration(
            color: fill,
            border: Border.all(color: border ?? fill, width: border != null ? 1.5 : 0),
            borderRadius: BorderRadius.circular(4),
          ),
          child: icon != null ? Icon(icon, size: 11, color: AA.yellow) : null,
        );
    return DefaultTextStyle.merge(
      style: const TextStyle(fontSize: 13, color: AA.darkGray),
      child: Row(children: [
        Expanded(
          child: Wrap(spacing: 20, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            sw(box(_freeFill, border: _freeLine), 'Свободно'),
            sw(box(AA.inverted), 'Живёт сейчас'),
            sw(box(AA.inverted, icon: Icons.nightlight_round), 'Ночная смена'),
            sw(box(_plannedFill, border: AA.lightGray), 'Приедет по пересменке'),
            sw(box(AA.yellowSoft, border: AA.orange), 'Гость'),
            sw(Container(width: 3, height: 16, color: AA.orange), 'Сегодня'),
          ]),
        ),
        Text('$count ${_plural(count, 'кровать', 'кровати', 'кроватей')} · клик откроет комнату',
            style: const TextStyle(fontSize: 13, color: AA.gray)),
      ]),
    );
  }

  String _extra(_Data d, DateTime date) {
    final f = d.shortages.where((x) => x.date == date && x.kind == 'female').firstOrNull?.missing ?? 0;
    final g = d.shortages.where((x) => x.date == date && x.kind == 'guest').firstOrNull?.missing ?? 0;
    final parts = [if (f > 0) 'женщин $f', if (g > 0) 'гостей $g'];
    return parts.isEmpty ? '' : ' (${parts.join(', ')})';
  }

  // ------------------------------------------------------------------ сетка

  Widget _sticky({required double top, required double height, required Widget child}) => AnimatedBuilder(
        animation: _h,
        child: child,
        builder: (_, c) => Positioned(left: _h.hasClients ? _h.offset : 0, top: top, width: _labelW, height: height, child: c!),
      );

  Widget _grid(AdminStore s, _Data d, List<Bed> beds) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AA.rCard),
        border: Border.all(color: AA.gray200),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(builder: (context, c) {
        final n = d.days.length;
        final dayW = math.max(_period > 30 ? 16.0 : 30.0, ((c.maxWidth - _labelW) / n).floorToDouble());
        final width = _labelW + n * dayW;
        final todayIdx = _diff(from, _today);
        final kinds = [for (final k in ['total', 'female', 'guest']) if (d.shortages.any((x) => x.kind == k)) k];
        return Scrollbar(
          controller: _h,
          thumbVisibility: true,
          child: SingleChildScrollView(
            controller: _h,
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: width,
              height: c.maxHeight,
              child: Column(children: [
                _header(d, dayW, width, todayIdx),
                for (final k in kinds) _shortageRow(d, k, dayW, width),
                Expanded(
                  child: beds.isEmpty
                      ? const Align(
                          alignment: Alignment(-0.9, -0.8),
                          child: Text('Нет кроватей по условиям', style: TextStyle(fontSize: 16, color: AA.gray)),
                        )
                      : ListView.builder(
                          controller: _v,
                          itemExtent: _rowH,
                          itemCount: beds.length,
                          itemBuilder: (_, i) => _row(s, d, beds, i, dayW, width, todayIdx),
                        ),
                ),
              ]),
            ),
          ),
        );
      }),
    );
  }

  Widget _header(_Data d, double dayW, double width, int todayIdx) {
    final n = d.days.length;
    final months = <(int start, int len, DateTime m)>[];
    for (var i = 0; i < n; i++) {
      final day = d.days[i];
      if (months.isNotEmpty && months.last.$3.month == day.month && months.last.$3.year == day.year) {
        final l = months.removeLast();
        months.add((l.$1, l.$2 + 1, l.$3));
      } else {
        months.add((i, 1, day));
      }
    }
    const small = TextStyle(fontSize: 11, fontWeight: FontWeight.w500, letterSpacing: 0.6, color: AA.gray);
    return Container(
      width: width,
      height: _headH,
      decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: AA.gray300))),
      child: Stack(children: [
        for (final m in months)
          Positioned(
            left: _labelW + m.$1 * dayW,
            top: 0,
            width: m.$2 * dayW,
            height: _monthH,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              alignment: Alignment.centerLeft,
              decoration: const BoxDecoration(
                border: Border(left: BorderSide(color: AA.gray300), bottom: BorderSide(color: AA.gray200)),
              ),
              child: m.$2 * dayW >= 60
                  ? Text('${_monthNames[m.$3.month]} ${m.$3.year}'.toUpperCase(),
                      maxLines: 1, overflow: TextOverflow.clip, style: small.copyWith(color: AA.orange))
                  : null,
            ),
          ),
        for (var i = 0; i < n; i++)
          Positioned(
            left: _labelW + i * dayW,
            top: _monthH,
            width: dayW,
            height: _dayH,
            child: Container(
              decoration: BoxDecoration(
                color: i == todayIdx ? AA.yellow : _weekend(d.days[i]) ? AA.gray100 : null,
                // Скругление Flutter допускает только без несимметричной рамки — у «сегодня» рамки нет
                borderRadius: i == todayIdx ? const BorderRadius.vertical(top: Radius.circular(6)) : null,
                border: i == todayIdx ? null : Border(left: BorderSide(color: d.days[i].day == 1 ? AA.gray300 : AA.gray200)),
              ),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (dayW >= 28 || i.isEven)
                  Text('${d.days[i].day}',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.1,
                        fontFeatures: AA.tnum,
                        fontWeight: i == todayIdx ? FontWeight.w600 : FontWeight.w400,
                        color: i != todayIdx && _weekend(d.days[i]) ? AA.orange : AA.black,
                      )),
                if (dayW >= 28)
                  Text(_wd[d.days[i].weekday],
                      style: TextStyle(
                        fontSize: 10,
                        height: 1.2,
                        color: i == todayIdx ? AA.black : _weekend(d.days[i]) ? AA.orange : AA.gray,
                      )),
              ]),
            ),
          ),
        for (var i = 0; i < n; i++)
          Positioned(
            left: _labelW + i * dayW,
            top: _monthH + _dayH,
            width: dayW,
            height: _freeH,
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: d.freeByDay[i] == 0 ? AA.avariya : d.freeByDay[i] <= 5 ? AA.yellowSoft : _freeFill,
                border: const Border(left: BorderSide(color: Colors.white), top: BorderSide(color: AA.gray200)),
              ),
              child: dayW >= 24 || d.freeByDay[i] == 0
                  ? Text('${d.freeByDay[i]}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        fontFeatures: AA.tnum,
                        color: d.freeByDay[i] == 0 ? Colors.white : d.freeByDay[i] <= 5 ? AA.orange : AA.norma,
                      ))
                  : null,
            ),
          ),
        _sticky(
          top: 0,
          height: _monthH + _dayH,
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
            alignment: Alignment.bottomLeft,
            decoration: const BoxDecoration(color: Colors.white, border: Border(right: BorderSide(color: AA.gray300))),
            child: Row(children: [
              const Expanded(child: Text('КРОВАТЬ', style: small)),
              Text('СВОБ. ДНЕЙ', style: small.copyWith(color: AA.lightGray)),
            ]),
          ),
        ),
        _sticky(
          top: _monthH + _dayH,
          height: _freeH,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.centerLeft,
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(right: BorderSide(color: AA.gray300), top: BorderSide(color: AA.gray200)),
            ),
            child: const Text('СВОБОДНО КРОВАТЕЙ', style: small),
          ),
        ),
      ]),
    );
  }

  Widget _shortageRow(_Data d, String kind, double dayW, double width) {
    return Container(
      width: width,
      height: _rowH,
      decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: AA.gray100))),
      child: Stack(children: [
        for (final x in d.shortages.where((x) => x.kind == kind))
          Positioned(
            left: _labelW + _diff(from, x.date) * dayW,
            top: 2,
            bottom: 2,
            width: dayW,
            child: Tooltip(
              message: '${dmy(x.date)} · ${x.file}: без кровати ${x.missing}',
              child: Container(
                color: AA.avariya,
                alignment: Alignment.center,
                child: dayW >= 28
                    ? Text('−${x.missing}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white))
                    : null,
              ),
            ),
          ),
        _sticky(
          top: 0,
          height: _rowH,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.centerLeft,
            decoration: const BoxDecoration(color: Colors.white, border: Border(right: BorderSide(color: AA.gray300))),
            child: FittedBox(fit: BoxFit.scaleDown, child: Tag(_kindTitle[kind]!, color: AA.avariya, filled: true)),
          ),
        ),
      ]),
    );
  }

  Widget _row(AdminStore s, _Data d, List<Bed> beds, int i, double dayW, double width, int todayIdx) {
    final bed = beds[i];
    final room = s.model.roomById[bed.roomId]!;
    final newRoom = i == 0 || beds[i - 1].roomId != bed.roomId;
    final free = d.freeDays[bed.id] ?? 0;
    final n = d.days.length;
    final to = _add(from, n);
    return MouseRegion(
      onEnter: (_) => _hover.value = i,
      onExit: (_) {
        if (_hover.value == i) _hover.value = null;
      },
      child: Stack(children: [
        Positioned.fill(
          child: ValueListenableBuilder<int?>(
            valueListenable: _hover,
            builder: (_, h, _) => CustomPaint(
              painter: _RowPainter(
                days: d.days,
                dayW: dayW,
                todayIdx: todayIdx,
                newRoom: newRoom,
                repair: room.repair,
                hover: h == i,
                occ: d.occ[bed.id],
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: MouseRegion(
            cursor: room.repair ? SystemMouseCursors.basic : SystemMouseCursors.click,
            child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => _openBed(bed)),
          ),
        ),
        for (final it in d.items[bed.id] ?? const <_Item>[]) ...[
          if (_barOf(it, to, dayW) case final g?) _bar(it, g, bed),
        ],
        _sticky(
          top: 0,
          height: _rowH,
          child: ValueListenableBuilder<int?>(
            valueListenable: _hover,
            builder: (_, h, _) => GestureDetector(
              onTap: () => _openBed(bed),
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: Tooltip(
                  message: 'Корпус ${room.corpus} · комната ${room.short} · ${room.floor} этаж'
                      '${room.female ? ' · женский этаж' : ''}${room.repair ? ' · на ремонте' : ''}',
                  waitDuration: const Duration(milliseconds: 500),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: h == i ? AA.yellowSoft : Colors.white,
                      border: Border(
                        right: const BorderSide(color: AA.gray300),
                        top: newRoom ? const BorderSide(color: AA.gray300) : BorderSide.none,
                      ),
                    ),
                    child: Row(children: [
                      Text('${room.corpus}-${room.short}',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: newRoom ? FontWeight.w600 : FontWeight.w400,
                            fontFeatures: AA.tnum,
                            color: room.repair ? AA.lightGray : newRoom ? AA.black : AA.gray,
                          )),
                      Text('  · кр. ${bed.number}',
                          style: TextStyle(fontSize: 12, color: room.repair ? AA.lightGray : AA.gray, fontFeatures: AA.tnum)),
                      if (room.female) ...[
                        const SizedBox(width: 6),
                        const Text('Ж', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AA.orange)),
                      ],
                      const Spacer(),
                      if (room.repair)
                        const Text('ремонт', style: TextStyle(fontSize: 12, color: AA.lightGray))
                      else
                        Text(free == 0 ? '—' : '$free',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              fontFeatures: AA.tnum,
                              color: free == 0 ? AA.lightGray : AA.norma,
                            )),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  ({double left, double width, bool clipStart, bool clipEnd})? _barOf(_Item it, DateTime to, double dayW) {
    final n = _diff(from, to);
    final a = math.max(0, _diff(from, it.stay.from));
    final e = math.min(n, _diff(from, it.stay.to));
    if (e <= a) return null;
    return (left: a * dayW, width: (e - a) * dayW, clipStart: _diff(from, it.stay.from) < 0, clipEnd: _diff(to, it.stay.to) > 0);
  }

  Widget _bar(_Item it, ({double left, double width, bool clipStart, bool clipEnd}) g, Bed bed) {
    final p = it.person;
    final guest = p?.isGuest ?? it.stay.source == StaySource.guest;
    final night = !guest && (p?.night ?? false);
    final name = p?.name ?? it.stay.personId;
    final w = g.width - 2;
    final parts = name.split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
    final shortName = parts.length > 1 ? '${parts[0]} ${parts[1][0]}.' : name;
    final label = w > 110 ? name : w > 40 ? shortName : '';

    final (Color fill, Color border, double bw, Color text) = guest
        ? (AA.yellowSoft, AA.orange, 1.5, AA.black)
        : it.planned
            ? (_plannedFill, AA.lightGray, 1.0, AA.darkGray)
            : (AA.inverted, AA.inverted, 1.0, Colors.white);
    final radius = BorderRadius.horizontal(
      left: Radius.circular(g.clipStart ? 0 : 4),
      right: Radius.circular(g.clipEnd ? 0 : 4),
    );
    final who = guest
        ? 'гость${p != null && p.dept.isNotEmpty ? ', ${p.dept}' : ''}'
        : 'таб. ${it.stay.personId}${p != null ? ', ${p.shift.toLowerCase()} смена' : ''}';

    return Positioned(
      left: _labelW + g.left + 1,
      top: 5,
      bottom: 5,
      width: w,
      child: Tooltip(
        message: '$name · $who\n${dmy(it.stay.from)} — ${dmy(it.stay.to)}${it.planned ? ' · плановый заезд по пересменке' : ''}',
        waitDuration: const Duration(milliseconds: 250),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: () => _openBed(bed),
            child: Opacity(
              opacity: 1,
              child: Container(
                decoration: BoxDecoration(color: fill, borderRadius: radius, border: Border.all(color: border, width: bw)),
                clipBehavior: Clip.antiAlias,
                child: Row(children: [
                  if (night && w > 24)
                    Padding(
                      padding: const EdgeInsets.only(left: 5),
                      child: Icon(Icons.nightlight_round, size: 12, color: it.planned ? AA.gray : AA.yellow),
                    ),
                  if (label.isNotEmpty)
                    Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: Text(label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          softWrap: false,
                          style: TextStyle(fontSize: 13, height: 1.1, color: text)),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Фон строки: выходные, сетка дней, граница комнаты, штриховка ремонта, линия «сегодня», подсветка при наведении.
class _RowPainter extends CustomPainter {
  _RowPainter({
    required this.days,
    required this.dayW,
    required this.todayIdx,
    required this.newRoom,
    required this.repair,
    required this.hover,
    this.occ,
  });

  final Uint8List? occ;
  final List<DateTime> days;
  final double dayW;
  final int todayIdx;
  final bool newRoom;
  final bool repair;
  final bool hover;

  @override
  void paint(Canvas canvas, Size size) {
    final x0 = _labelW;
    if (hover) canvas.drawRect(Offset.zero & size, Paint()..color = AA.yellow.withValues(alpha: 0.14));
    final weekend = Paint()..color = AA.gray100;
    final line = Paint()
      ..color = AA.gray200
      ..strokeWidth = 1;
    for (var i = 0; i < days.length; i++) {
      final x = x0 + i * dayW;
      if (!hover && _weekend(days[i])) canvas.drawRect(Rect.fromLTWH(x, 0, dayW, size.height), weekend);
      if (!repair && occ != null && i < occ!.length && occ![i] == 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x + 1, 5, dayW - 2, size.height - 10), const Radius.circular(3)),
          Paint()..color = _freeFill,
        );
      }
      canvas.drawLine(Offset(x + 0.5, 0), Offset(x + 0.5, size.height), line);
    }
    if (repair) {
      final hatch = Paint()
        ..color = AA.gray300
        ..strokeWidth = 1;
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(x0, 0, size.width - x0, size.height));
      for (var x = x0 - size.height; x < size.width; x += 10) {
        canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), hatch);
      }
      canvas.restore();
    }
    canvas.drawLine(Offset(0, size.height - 0.5), Offset(size.width, size.height - 0.5), Paint()..color = AA.gray100);
    if (newRoom) canvas.drawLine(const Offset(0, 0.5), Offset(size.width, 0.5), Paint()..color = AA.gray300);
    if (todayIdx >= 0 && todayIdx < days.length) {
      final x = x0 + todayIdx * dayW + dayW / 2;
      canvas.drawRect(Rect.fromLTWH(x - 1, 0, 2, size.height), Paint()..color = AA.orange);
    }
  }

  @override
  bool shouldRepaint(_RowPainter o) =>
      o.dayW != dayW ||
      o.days != days ||
      o.todayIdx != todayIdx ||
      o.newRoom != newRoom ||
      o.repair != repair ||
      o.hover != hover ||
      o.occ != occ;
}
