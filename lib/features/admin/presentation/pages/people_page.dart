import 'dart:async';

import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/admin/presentation/admin_ui.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:flutter/material.dart';

enum _Where { all, onSite, away, newcomers }

class PeoplePage extends StatefulWidget {
  const PeoplePage({super.key});

  @override
  State<PeoplePage> createState() => _PeoplePageState();
}

class _PeoplePageState extends State<PeoplePage> {
  String q = '';
  String? camp;
  _Where where = _Where.all;
  Timer? _debounce;
  final _ctrl = TextEditingController();

  Object? _key;
  List<Person> _rows = const [];
  Map<String, Stay> _byPerson = const {};

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _filter(AdminStore s) {
    final key = (q, camp, where, s.version);
    if (key == _key) return;
    _key = key;
    final people = s.people;
    _byPerson = {for (final st in s.stays.values) st.personId: st};
    final ql = q.toLowerCase();
    _rows = [
      for (final p in people.values)
        if (!p.isGuest &&
            (camp == null || p.camp == camp) &&
            switch (where) {
              _Where.all => true,
              _Where.onSite => _byPerson.containsKey(p.id),
              _Where.away => !_byPerson.containsKey(p.id),
              _Where.newcomers => p.isNew,
            } &&
            (ql.isEmpty ||
                p.id.toLowerCase().contains(ql) ||
                p.name.toLowerCase().contains(ql) ||
                p.dept.toLowerCase().contains(ql) ||
                p.position.toLowerCase().contains(ql) ||
                p.category.toLowerCase().contains(ql) ||
                p.shift.toLowerCase().contains(ql) ||
                (_byPerson[p.id]?.bedId.toLowerCase().contains(ql) ?? false) ||
                (p.partner?.toLowerCase().contains(ql) ?? false) ||
                (people[p.partner]?.name.toLowerCase().contains(ql) ?? false)))
          p,
    ]..sort((a, b) => a.id.compareTo(b.id));
  }

  void _clearSearch() {
    _debounce?.cancel();
    _ctrl.clear();
    setState(() => q = '');
  }

  @override
  Widget build(BuildContext context) {
    final s = context.admin;
    _filter(s);
    final onSite =
        _byPerson.keys.where((k) => !(s.people[k]?.isGuest ?? true)).length;
    return AdminListPage(
      title: 'Сотрудники',
      subtitle:
          '${s.people.values.where((p) => !p.isGuest).length} человек в справочнике · на объекте $onSite · найдено ${_rows.length}',
      header: [
        Wrap(
          spacing: 16,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 380,
              child: TextField(
                controller: _ctrl,
                onChanged: (v) {
                  _debounce?.cancel();
                  _debounce = Timer(
                    const Duration(milliseconds: 140),
                    () => setState(() => q = v.trim()),
                  );
                },
                decoration: InputDecoration(
                  hintText: 'Таб. №, ФИО, отдел, должность или кровать',
                  prefixIcon: const Icon(Icons.search, color: AA.gray),
                  suffixIcon: q.isEmpty
                      ? null
                      : IconButton(
                          onPressed: _clearSearch,
                          icon: const Icon(Icons.close, size: 18, color: AA.gray),
                        ),
                ),
              ),
            ),
            Segments<String?>(
              values: const [null, kPioneer, kCamp2700],
              value: camp,
              label: (v) => v == null ? 'Все лагеря' : campShort(v),
              onChanged: (v) => setState(() => camp = v),
            ),
            Segments<_Where>(
              values: _Where.values,
              value: where,
              label: (v) => switch (v) {
                _Where.all => 'Все',
                _Where.onSite => 'На объекте',
                _Where.away => 'Дома',
                _Where.newcomers => 'Новые',
              },
              onChanged: (v) => setState(() => where = v),
            ),
          ],
        ),
        const SizedBox(height: 20),
      ],
      table: VirtualTable(
        columns: const [
          'Таб. №',
          'ФИО',
          'Подразделение',
          'Смена',
          'Лагерь',
          'Кровать',
          'Сменщик',
        ],
        flex: const [2, 6, 6, 3, 3, 4, 5],
        count: _rows.length,
        rowHeight: 72,
        row: (i) {
          final p = _rows[i];
          final st = _byPerson[p.id];
          return [
            Cell(p.id, number: true),
            Cell(
              p.name,
              sub: p.isNew ? 'новый сотрудник' : (p.female ? 'Ж' : null),
              strong: true,
            ),
            Cell(p.dept, sub: '${p.position} · ${p.category}'),
            Row(
              children: [
                Icon(
                  p.night ? Icons.nightlight_outlined : Icons.wb_sunny_outlined,
                  size: 18,
                  color: AA.darkGray,
                ),
                const SizedBox(width: 6),
                Flexible(child: Cell(p.shift)),
              ],
            ),
            Cell(campShort(p.camp)),
            st == null
                ? const Align(
                    alignment: Alignment.centerLeft,
                    child: Tag('дома'),
                  )
                : Cell(
                    st.bedId,
                    number: true,
                    strong: true,
                    sub: 'до ${dm(st.to)}',
                  ),
            Cell(
              p.partner == null
                  ? '—'
                  : '${s.people[p.partner]?.name ?? ''} · ${p.partner}',
              color: p.partner == null ? AA.lightGray : AA.darkGray,
            ),
          ];
        },
      ),
    );
  }
}
