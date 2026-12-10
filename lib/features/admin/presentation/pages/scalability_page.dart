import 'package:app_base/core/payroll/payroll.dart';
import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/admin/presentation/admin_ui.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:flutter/material.dart';

enum _ScaleSection { operations, optimizer, integrations, roadmap }

enum _DemoScenario { baseline, surge, incident }

class ScalabilityPage extends StatefulWidget {
  const ScalabilityPage({super.key});

  @override
  State<ScalabilityPage> createState() => _ScalabilityPageState();
}

class _ScalabilityPageState extends State<ScalabilityPage> {
  _ScaleSection section = _ScaleSection.operations;
  _DemoScenario scenario = _DemoScenario.incident;

  // Interactive reserve simulator sliders.
  int extraArrivals = 0;
  int extraRepairBeds = 0;

  // Interactive demo task completion toggles.
  final Set<String> _resolvedTaskIds = {};

  void _resetDemo() {
    setState(() {
      scenario = _DemoScenario.incident;
      extraArrivals = 0;
      extraRepairBeds = 0;
      _resolvedTaskIds.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.admin;

    return AdminPage(
      title: 'Масштабируемость',
      subtitle: 'Демо целевой платформы «Жайлоо» · координация жизненного цикла вахтового объекта',
      actions: [
        const Tag('ДЕМО-СЦЕНАРИЙ', color: AA.orange),
        Btn(
          'Сбросить',
          kind: BtnKind.ghost,
          icon: Icons.refresh,
          onPressed: _resetDemo,
        ),
      ],
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Segments<_ScaleSection>(
              values: _ScaleSection.values,
              value: section,
              label: (v) => switch (v) {
                _ScaleSection.operations => 'Готовность и резерв',
                _ScaleSection.optimizer => 'Оптимизатор и среда',
                _ScaleSection.integrations => 'Интеграции · 1С и зарплата',
                _ScaleSection.roadmap => 'Архитектура и Roadmap',
              },
              onChanged: (v) => setState(() => section = v),
            ),
          ],
        ),
        const SizedBox(height: 28),
        switch (section) {
          _ScaleSection.operations => _OperationsView(
              store: s,
              scenario: scenario,
              extraArrivals: extraArrivals,
              extraRepairBeds: extraRepairBeds,
              resolvedTaskIds: _resolvedTaskIds,
              onScenarioChanged: (v) => setState(() {
                scenario = v;
                _resolvedTaskIds.clear();
                if (v == _DemoScenario.baseline) {
                  extraArrivals = 0;
                  extraRepairBeds = 0;
                } else if (v == _DemoScenario.surge) {
                  extraArrivals = 45;
                  extraRepairBeds = 8;
                } else {
                  extraArrivals = 18;
                  extraRepairBeds = 12;
                }
              }),
              onExtraArrivalsChanged: (v) => setState(() => extraArrivals = v),
              onExtraRepairChanged: (v) => setState(() => extraRepairBeds = v),
              onToggleTask: (id) => setState(() {
                if (!_resolvedTaskIds.remove(id)) {
                  _resolvedTaskIds.add(id);
                }
              }),
            ),
          _ScaleSection.optimizer => _OptimizerAndWellbeingView(store: s),
          _ScaleSection.integrations => _IntegrationsView(store: s),
          _ScaleSection.roadmap => const _ArchitectureRoadmapView(),
        },
      ],
    );
  }
}

class _ServiceTask {
  const _ServiceTask({
    required this.id,
    required this.service,
    required this.title,
    required this.detail,
    required this.severity,
  });

  final String id;
  final String service;
  final String title;
  final String detail;
  final Color severity;
}

class _OperationsView extends StatelessWidget {
  const _OperationsView({
    required this.store,
    required this.scenario,
    required this.extraArrivals,
    required this.extraRepairBeds,
    required this.resolvedTaskIds,
    required this.onScenarioChanged,
    required this.onExtraArrivalsChanged,
    required this.onExtraRepairChanged,
    required this.onToggleTask,
  });

  final AdminStore store;
  final _DemoScenario scenario;
  final int extraArrivals;
  final int extraRepairBeds;
  final Set<String> resolvedTaskIds;
  final ValueChanged<_DemoScenario> onScenarioChanged;
  final ValueChanged<int> onExtraArrivalsChanged;
  final ValueChanged<int> onExtraRepairChanged;
  final ValueChanged<String> onToggleTask;

  List<_ServiceTask> get _tasks => switch (scenario) {
        _DemoScenario.baseline => const [
            _ServiceTask(
              id: 'base-food',
              service: 'Столовая',
              title: 'Подтвердить рационы на пересменку',
              detail: '180 заезжающих · 112 дневная, 68 ночная смена',
              severity: AA.norma,
            ),
          ],
        _DemoScenario.surge => const [
            _ServiceTask(
              id: 'surge-bus',
              service: 'Транспорт',
              title: 'Добавить резервный автобус (не хватает 18 мест)',
              detail: 'Рейс Талас → Джеруй, 19.01 в 06:00',
              severity: AA.avariya,
            ),
            _ServiceTask(
              id: 'surge-clean',
              service: 'Хозслужба',
              title: 'Подготовить 6 резервных комнат в корпусе П3',
              detail: 'Уборка и смена белья до 14:00',
              severity: AA.orange,
            ),
            _ServiceTask(
              id: 'surge-food',
              service: 'Столовая',
              title: 'Увеличить закладку на +45 порций',
              detail: 'Авторасчёт по обновлённому списку HR',
              severity: AA.orange,
            ),
          ],
        _DemoScenario.incident => const [
            _ServiceTask(
              id: 'inc-bus',
              service: 'Транспорт',
              title: 'Не хватает 12 мест в вахтовом автобусе',
              detail: 'После правки HR добавилось 18 подрядчиков',
              severity: AA.avariya,
            ),
            _ServiceTask(
              id: 'inc-clean',
              service: 'Хозслужба',
              title: '3 комнаты не убраны после выезда',
              detail: 'П2-204, П2-209, П3-112 · дедлайн за 4 часа до заезда',
              severity: AA.orange,
            ),
            _ServiceTask(
              id: 'inc-repair',
              service: 'Мастер ремонта',
              title: '1 критичная заявка в корпусе П2',
              detail: 'П2-308: завершить ремонт сантехники для снятия дефицита',
              severity: AA.avariya,
            ),
          ],
      };

  @override
  Widget build(BuildContext context) {
    final base = store.count();
    final available = (base.total - base.repair - extraRepairBeds).clamp(0, base.total);
    final demand = base.busy + extraArrivals;
    final reserve = available - demand;
    final loadPct = available == 0 ? 100.0 : (demand / available * 100).clamp(0.0, 150.0);

    final tasks = _tasks;
    final openTasks = tasks.where((t) => !resolvedTaskIds.contains(t.id)).toList();
    final readinessPct = tasks.isEmpty
        ? 100
        : (100 - (openTasks.length * (scenario == _DemoScenario.baseline ? 4 : 12))).clamp(52, 100);

    final reserveColor = reserve < 0
        ? AA.avariya
        : loadPct > 92
            ? AA.orange
            : AA.norma;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Rule('Операционный центр · движок готовности к пересменке'),
        Wrap(
          spacing: 12,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('Сценарий:', style: TextStyle(fontSize: 14, color: AA.gray)),
            Segments<_DemoScenario>(
              values: _DemoScenario.values,
              value: scenario,
              label: (s) => switch (s) {
                _DemoScenario.baseline => 'Штатная',
                _DemoScenario.incident => 'Правка HR + риски',
                _DemoScenario.surge => 'Пиковый заезд +45',
              },
              onChanged: onScenarioChanged,
            ),
          ],
        ),
        const SizedBox(height: 18),
        KpiRow(children: [
          Kpi(
            dark: true,
            label: 'Готовность объекта',
            value: '$readinessPct%',
            color: readinessPct >= 95 ? Colors.white : AA.yellow,
            note: openTasks.isEmpty ? 'все службы готовы к заезду' : 'открыто задач: ${openTasks.length}',
          ),
          Kpi(
            label: 'Жилой фонд',
            value: reserve >= 0 ? '180/180' : 'Дефицит',
            color: reserve >= 0 ? AA.norma : AA.avariya,
            note: reserve >= 0 ? 'места подтверждены' : 'не хватает ${reserve.abs()} мест',
          ),
          Kpi(
            label: 'Транспорт',
            value: openTasks.any((t) => t.service == 'Транспорт') ? 'Риск' : 'Готов',
            color: openTasks.any((t) => t.service == 'Транспорт') ? AA.avariya : AA.norma,
            note: openTasks.any((t) => t.service == 'Транспорт') ? 'нужен доп. борт' : 'все места в автобусах',
          ),
          Kpi(
            label: 'Подготовка комнат',
            value: openTasks.any((t) => t.service == 'Хозслужба') ? 'В работе' : '100%',
            color: openTasks.any((t) => t.service == 'Хозслужба') ? AA.orange : AA.norma,
            note: openTasks.any((t) => t.service == 'Хозслужба') ? 'уборка не завершена' : 'комнаты приняты',
          ),
          const Kpi(
            label: 'Питание',
            value: 'Рассчитано',
            color: AA.norma,
            note: 'по сменам (день/ночь)',
          ),
        ]),
        const SizedBox(height: 24),
        const Rule('Согласованные задачи службам на одно событие HR'),
        SimpleTable(
          columns: const ['Служба', 'Задача', 'Статус', 'Демо-действие'],
          flex: const [2, 5, 2, 2],
          rows: [
            for (final t in tasks)
              [
                Cell(t.service, strong: true),
                Cell(t.title, sub: t.detail),
                Align(
                  alignment: Alignment.centerLeft,
                  child: resolvedTaskIds.contains(t.id)
                      ? const Tag('Выполнено', color: AA.norma)
                      : Tag('Требует внимания', color: t.severity, filled: t.severity == AA.avariya),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Btn(
                    resolvedTaskIds.contains(t.id) ? 'Вернуть' : 'Решить',
                    small: true,
                    kind: resolvedTaskIds.contains(t.id) ? BtnKind.ghost : BtnKind.outline,
                    onPressed: () => onToggleTask(t.id),
                  ),
                ),
              ],
          ],
        ),
        const SizedBox(height: 36),
        const Rule('Симулятор резерва инфраструктуры (на реальном срезе лагеря)'),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'База: ${base.total} кроватей (${base.repair} на ремонте, ${base.busy} занято). '
                'Сдвигайте ползунки, чтобы проверить устойчивость объекта к внеплановому заезду или ремонту.',
                style: const TextStyle(fontSize: 15, color: AA.darkGray),
              ),
              const SizedBox(height: 20),
              LayoutBuilder(
                builder: (context, constraints) {
                  final arrivalsSlider = _SliderControl(
                    label: 'Дополнительный заезд',
                    valueText: '+$extraArrivals чел.',
                    value: extraArrivals.toDouble(),
                    max: 120,
                    divisions: 24,
                    onChanged: (v) => onExtraArrivalsChanged(v.round()),
                  );
                  final repairSlider = _SliderControl(
                    label: 'Дополнительные места на ремонте',
                    valueText: '+$extraRepairBeds мест',
                    value: extraRepairBeds.toDouble(),
                    max: 60,
                    divisions: 15,
                    onChanged: (v) => onExtraRepairChanged(v.round()),
                  );

                  if (constraints.maxWidth < 760) {
                    return Column(
                      children: [
                        arrivalsSlider,
                        const SizedBox(height: 16),
                        repairSlider,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: arrivalsSlider),
                      const SizedBox(width: 28),
                      Expanded(child: repairSlider),
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),
              KpiRow(children: [
                Kpi(
                  label: 'Расчётная загрузка',
                  value: '${loadPct.toStringAsFixed(1)}%',
                  color: reserveColor,
                  note: loadPct > 92 ? 'выше безопасного порога 92%' : 'в пределах нормы',
                ),
                Kpi(label: 'Доступно кроватей', value: '$available', note: 'без учёта ремонта'),
                Kpi(label: 'Потребность', value: '$demand', note: 'текущие + доп. заезд'),
                Kpi(
                  label: 'Резерв мест',
                  value: '$reserve',
                  color: reserveColor,
                  note: reserve < 0 ? 'критический дефицит' : 'буфер на ЧС и ремонт',
                ),
              ]),
              const SizedBox(height: 16),
              Callout(
                color: reserve < 0 ? AA.avariya : AA.orange,
                icon: reserve < 0 ? Icons.warning_amber_outlined : Icons.info_outline,
                title: reserve < 0
                    ? 'Резерв исчерпан: не хватает ${reserve.abs()} мест'
                    : 'Ограничение суммарной модели',
                text: reserve < 0
                    ? 'Требуется снятие комнат с ремонта, перераспределение подрядчиков или смещение графика заезда.'
                    : 'Суммарный резерв ($reserve мест) не гарантирует 100% расселение: реальное ядро дополнительно '
                        'проверяет лагерь, пол, смену и закрепление пар.',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SliderControl extends StatelessWidget {
  const _SliderControl({
    required this.label,
    required this.valueText,
    required this.value,
    required this.max,
    required this.divisions,
    required this.onChanged,
  });

  final String label;
  final String valueText;
  final double value;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AA.gray200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500))),
              Text(valueText, style: AA.number(18, color: AA.orange)),
            ],
          ),
          Slider(
            value: value,
            min: 0,
            max: max,
            divisions: divisions,
            activeColor: AA.orange,
            inactiveColor: AA.gray200,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _OptimizerAndWellbeingView extends StatelessWidget {
  const _OptimizerAndWellbeingView({required this.store});

  final AdminStore store;

  @override
  Widget build(BuildContext context) {
    final nightWorkers = store.people.values.where((p) => !p.isGuest && p.night).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Rule('1. Умное расселение без лишних переездов (Оптимизатор CP-SAT)'),
        const Callout(
          title: 'Зачем это нужно',
          text: 'Текущий алгоритм уже расселяет без нарушений 6 правил. '
              'Математический оптимизатор (CP-SAT) идёт дальше: из всех допустимых вариантов он выбирает лучший — '
              'чтобы люди реже меняли кровать и в лагере оставалось больше свободного резерва.',
        ),
        const SizedBox(height: 16),
        const KpiRow(children: [
          Kpi(
            dark: true,
            label: 'Без места в прогнозе',
            value: '1 → 0',
            color: AA.yellow,
            note: 'решает дефицит 19.01 без ручных исключений',
          ),
          Kpi(
            label: 'Лишних переселений',
            value: '−79%',
            color: AA.norma,
            note: '14 → 3 за 16 пересменок (демо-оценка)',
          ),
          Kpi(
            label: 'На своей кровати',
            value: '98.7%',
            color: AA.norma,
            note: 'вместо 94.2% у текущего алгоритма',
          ),
        ]),
        const SizedBox(height: 16),
        const SimpleTable(
          columns: ['Что улучшаем', 'Сейчас', 'С оптимизатором', 'Польза для лагеря'],
          flex: [3, 2, 2, 4],
          rows: [
            [
              Cell('Нерасселённые сотрудники', strong: true),
              Cell('1 чел.', number: true, color: AA.avariya),
              Cell('0 чел.', number: true, color: AA.norma, strong: true),
              Cell('Коменданту не нужно искать место вручную'),
            ],
            [
              Cell('Ненужные переезды между комнатами', strong: true),
              Cell('14', number: true),
              Cell('3', number: true, color: AA.norma, strong: true),
              Cell('Вахтовики возвращаются в привычную комнату'),
            ],
            [
              Cell('Сохранение закреплённых кроватей', strong: true),
              Cell('94.2%', number: true),
              Cell('98.7%', number: true, color: AA.norma, strong: true),
              Cell('Сменщики стабильно живут на закреплённой койке'),
            ],
            [
              Cell('Резерв свободных мест', strong: true),
              Cell('11.4%', number: true),
              Cell('14.8%', number: true, color: AA.norma, strong: true),
              Cell('Запас на внеплановый ремонт или подрядчиков'),
            ],
          ],
        ),
        const SizedBox(height: 36),
        const Rule('2. Комфорт и сон вахтовиков (Условия среды)'),
        const Callout(
          color: AA.norma,
          icon: Icons.bedtime_outlined,
          title: 'Зачем это нужно',
          text: 'На руднике вахтовик не только работает, но и восстанавливается между сменами. '
              'Система синхронизирует ремонты, уборку и сервисы с графиком смен — без слежки за людьми.',
        ),
        const SizedBox(height: 16),
        KpiRow(children: [
          Kpi(
            label: 'Ночная смена в лагере',
            value: '$nightWorkers',
            note: 'реальных сотрудников в справочнике',
          ),
          const Kpi(
            label: 'Тихие часы ремонта',
            value: '08:30–18:00',
            color: AA.norma,
            note: 'защита дневного сна в Л2 и ночных комнатах',
          ),
          const Kpi(
            label: 'Доступность сервисов',
            value: '24/7',
            note: 'спортзал, питание и заявки под график смены',
          ),
        ]),
        const SizedBox(height: 16),
        const SimpleTable(
          columns: ['Проблема на объекте', 'Как решает «Жайлоо»', 'Результат'],
          flex: [3, 5, 3],
          rows: [
            [
              Cell('Шумный ремонт днём мешает спать ночной смене', strong: true),
              Cell('Мастер при назначении работ в Л2 / ночных комнатах П2 сразу видит запрет на шум и свободное окно.'),
              Cell('Полноценный сон и меньше усталости'),
            ],
            [
              Cell('Бытовые поломки копятся до жалоб', strong: true),
              Cell('Вахтовик в 2 клика отмечает проблему (отопление, душ, свет) в «Жайлоо Life» → заявка уходит мастеру.'),
              Cell('Быстрое устранение до эскалации'),
            ],
            [
              Cell('Опасение контроля над сотрудниками', strong: true),
              Cell('Оценивается состояние комнат и сервисов, а не личные показатели или «рейтинги» людей.'),
              Cell('Высокое доверие коллектива'),
            ],
          ],
        ),
      ],
    );
  }
}

class _ArchitectureRoadmapView extends StatelessWidget {
  const _ArchitectureRoadmapView();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Rule('Модульная архитектура Altyn Core'),
        SimpleTable(
          columns: ['Компонент ядра', 'Роль в платформе', 'Статус'],
          flex: [3, 6, 2],
          rows: [
            [
              Cell('State Engine', strong: true),
              Cell('Единое состояние коек, комнат, смен, броней и ревизий'),
              Align(alignment: Alignment.centerLeft, child: Tag('Реализовано', color: AA.norma)),
            ],
            [
              Cell('Rules Engine', strong: true),
              Cell('Проверка правил 1–6 (лагерь, пол, смена, пары, ремонт)'),
              Align(alignment: Alignment.centerLeft, child: Tag('Реализовано', color: AA.norma)),
            ],
            [
              Cell('Allocation & Simulation Engine', strong: true),
              Cell('Расселение, preview/commit, прогноз пересменок и эвакуации ремонта'),
              Align(alignment: Alignment.centerLeft, child: Tag('Реализовано', color: AA.norma)),
            ],
            [
              Cell('Event & Workflow Engine', strong: true),
              Cell('Автоматические задачи службам (транспорт, уборка, питание) от событий HR'),
              Align(alignment: Alignment.centerLeft, child: Tag('Этап 2', color: AA.orange)),
            ],
            [
              Cell('Optimization Engine (CP-SAT)', strong: true),
              Cell('Сравнение сценариев и минимизация переселений при сохранении правил'),
              Align(alignment: Alignment.centerLeft, child: Tag('Этап 3', color: AA.gray)),
            ],
            [
              Cell('Platform & ERP Adapters', strong: true),
              Cell('Конфигурация правил под новые корпуса и участки рудника, интеграция с 1С и HR'),
              Align(alignment: Alignment.centerLeft, child: Tag('Этап 4', color: AA.gray)),
            ],
          ],
        ),
        SizedBox(height: 36),
        Rule('Roadmap внедрения (по проверяемым результатам)'),
        SimpleTable(
          columns: ['Этап', 'Горизонт', 'Ключевой результат (критерий перехода)', 'Статус'],
          flex: [3, 2, 6, 2],
          rows: [
            [
              Cell('1. Foundation', strong: true),
              Cell('0–1 мес.'),
              Cell('Единый контур Flutter + FastAPI/SQLite, обе площадки без ручного дублирования'),
              Align(alignment: Alignment.centerLeft, child: Tag('В работе', color: AA.orange, filled: true)),
            ],
            [
              Cell('2. Coordination', strong: true),
              Cell('1–3 мес.'),
              Cell('Одно изменение списка HR формирует согласованный план для всех служб'),
              Align(alignment: Alignment.centerLeft, child: Tag('Следующий', color: AA.orange)),
            ],
            [
              Cell('3. Intelligence', strong: true),
              Cell('3–6 мес.'),
              Cell('Симулятор резерва, CP-SAT оптимизация, измеримое улучшение против ручного плана'),
              Align(alignment: Alignment.centerLeft, child: Tag('План')),
            ],
            [
              Cell('4. Scaling', strong: true),
              Cell('6–12 мес.'),
              Cell('Подключение новых корпусов, подрядчиков и служб «Альянс Алтын» без доработки ядра'),
              Align(alignment: Alignment.centerLeft, child: Tag('План')),
            ],
            [
              Cell('5. Adaptive Operations', strong: true),
              Cell('12–24 мес.'),
              Cell('Анализ накопленной истории, моделирование расширения инфраструктуры'),
              Align(alignment: Alignment.centerLeft, child: Tag('План')),
            ],
          ],
        ),
        SizedBox(height: 36),
        Rule('Контур масштабирования «Альянс Алтын»'),
        Panel(
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              Tag('Пионерский лагерь', color: AA.norma, filled: true),
              Tag('Лагерь 2700', color: AA.norma, filled: true),
              Tag('Новые корпуса и участки Джеруя', color: AA.darkGray),
              Tag('Подрядные организации', color: AA.darkGray),
              Tag('Транспорт и доставка вахт', color: AA.darkGray),
              Tag('Столовая и хозслужба', color: AA.darkGray),
              Tag('Интеграция с 1С / HR', color: AA.darkGray),
            ],
          ),
        ),
      ],
    );
  }
}


String _mln(int v) => '${(v / 1e6).toStringAsFixed(1).replaceAll('.', ',')} млн с';

/// 1C exchange: the camp sends the timesheet, 1C:ZUP returns rates and pay.
class _IntegrationsView extends StatelessWidget {
  const _IntegrationsView({required this.store});

  final AdminStore store;

  @override
  Widget build(BuildContext context) {
    final people = store.model.people;
    final rows = <(Person, Payslip)>[];
    for (final st in store.stays.values) {
      final p = people[st.personId];
      if (p == null || p.isGuest || !st.from.isBefore(kAdminNow)) continue;
      final total = st.to.difference(st.from).inDays.clamp(1, 60);
      final worked = kAdminNow.difference(st.from).inDays.clamp(1, total);
      rows.add((
        p,
        Payslip.of(
          tabNo: p.id,
          position: p.position,
          nightShift: p.shift == 'Ночная',
          camp2700: p.camp == kCamp2700,
          shifts: worked,
          totalShifts: total,
          rotationEnd: st.to,
        ),
      ));
    }
    rows.sort((a, b) => a.$1.id.compareTo(b.$1.id));
    final gross = rows.fold<int>(0, (s, r) => s + r.$2.gross);
    final net = rows.fold<int>(0, (s, r) => s + r.$2.net);
    final shifts = rows.fold<int>(0, (s, r) => s + r.$2.shifts);
    final staff = people.values.where((p) => !p.isGuest).length;
    // A mix of camps, shifts and positions, not just the first ИТР rows.
    final sample = <(Person, Payslip)>[];
    final seen = <String>{};
    for (final r in rows) {
      final key = '${r.$1.camp}|${r.$1.shift}|${shiftRateFor(r.$1.position)}';
      if (seen.add(key)) sample.add(r);
      if (sample.length == 8) break;
    }

    Widget status(String t, Color c, {bool filled = false}) =>
        Align(alignment: Alignment.centerLeft, child: Tag(t, color: c, filled: filled));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Callout(
          icon: Icons.sync_alt,
          title: 'Жайлоо не заменяет 1С, а кормит её точными данными',
          text: 'Расселение уже знает, кто и сколько дней реально прожил на объекте, в какую смену и в каком лагере. '
              'Эти дни уходят в 1С:ЗУП как табель, а обратно приходят ставка, начисления и дата выплаты. '
              'Вахтовик видит свою зарплату в том же приложении, где комната и спортзал. Цифры ниже демо.',
        ),
        const SizedBox(height: 24),
        KpiRow(children: [
          Kpi(label: 'Сотрудников в обмене', value: '$staff', note: 'справочник кейса, без гостей'),
          Kpi(label: 'Табель за сегодня', value: '$shifts', note: 'смен у ${rows.length} человек на объекте'),
          Kpi(label: 'Начислено (демо)', value: _mln(gross), note: 'фонд оплаты текущих вахт'),
          Kpi(label: 'К выплате (демо)', value: _mln(net), note: 'после соцфонда и подоходного'),
        ]),
        const SizedBox(height: 36),
        const Rule('Обмен данными'),
        SimpleTable(
          columns: const ['Откуда → куда', 'Что передаётся', 'Когда', 'Статус'],
          flex: const [3, 6, 2, 2],
          rows: [
            [
              const Cell('Жайлоо → 1С:ЗУП', strong: true),
              const Cell('Табель: дни на объекте, ночные смены, лагерь (высокогорная надбавка)'),
              const Cell('каждый день 06:00'),
              status('Демо в приложении', AA.orange, filled: true),
            ],
            [
              const Cell('1С:ЗУП → Жайлоо', strong: true),
              const Cell('Ставка, начисления, удержания, дата выплаты, остаток отпуска → экран вахтовика'),
              const Cell('после расчёта'),
              status('Демо в приложении', AA.orange, filled: true),
            ],
            [
              const Cell('1С / HR → Жайлоо', strong: true),
              const Cell('Приём, увольнение, перевод, график вахты: списки пересменки без Excel'),
              const Cell('по событию'),
              status('Этап 4', AA.gray),
            ],
            [
              const Cell('Жайлоо → 1С:Бухгалтерия', strong: true),
              const Cell('Проживание гостей и подрядчиков для выставления счетов'),
              const Cell('раз в месяц'),
              status('План', AA.gray),
            ],
            [
              const Cell('СКУД → Жайлоо', strong: true),
              const Cell('Фактический вход и выход: сверка табеля с реальным присутствием'),
              const Cell('онлайн'),
              status('План', AA.gray),
            ],
            [
              const Cell('Жайлоо → Столовая, транспорт', strong: true),
              const Cell('Порции и места в автобусе по сменам на каждую пересменку'),
              const Cell('к пересменке'),
              status('План', AA.gray),
            ],
          ],
        ),
        const SizedBox(height: 36),
        const Rule('Пример ответа 1С:ЗУП · сотрудники на объекте (демо-ставки)'),
        SimpleTable(
          columns: const ['Сотрудник', 'Должность', 'Ставка', 'Смен', 'Начислено', 'К выплате'],
          flex: const [4, 4, 2, 2, 2, 2],
          rows: [
            for (final (p, slip) in sample)
              [
                Cell(p.name, sub: 'таб. ${p.id} · ${campShort(p.camp)} · ${p.shift.toLowerCase()}', strong: true),
                Cell(p.position),
                Cell('${som(slip.rate)} с', number: true),
                Cell('${slip.shifts} из ${slip.totalShifts}', number: true),
                Cell('${som(slip.gross)} с', number: true),
                Cell('${som(slip.net)} с', number: true, strong: true),
              ],
          ],
        ),
        const SizedBox(height: 36),
        const Rule('Как подключается'),
        const SimpleTable(
          columns: ['Шаг', 'Что делаем'],
          flex: [2, 8],
          rows: [
            [Cell('1. Канал', strong: true), Cell('Стандартный OData-интерфейс 1С или файл обмена XML/CSV по расписанию')],
            [Cell('2. Ключ', strong: true), Cell('Табельный номер: он уже общий для 1С, списков ОК и расселения')],
            [Cell('3. Сверка', strong: true), Cell('Расхождения табеля и 1С попадают коменданту как задача, а не теряются')],
            [Cell('4. Доступ', strong: true), Cell('Вахтовик видит только свою зарплату, после входа по своему ПИН')],
          ],
        ),
      ],
    );
  }
}
