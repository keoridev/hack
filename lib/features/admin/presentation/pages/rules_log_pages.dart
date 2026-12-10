import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/admin/presentation/admin_ui.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:flutter/material.dart';

const _hard = [
  ('1', 'Живёт в лагере, где работает', 'Лагерь берём из списка ОК и справочника'),
  ('2', 'Дневная и ночная смена — в разных комнатах', 'Смену комнаты задаёт первый жилец, пустая комната подходит любой смене'),
  ('3', 'Сменщики делят одну кровать', 'Приехавший занимает кровать уехавшего сменщика'),
  ('4', 'Женщины — на женском этаже П3 (2 этаж)', 'Правило сильнее профиля: женщина-ИТР живёт в П3, а не в П1. Мужчин на этаж не селим'),
  ('5', 'Комнаты на ремонте не занимать', 'Жильцы закрытой комнаты уходят на переселение'),
  ('6', 'Нет мест — наугад не селим', 'Человек попадает в «Без места» с причиной и вариантами'),
  ('7', 'Гости и вахтовики — в разных комнатах', 'Свободная кровать в комнате другой категории недоступна. После выезда последнего жильца комната снова доступна по остальным правилам.'),
];

const _soft = [
  'Вернувшийся — на свою закреплённую кровать',
  'Уплотнение: сначала комнаты, где уже живёт та же смена; пустые комнаты бережём',
  'Коллеги одного подразделения — в одной комнате',
  'Минимум переселений',
];

class RulesPage extends StatelessWidget {
  const RulesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.admin;
    final rules = s.model.rules.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    return AdminPage(
      title: 'Правила расселения',
      subtitle: 'Жёсткие правила обязательны. Исключения допускаются только для мягкого профиля корпуса, с причиной в журнале.',
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            flex: 3,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Rule('Жёсткие правила'),
              for (final r in _hard)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(color: AA.gray100, borderRadius: BorderRadius.circular(20)),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(width: 48, child: Text(r.$1, style: AA.number(32, color: AA.orange))),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(r.$2, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
                        const SizedBox(height: 4),
                        Text(r.$3, style: const TextStyle(fontSize: 15, height: 1.4, color: AA.gray)),
                      ]),
                    ),
                  ]),
                ),
            ]),
          ),
          const SizedBox(width: 24),
          Expanded(
            flex: 2,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Rule('Мягкие цели'),
              Panel(
                color: AA.black,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final (i, t) in _soft.indexed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        SizedBox(width: 32, child: Text('${i + 1}', style: AA.number(20, color: AA.yellow))),
                        Expanded(child: Text(t, style: const TextStyle(fontSize: 16, height: 1.4, color: Colors.white))),
                      ]),
                    ),
                  const SizedBox(height: 8),
                  const Text('На данных кейса уплотнение селит на одного человека больше, чем «первая свободная кровать».',
                      style: TextStyle(fontSize: 14, height: 1.4, color: AA.lightGray)),
                ]),
              ),
            ]),
          ),
        ]),
        const SizedBox(height: 40),
        const Rule('Корпус по профилю'),
        const Text('Справочник выведен из того, кто где живёт сейчас: для каждой группы взят корпус большинства. Новые сотрудники селятся по нему.',
            style: TextStyle(fontSize: 15, height: 1.45, color: AA.gray)),
        const SizedBox(height: 16),
        SimpleTable(
          columns: const ['Лагерь', 'Подразделение', 'Категория', 'Пол', 'Смена', 'Корпус', 'Основание'],
          flex: const [2, 3, 2, 1, 2, 1, 2],
          rows: [
            for (final e in rules)
              () {
                final k = e.key.split('|');
                return [
                  Cell(campShort(k[0])),
                  Cell(k[1], strong: true),
                  Cell(k[2]),
                  Cell(k[3], color: k[3] == 'Ж' ? AA.orange : AA.black),
                  Cell(k[4]),
                  Cell(e.value.corpus, strong: true),
                  Cell('${e.value.count} чел.', color: AA.gray, number: true),
                ];
              }(),
          ],
        ),
      ],
    );
  }
}

class LogPage extends StatelessWidget {
  const LogPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.admin;
    final items = s.log.reversed.toList();
    return AdminPage(
      title: 'Журнал',
      subtitle: 'Кто, что и когда изменил. Исключения из правил — с причиной.',
      children: [
        SimpleTable(
          columns: const ['Время', 'Кто', 'Что сделано', 'Причина'],
          flex: const [2, 2, 6, 3],
          rows: [
            for (final e in items)
              [
                Cell(hm(e.time), sub: dmy(e.time), number: true),
                Cell(e.who, strong: true),
                Cell(e.text),
                Cell(e.reason ?? '—', color: e.reason == null ? AA.lightGray : AA.darkGray),
              ],
          ],
        ),
      ],
    );
  }
}
