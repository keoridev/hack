import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/features/admin/presentation/admin_ui.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:app_base/features/worker/domain/models.dart';
import 'package:flutter/material.dart';

enum _View { today, schedule }

class SportAdminPage extends StatefulWidget {
  const SportAdminPage({super.key});

  @override
  State<SportAdminPage> createState() => _SportAdminPageState();
}

class _SportAdminPageState extends State<SportAdminPage> {
  _View view = _View.today;
  Camp camp = Camp.pioneer;
  SportSlotTemplate? open;

  @override
  Widget build(BuildContext context) {
    final s = context.admin;
    return AdminPage(
      title: 'Спортзал и секции',
      subtitle: 'Отметка посещений инструктором и вместимость занятий',
      children: [
        Row(children: [
          Segments<_View>(
            values: _View.values,
            value: view,
            label: (v) => v == _View.today ? 'Сегодня · отметка' : 'Расписание недели',
            onChanged: (v) => setState(() => view = v),
          ),
          const SizedBox(width: 16),
          Segments<Camp>(
            values: Camp.values,
            value: camp,
            label: (v) => v == Camp.pioneer ? 'Пионерский' : 'Лагерь 2700',
            onChanged: (v) => setState(() {
              camp = v;
              open = null;
            }),
          ),
        ]),
        const SizedBox(height: 28),
        if (view == _View.today) _today(s) else _schedule(s),
      ],
    );
  }

  Widget _today(AdminStore s) {
    final slots = s.todaySlots().where((t) => t.camp == camp).toList();
    final cur = open != null && slots.contains(open) ? open! : slots.firstOrNull;
    if (cur == null) return const Text('Сегодня занятий нет');
    final a = s.attendanceOf(cur);
    final came = a.marks.values.where((v) => v == true).length;
    final absent = a.marks.values.where((v) => v == false).length;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        width: 360,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Rule('${kWeekday[kAdminNow.weekday]}, ${dayMonth(kAdminNow)}'),
          for (final t in slots)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: t == cur ? AA.black : AA.gray100,
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => setState(() => open = t),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Row(children: [
                      Text('${hmMin(t.startMin)}–${hmMin(t.endMin)}', style: AA.number(20, color: t == cur ? Colors.white : AA.black)),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(kindTitle(t.kind),
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: t == cur ? Colors.white : AA.black)),
                          Text('${s.attendanceOf(t).names.length} из ${s.capacityOf(t)} записаны',
                              style: TextStyle(fontSize: 13, color: t == cur ? AA.lightGray : AA.gray)),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
        ]),
      ),
      const SizedBox(width: 28),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Rule('${kindTitle(cur.kind)} · ${hmMin(cur.startMin)} · ${cur.instructor}',
              trailing: Btn('Закрыть занятие', small: true, kind: BtnKind.dark, onPressed: () {
                s.closeSession(cur);
                ScaffoldMessenger.of(context)
                    .showSnackBar(const SnackBar(content: Text('Неотмеченные записаны как «не пришёл»')));
              })),
          Row(children: [
            Expanded(child: Kpi(label: 'Записаны', value: '${a.names.length}', note: 'мест ${s.capacityOf(cur)}')),
            const SizedBox(width: 16),
            Expanded(child: Kpi(label: 'Пришли', value: '$came', color: AA.norma)),
            const SizedBox(width: 16),
            Expanded(child: Kpi(label: 'Не пришли', value: '$absent', color: absent > 0 ? AA.avariya : null, note: '3 неявки — запись только за сутки')),
          ]),
          const SizedBox(height: 20),
          SimpleTable(
            columns: const ['Таб. №', 'ФИО', 'Отметка'],
            flex: const [1, 3, 3],
            rows: [
              for (final n in a.names)
                [
                  Cell(n.$1, number: true),
                  Cell(n.$2, strong: true),
                  Row(children: [
                    _mark('Пришёл', a.marks[n.$1] == true, AA.norma, () => s.mark(cur, n.$1, a.marks[n.$1] == true ? null : true)),
                    const SizedBox(width: 8),
                    _mark('Не пришёл', a.marks[n.$1] == false, AA.avariya, () => s.mark(cur, n.$1, a.marks[n.$1] == false ? null : false)),
                  ]),
                ],
            ],
          ),
        ]),
      ),
    ]);
  }

  Widget _mark(String t, bool on, Color c, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: on ? c : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: on ? c : AA.gray300),
          ),
          child: Text(t, style: TextStyle(fontSize: 14, color: on ? Colors.white : AA.darkGray)),
        ),
      );

  Widget _schedule(AdminStore s) {
    final slots = s.schedule.where((t) => t.camp == camp).toList()
      ..sort((a, b) => a.weekday != b.weekday ? a.weekday.compareTo(b.weekday) : a.startMin.compareTo(b.startMin));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (camp == Camp.camp2700) ...[
        const Callout(
          title: 'Слот 17:00 — единственный для ночной смены',
          text: 'В лагере 2700 ночники работают 20:00–08:00, им подходит только занятие 17:00. Оно заполняется первым: стоит поднять вместимость или добавить второй слот.',
        ),
        const SizedBox(height: 20),
      ],
      SimpleTable(
        columns: const ['День', 'Время', 'Занятие', 'Инструктор', 'Для смены', 'Мест'],
        flex: const [1, 2, 2, 3, 2, 3],
        rows: [
          for (final t in slots)
            [
              Cell(kWeekday[t.weekday], strong: true),
              Cell('${hmMin(t.startMin)}–${hmMin(t.endMin)}', number: true),
              Cell(kindTitle(t.kind)),
              Cell(t.instructor),
              Cell(t.startMin == 17 * 60 ? 'ночная' : 'дневная', color: AA.darkGray),
              Row(children: [
                IconButton(
                  onPressed: () => s.setCapacity(t, s.capacityOf(t) - 1),
                  icon: const Icon(Icons.remove, size: 18),
                  style: IconButton.styleFrom(side: const BorderSide(color: AA.gray300)),
                ),
                SizedBox(width: 44, child: Text('${s.capacityOf(t)}', textAlign: TextAlign.center, style: AA.number(18))),
                IconButton(
                  onPressed: () => s.setCapacity(t, s.capacityOf(t) + 1),
                  icon: const Icon(Icons.add, size: 18),
                  style: IconButton.styleFrom(side: const BorderSide(color: AA.gray300)),
                ),
              ]),
            ],
        ],
      ),
    ]);
  }
}
