import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/admin/presentation/admin_ui.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

const kCorpusWho = {
  'П1': 'ИТР Пионерского · только дневная смена',
  'П2': 'Рабочие ЗИФ, энергетики, ремонта',
  'П3': 'Транспорт, хозслужба, СБ, медслужба',
  'П3·Ж': 'Все женщины лагеря (правило 4)',
  'П4': 'Гости и подрядчики',
  'Л1': 'Рудник · дневная смена',
  'Л2': 'Рудник · ночная смена',
};

class CorpusLine {
  CorpusLine(this.camp, this.corpus, this.female, this.floors);

  final String camp;
  final String corpus;
  final bool? female;
  final Set<int> floors;
  int total = 0, busy = 0, repair = 0;

  int get free => total - busy - repair;
  String get title => female == true
      ? '$corpus · ${floors.join(', ')} этаж · женский'
      : female == false
          ? '$corpus · ${floors.join(', ')} этаж'
          : corpus;
  String get who => kCorpusWho[female == true ? '$corpus·Ж' : corpus] ?? '';
}

List<CorpusLine> corpusLines(AdminStore s) {
  final m = s.model;
  final hasFemale = {for (final r in m.rooms) if (r.female) r.corpus};
  final lines = <String, CorpusLine>{};
  for (final b in m.beds) {
    final r = m.roomById[b.roomId]!;
    final f = hasFemale.contains(r.corpus) ? r.female : null;
    final k = '${r.camp}|${r.corpus}|$f';
    final l = lines.putIfAbsent(k, () => CorpusLine(r.camp, r.corpus, f, {}));
    l.floors.add(r.floor);
    l.total++;
    if (s.stays.containsKey(b.id)) {
      l.busy++;
    } else if (r.repair) {
      l.repair++;
    }
  }
  final out = lines.values.toList()
    ..sort((a, b) {
      final c = a.camp.compareTo(b.camp) * -1;
      if (c != 0) return c;
      final d = a.corpus.compareTo(b.corpus);
      return d != 0 ? d : (a.female == true ? 1 : 0).compareTo(b.female == true ? 1 : 0);
    });
  return out;
}

class OverviewPage extends StatelessWidget {
  const OverviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.admin;
    final all = s.count();
    final shortage = [for (final f in s.forecast) ...f.result.noPlace.map((n) => (f.result.date, n))];
    final next = s.forecast.firstOrNull?.result;

    return AdminPage(
      title: 'Обзор лагерей',
      subtitle: 'Состояние на ${dayMonth(kAdminNow)} ${kAdminNow.year}, ${hm(kAdminNow)} · Пионерский лагерь и лагерь 2700',
      actions: [
        Btn('Загрузить список Excel',
            icon: Icons.upload_file_outlined, kind: BtnKind.primary, onPressed: () => context.go('/admin/import')),
      ],
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Kpi(label: 'Кроватей', value: '${all.total}', note: '${s.model.rooms.length} комнат в 2 лагерях')),
          const SizedBox(width: 16),
          Expanded(child: Kpi(label: 'Занято', value: '${all.busy}', note: 'из них гостей: ${s.guestsToday}')),
          const SizedBox(width: 16),
          Expanded(child: Kpi(label: 'Свободно', value: '${all.free}', color: AA.norma, note: 'можно заселять сегодня')),
          const SizedBox(width: 16),
          Expanded(child: Kpi(label: 'На ремонте', value: '${all.repair}', note: 'кроватей в закрытых комнатах')),
          const SizedBox(width: 16),
          Expanded(
            child: Kpi(
              dark: true,
              label: 'Без места в прогнозе',
              value: '${shortage.length}',
              color: shortage.isEmpty ? Colors.white : AA.yellow,
              note: shortage.isEmpty
                  ? 'на все загруженные пересменки'
                  : 'первый раз ${dmy(shortage.first.$1)}',
            ),
          ),
        ]),
        const SizedBox(height: 16),
        Builder(builder: (_) {
          final v = s.violations;
          final ok = v.isEmpty;
          return Row(children: [
            Icon(ok ? Icons.verified_outlined : Icons.error_outline, size: 20, color: ok ? AA.norma : AA.avariya),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                ok
                    ? 'Проверка правил 1–6: проверено ${s.stays.length} занятых кроватей, нарушений 0'
                    : 'Проверка правил: нарушений ${v.length}. ${v.first.text}',
                style: TextStyle(fontSize: 15, color: ok ? AA.darkGray : AA.avariya),
              ),
            ),
          ]);
        }),
        const SizedBox(height: 24),
        if (shortage.isNotEmpty) ...[
          Callout(
            color: AA.avariya,
            icon: Icons.warning_amber_outlined,
            title: 'Нехватка мест ${dmy(shortage.first.$1)}',
            text: '${shortage.first.$2.person.name} (${shortage.first.$2.person.id}), ${shortage.first.$2.person.dept}: '
                '${shortage.first.$2.reason}. '
                'Узнали за ${shortage.first.$1.difference(kAdminNow).inDays} дней: есть время решить.',
            action: Btn('Разобрать', kind: BtnKind.dark, onPressed: () {
              s.importDemo('Вахта_${_ymd(shortage.first.$1)}.xlsx');
              s.runAllocation();
              context.go('/admin/import');
            }),
          ),
          const SizedBox(height: 32),
        ],
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 3, child: _Occupancy(lines: corpusLines(s))),
          const SizedBox(width: 24),
          Expanded(
            flex: 2,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Rule('Ближайшая пересменка'),
              if (next != null)
                Panel(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(dayMonth(next.date), style: AA.number(40)),
                    const SizedBox(height: 6),
                    Text('${kWeekday[next.date.weekday]} · через ${next.date.difference(kAdminNow).inDays + 1} дн.',
                        style: const TextStyle(fontSize: 15, color: AA.gray)),
                    const SizedBox(height: 20),
                    _kv('Заезжают', '${next.returned.length + next.placed.length + next.noPlace.length}'),
                    _kv('Уезжают', '${next.departed.length}'),
                    _kv('Вернутся на свою кровать', '${next.returned.length}'),
                    _kv('Новых, место подберёт алгоритм', '${next.placed.length + next.noPlace.length}'),
                    const SizedBox(height: 20),
                    Btn('Открыть список', kind: BtnKind.dark, onPressed: () {
                      s.importDemo(next.fileName);
                      context.go('/admin/import');
                    }),
                  ]),
                ),
              const SizedBox(height: 24),
              const Rule('Гости'),
              Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _kv('Живут сейчас', '${s.guestsToday}'),
                  _kv('Броней всего', '${s.guests.length}'),
                  const SizedBox(height: 8),
                  const Text('Мужчины — корпус П4, женщины — женский этаж П3.',
                      style: TextStyle(fontSize: 14, height: 1.4, color: AA.gray)),
                ]),
              ),
            ]),
          ),
        ]),
        const SizedBox(height: 40),
        Rule('Прогноз по спискам отдела кадров',
            trailing: Text('${s.forecast.length} пересменок', style: const TextStyle(fontSize: 14, color: AA.gray))),
        const Text(
          'Система заранее прогоняет все загруженные списки на текущем расселении. Красная строка — день, когда кому-то не хватит места.',
          style: TextStyle(fontSize: 15, height: 1.45, color: AA.gray),
        ),
        const SizedBox(height: 16),
        SimpleTable(
          columns: const ['Дата', 'Заезд', 'Выезд', 'На свою кровать', 'Алгоритмом', 'Без места', ''],
          flex: const [2, 1, 1, 2, 2, 3, 2],
          rows: [
            for (final f in s.forecast)
              [
                Cell(dmy(f.result.date), sub: kWeekday[f.result.date.weekday], number: true, strong: true),
                Cell('${f.result.returned.length + f.result.placed.length + f.result.noPlace.length}', number: true),
                Cell('${f.result.departed.length}', number: true),
                Cell('${f.result.returned.length}', number: true),
                Cell('${f.result.placed.length}', number: true),
                f.result.noPlace.isEmpty
                    ? const Align(alignment: Alignment.centerLeft, child: Tag('Всем хватает', color: AA.norma))
                    : Align(
                        alignment: Alignment.centerLeft,
                        child: Tag('${f.result.noPlace.length}: ${f.result.noPlace.map((n) => n.person.name).join(', ')}',
                            color: AA.avariya, filled: true),
                      ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Btn('Открыть', small: true, kind: BtnKind.ghost, icon: Icons.arrow_forward, onPressed: () {
                    s.importDemo(f.result.fileName);
                    s.runAllocation();
                    context.go('/admin/import');
                  }),
                ),
              ],
          ],
        ),
      ],
    );
  }

  static String _ymd(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

Widget _kv(String k, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Expanded(child: Text(k, style: const TextStyle(fontSize: 15, color: AA.darkGray))),
        Text(v, style: AA.number(18)),
      ]),
    );

class _Occupancy extends StatelessWidget {
  const _Occupancy({required this.lines});

  final List<CorpusLine> lines;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Rule('Загрузка по корпусам и этажам'),
      SimpleTable(
        columns: const ['Корпус', 'Кто живёт', 'Мест', 'Занято', 'Своб.', 'Рем.'],
        flex: const [4, 5, 2, 2, 2, 2],
        onTap: (i) => context.go('/admin/rooms?corpus=${lines[i].corpus}&camp=${Uri.encodeComponent(lines[i].camp)}'),
        rows: [
          for (final l in lines)
            [
              Row(children: [
                if (l.female == true) ...[
                  const Icon(Icons.woman_outlined, size: 18, color: AA.orange),
                  const SizedBox(width: 6),
                ],
                Flexible(child: Cell(l.title, sub: campShort(l.camp), strong: true)),
              ]),
              Cell(l.who, color: AA.darkGray),
              Cell('${l.total}', number: true),
              Cell('${l.busy}', number: true),
              Cell('${l.free}', number: true, strong: true, color: l.free == 0 ? AA.avariya : AA.norma),
              Cell(l.repair == 0 ? '—' : '${l.repair}', number: true, color: l.repair == 0 ? AA.lightGray : AA.black),
            ],
        ],
      ),
    ]);
  }
}
