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

  @override
  Widget build(BuildContext context) {
    final s = context.admin;
    final byPerson = {for (final st in s.stays.values) st.personId: st};
    final all = s.people.values.where((p) => !p.isGuest).toList()..sort((a, b) => a.id.compareTo(b.id));
    final ql = q.toLowerCase();
    final list = all.where((p) {
      if (camp != null && p.camp != camp) return false;
      final st = byPerson[p.id];
      switch (where) {
        case _Where.onSite when st == null:
        case _Where.away when st != null:
        case _Where.newcomers when !p.isNew:
          return false;
        default:
      }
      if (ql.isEmpty) return true;
      return p.id.contains(ql) || p.name.toLowerCase().contains(ql) || p.dept.toLowerCase().contains(ql) ||
          (st?.bedId.toLowerCase().contains(ql) ?? false);
    }).toList();
    final shown = list.take(200).toList();

    return AdminPage(
      title: 'Сотрудники',
      subtitle: '${all.length} человек в справочнике · на объекте ${byPerson.keys.where((k) => !(s.people[k]?.isGuest ?? true)).length}',
      children: [
        Row(children: [
          SizedBox(
            width: 380,
            child: TextField(
              onChanged: (v) => setState(() => q = v.trim()),
              decoration: const InputDecoration(
                hintText: 'Таб. №, ФИО, подразделение или кровать',
                prefixIcon: Icon(Icons.search, color: AA.gray),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Segments<String?>(
            values: const [null, kPioneer, kCamp2700],
            value: camp,
            label: (v) => v == null ? 'Все лагеря' : campShort(v),
            onChanged: (v) => setState(() => camp = v),
          ),
          const SizedBox(width: 16),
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
        ]),
        const SizedBox(height: 24),
        SimpleTable(
          columns: const ['Таб. №', 'ФИО', 'Подразделение', 'Смена', 'Лагерь', 'Кровать', 'Сменщик'],
          flex: const [1, 3, 3, 2, 2, 2, 3],
          rows: [
            for (final p in shown)
              [
                Cell(p.id, number: true),
                Cell(p.name, sub: p.isNew ? 'новый сотрудник' : (p.female ? 'Ж' : null), strong: true),
                Cell(p.dept, sub: '${p.position} · ${p.category}'),
                Row(children: [
                  Icon(p.night ? Icons.nightlight_outlined : Icons.wb_sunny_outlined, size: 18, color: AA.darkGray),
                  const SizedBox(width: 6),
                  Flexible(child: Cell(p.shift)),
                ]),
                Cell(campShort(p.camp)),
                byPerson[p.id] == null
                    ? const Align(alignment: Alignment.centerLeft, child: Tag('дома'))
                    : Cell(byPerson[p.id]!.bedId, number: true, strong: true, sub: 'до ${dm(byPerson[p.id]!.to)}'),
                Cell(p.partner == null ? '—' : '${s.people[p.partner]?.name ?? ''} · ${p.partner}',
                    color: p.partner == null ? AA.lightGray : AA.darkGray),
              ],
          ],
        ),
        if (list.length > shown.length)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text('Показаны первые ${shown.length} из ${list.length}. Уточните поиск.',
                style: const TextStyle(fontSize: 14, color: AA.gray)),
          ),
      ],
    );
  }
}
