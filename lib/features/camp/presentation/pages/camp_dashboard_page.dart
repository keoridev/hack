import 'package:app_base/core/theme/app_colors.dart';
import 'package:app_base/core/theme/app_spacing.dart';
import 'package:app_base/core/widgets/aa_brand_widgets.dart';
import 'package:flutter/material.dart';

class _Resident {
  _Resident({
    required this.name,
    required this.mate,
    required this.reason,
    this.conflict = false,
  });

  final String name;
  final String mate;
  final String reason;
  final bool conflict;
}

class _Room {
  _Room({
    required this.id,
    required this.building,
    required this.label,
    required this.shift,
    required this.capacity,
    required this.residents,
    this.repair = false,
    this.women = false,
  });

  final String id;
  final String building;
  final String label;
  String shift; // day | night | free
  final int capacity;
  bool repair;
  final bool women;
  final List<_Resident> residents;
}

class _UnassignedPerson {
  _UnassignedPerson({
    required this.id,
    required this.name,
    required this.dept,
    required this.reason,
    required this.suggestion,
  });

  final String id;
  final String name;
  final String dept;
  final String reason;
  final String suggestion;
}

class CampDashboardPage extends StatefulWidget {
  const CampDashboardPage({super.key});

  @override
  State<CampDashboardPage> createState() => _CampDashboardPageState();
}

class _CampDashboardPageState extends State<CampDashboardPage> {
  String _camp = 'pioner';
  String _selectedRoomId = 'П2-214';
  bool _hasRuleViolation = false;

  late Map<String, List<_Room>> _rooms;
  late List<_UnassignedPerson> _unassigned;

  @override
  void initState() {
    super.initState();
    _resetDemoData();
  }

  void _resetDemoData() {
    _hasRuleViolation = false;
    _rooms = {
      'pioner': [
        _Room(
          id: 'П1-102',
          building: 'П1',
          label: 'Инженеры',
          shift: 'day',
          capacity: 2,
          residents: [
            _Resident(
              name: 'Сыдыков Э.',
              mate: 'Осмонов К.',
              reason: 'Инженер → П1 (профиль). Дневная смена (Пр. 2). Прежняя кровать.',
            ),
            _Resident(
              name: 'Мамытов А.',
              mate: 'Бектуров Р.',
              reason: 'Инженер → П1. Кровать сменщика Бектурова Р. (Пр. 3).',
            ),
          ],
        ),
        _Room(
          id: 'П2-214',
          building: 'П2',
          label: 'Фабрика',
          shift: 'day',
          capacity: 4,
          residents: [
            _Resident(
              name: 'Асанов Б.',
              mate: 'Исаев Н.',
              reason:
                  'Фабрика → П2 (Пр. 1). Дневная смена (Пр. 2). Кровать сменщика Исаева Н. (Пр. 3).',
            ),
            _Resident(
              name: 'Жумабеков Т.',
              mate: 'Алиев М.',
              reason: 'Фабрика → П2. Подселён к коллеге по бригаде.',
            ),
            _Resident(
              name: 'Каримов Д.',
              mate: '—',
              reason: 'Ремонтная служба → П2. Свободная койка в дневной комнате.',
            ),
          ],
        ),
        _Room(
          id: 'П2-218',
          building: 'П2',
          label: 'Энергетика',
          shift: 'night',
          capacity: 4,
          residents: [
            _Resident(
              name: 'Нурматов С.',
              mate: 'Токтосунов Б.',
              reason: 'Энергетика → П2. Ночная смена → отдельная ночная комната (Пр. 2).',
            ),
            _Resident(
              name: 'Эргешов К.',
              mate: 'Сатыбалдиев У.',
              reason: 'Энергетика → П2. Кровать сменщика (Пр. 3).',
            ),
          ],
        ),
        _Room(
          id: 'П3-201',
          building: 'П3 (2 эт.)',
          label: 'Женский этаж',
          shift: 'day',
          capacity: 2,
          women: true,
          residents: [
            _Resident(
              name: 'Абдрахманова Г.',
              mate: 'Исмаилова А.',
              reason: 'Женщина → 2-й этаж П3 (Пр. 4 приоритетнее профиля корпуса).',
            ),
            _Resident(
              name: 'Кубанычбекова Н.',
              mate: 'Омурова Ж.',
              reason: 'Женщина, инженер → 2-й этаж П3 (Пр. 4).',
            ),
          ],
        ),
        _Room(
          id: 'П3-105',
          building: 'П3',
          label: 'Транспорт',
          shift: 'free',
          capacity: 4,
          repair: true,
          residents: [],
        ),
        _Room(
          id: 'П4-101',
          building: 'П4',
          label: 'Гости / Резерв',
          shift: 'free',
          capacity: 4,
          residents: [],
        ),
      ],
      '2700': [
        _Room(
          id: 'Л1-104',
          building: 'Л1',
          label: 'Рудник · День',
          shift: 'day',
          capacity: 4,
          residents: [
            _Resident(
              name: 'Орозов М.',
              mate: 'Бакиров А.',
              reason: 'Рудник 2700 м → Л1 дневная (Пр. 1, 2). Кровать сменщика (Пр. 3).',
            ),
            _Resident(
              name: 'Таалайбеков Э.',
              mate: 'Джумаев Р.',
              reason: 'Рудник → Л1. Вернулся на прежнюю кровать.',
            ),
          ],
        ),
        _Room(
          id: 'Л2-209',
          building: 'Л2',
          label: 'Рудник · Ночь',
          shift: 'night',
          capacity: 4,
          residents: [
            _Resident(
              name: 'Кыдыров Т.',
              mate: 'Султанов Н.',
              reason: 'Рудник, ночная смена → Л2 (Пр. 1, 2). Кровать сменщика (Пр. 3).',
            ),
            _Resident(
              name: 'Шакиров Б.',
              mate: 'Аманов Ч.',
              reason: 'Рудник, ночная смена → Л2.',
            ),
          ],
        ),
        _Room(
          id: 'Л2-212',
          building: 'Л2',
          label: 'Рудник · Ночь',
          shift: 'free',
          capacity: 4,
          repair: true,
          residents: [],
        ),
      ],
    };

    _unassigned = [
      _UnassignedPerson(
        id: 'u1',
        name: 'Токтогулова А.',
        dept: 'Транспорт · Жен., День',
        reason: 'Женский этаж П3 заполнен (40/40). Правила 4 и 6.',
        suggestion: 'Разместить в резерве П4 (исключение)',
      ),
      _UnassignedPerson(
        id: 'u2',
        name: 'Бекова С.',
        dept: 'Рудник 2700 · Жен., Ночь',
        reason: 'Конфликт Правил 1 и 4: работа на 2700 м, а женский этаж только в П3.',
        suggestion: 'Назначить резерв в П4 (исключение)',
      ),
    ];

    _selectedRoomId = _rooms[_camp]!.first.id;
  }

  void _toggleRepair(_Room room) {
    setState(() {
      room.repair = !room.repair;
      if (room.repair && room.residents.isNotEmpty) {
        for (final res in room.residents) {
          _unassigned.insert(
            0,
            _UnassignedPerson(
              id: 'rel-${DateTime.now().microsecondsSinceEpoch}-${res.name}',
              name: res.name,
              dept: '${room.label} · Переселение',
              reason: 'Комната ${room.id} переведена на ремонт (Правило 5).',
              suggestion: 'Авто-пересадить в резерв П4',
            ),
          );
        }
        room.residents.clear();
      }
    });
  }

  void _triggerRule2Conflict() {
    setState(() {
      _camp = 'pioner';
      _selectedRoomId = 'П2-214';
      final room = _rooms['pioner']!.firstWhere((r) => r.id == 'П2-214');
      if (!room.residents.any((r) => r.conflict)) {
        room.residents.add(
          _Resident(
            name: 'Нурматов С. (Ночь)',
            mate: 'Токтосунов Б.',
            conflict: true,
            reason: 'Нарушает Правило 2: попытка подселить ночную смену в дневную комнату!',
          ),
        );
      }
      _hasRuleViolation = true;
    });
  }

  void _resolveUnassigned(_UnassignedPerson person) {
    setState(() {
      _unassigned.removeWhere((p) => p.id == person.id);
      final p4 = _rooms['pioner']!.firstWhere((r) => r.id == 'П4-101');
      if (p4.residents.length < p4.capacity) {
        p4.residents.add(
          _Resident(
            name: person.name,
            mate: '—',
            reason: 'Ручное исключение коменданта (записано в журнал аудита).',
          ),
        );
        p4.shift = 'day';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final campRooms = _rooms[_camp]!;
    final selectedRoom = campRooms.firstWhere(
      (r) => r.id == _selectedRoomId,
      orElse: () => campRooms.first,
    );
    final isWide = MediaQuery.sizeOf(context).width >= 960;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppSpacing.md,
        title: Row(
          children: [
            const AaLogoMark(size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'АЛЬЯНС АЛТЫН',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: colors.textPrimary,
                    ),
                  ),
                  Text(
                    'ЖАЙЛОО · Панель коменданта',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: colors.accent,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: AppSpacing.md),
            child: Center(
              child: AaStatusBadge(
                label: 'Локальный сервер',
                type: AaStatusType.norm,
                icon: Icons.wifi_tethering_rounded,
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AaSectorHeader(
                  leftLabel: 'Сектор 01-1 · Расселение',
                  rightLabel:
                      _camp == 'pioner' ? 'Пионерский · 1800 м' : 'Лагерь 2700 · 2700 м',
                ),
                const SizedBox(height: AppSpacing.md),

                // Camp Switcher + Live Rule Auditor
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Wrap(
                      spacing: 8,
                      children: [
                        _CampButton(
                          label: 'Пионерский (1800 м)',
                          selected: _camp == 'pioner',
                          onTap: () => setState(() {
                            _camp = 'pioner';
                            _selectedRoomId = _rooms['pioner']!.first.id;
                          }),
                        ),
                        _CampButton(
                          label: 'Лагерь 2700 (2700 м)',
                          selected: _camp == '2700',
                          onTap: () => setState(() {
                            _camp = '2700';
                            _selectedRoomId = _rooms['2700']!.first.id;
                          }),
                        ),
                      ],
                    ),
                    AaStatusBadge(
                      label: _hasRuleViolation
                          ? 'АВАРИЯ: 5/6 правил · Нарушено Правило 2 (П2-214)'
                          : 'Аудитор правил: 6/6 соблюдено · 0 нарушений',
                      type: _hasRuleViolation ? AaStatusType.alarm : AaStatusType.norm,
                      icon: _hasRuleViolation
                          ? Icons.warning_amber_rounded
                          : Icons.verified_rounded,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // KPI Cards
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.maxWidth >= 820 ? 4 : 2;
                    return GridView.count(
                      crossAxisCount: cols,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: cols == 4 ? 1.9 : 1.55,
                      children: [
                        AaGradientCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'ЗАСЕЛЕНО НА ВАХТУ',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.6,
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _camp == 'pioner' ? '312 / 350' : '218 / 250',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 26,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    _camp == 'pioner' ? 'Загрузка: 89%' : 'Загрузка: 87%',
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.9),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        _KpiCard(
                          title: 'СВОБОДНО МЕСТ',
                          value: _camp == 'pioner' ? '34' : '28',
                          subtitle: 'Доступно к заселению',
                          valueColor: colors.success,
                        ),
                        _KpiCard(
                          title: 'НА РЕМОНТЕ',
                          value: '4',
                          subtitle: 'Исключено (Правило 5)',
                          valueColor: colors.textPrimary,
                        ),
                        _KpiCard(
                          title: 'БЕЗ МЕСТА',
                          value: '${_unassigned.length}',
                          subtitle: 'Не селим наугад (Пр. 6)',
                          valueColor: colors.error,
                          highlightError: _unassigned.isNotEmpty,
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.md),

                // Main Workspace: Chessboard + Inspector
                if (isWide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 7, child: _buildChessboard(colors, campRooms)),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(flex: 5, child: _buildRightPanel(colors, selectedRoom)),
                    ],
                  )
                else ...[
                  _buildChessboard(colors, campRooms),
                  const SizedBox(height: AppSpacing.md),
                  _buildRightPanel(colors, selectedRoom),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildChessboard(AppColors colors, List<_Room> campRooms) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Шахматка комнат',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                    Text(
                      'Нажмите на комнату — увидите объяснение «почему сюда» и сменщиков',
                      style: TextStyle(fontSize: 12, color: colors.textMuted),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: campRooms.length,
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 220,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.55,
              ),
              itemBuilder: (context, index) {
                final room = campRooms[index];
                final isSelected = room.id == _selectedRoomId;
                final hasConflict = room.residents.any((r) => r.conflict);

                var bg = colors.surface;
                var border = colors.border;
                var fg = colors.textPrimary;

                if (hasConflict) {
                  bg = const Color(0xFFFCEAE6);
                  border = colors.error;
                  fg = colors.error;
                } else if (room.repair) {
                  bg = const Color(0x1AE22D00);
                  border = colors.error.withValues(alpha: 0.5);
                  fg = colors.error;
                } else if (room.women) {
                  bg = const Color(0x1FFF760D);
                  border = colors.accent;
                } else if (room.shift == 'day') {
                  bg = const Color(0x24FCB018);
                  border = colors.brandYellow;
                } else if (room.shift == 'night') {
                  bg = const Color(0xFF1F242D);
                  border = const Color(0xFF1F242D);
                  fg = Colors.white;
                }

                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => setState(() => _selectedRoomId = room.id),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected ? colors.accent : border,
                        width: isSelected ? 2.2 : 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              room.id,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: fg,
                              ),
                            ),
                            Text(
                              room.repair
                                  ? 'РЕМОНТ'
                                  : '${room.residents.length}/${room.capacity}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: fg.withValues(alpha: 0.85),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          room.label,
                          style: TextStyle(
                            fontSize: 12,
                            color: fg.withValues(alpha: 0.8),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Row(
                          children: List.generate(room.capacity, (i) {
                            final filled = i < room.residents.length;
                            final conf = filled && room.residents[i].conflict;
                            final barColor = room.repair
                                ? colors.error.withValues(alpha: 0.35)
                                : conf
                                    ? colors.error
                                    : filled
                                        ? (room.shift == 'night'
                                            ? colors.brandYellow
                                            : colors.success)
                                        : fg.withValues(alpha: 0.18);
                            return Expanded(
                              child: Container(
                                height: 5,
                                margin: EdgeInsets.only(
                                  right: i == room.capacity - 1 ? 0 : 4,
                                ),
                                decoration: BoxDecoration(
                                  color: barColor,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            );
                          }),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 14),
            Divider(color: colors.border),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: _triggerRule2Conflict,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0x1FE22D00),
                    foregroundColor: colors.error,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.bolt_rounded, size: 16),
                  label: const Text(
                    'Тест: ночник в дневную комнату',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => setState(_resetDemoData),
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text(
                    'Сбросить демо',
                    style: TextStyle(fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRightPanel(AppColors colors, _Room room) {
    final shiftText = room.repair
        ? 'На ремонте'
        : room.shift == 'day'
            ? 'Дневная смена'
            : room.shift == 'night'
                ? 'Ночная смена'
                : 'Свободна (любая смена)';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'КАРТОЧКА КОМНАТЫ',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                    color: colors.accent,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            room.id,
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                          ),
                          Text(
                            '${room.building} · ${room.label} · $shiftText',
                            style: TextStyle(fontSize: 12, color: colors.textMuted),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.tonal(
                      onPressed: () => _toggleRepair(room),
                      style: FilledButton.styleFrom(
                        backgroundColor: room.repair
                            ? const Color(0x1F00948D)
                            : const Color(0x1FE22D00),
                        foregroundColor: room.repair ? colors.success : colors.error,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        room.repair ? 'Снять ремонт' : 'На ремонт',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (room.residents.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colors.surfaceElevated,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      room.repair
                          ? 'Комната исключена из расселения по Правилу 5.'
                          : 'Свободных коек: ${room.capacity}',
                      style: TextStyle(fontSize: 12.5, color: colors.textMuted),
                    ),
                  )
                else
                  ...room.residents.map(
                    (res) => Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: res.conflict
                            ? const Color(0x1AE22D00)
                            : colors.surfaceElevated,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: res.conflict ? colors.error : colors.border,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                res.name,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: res.conflict
                                      ? colors.error
                                      : colors.textPrimary,
                                ),
                              ),
                              Text(
                                'Сменщик: ${res.mate}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: colors.textMuted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${res.conflict ? '⚠ Конфликт: ' : 'Почему сюда: '}${res.reason}',
                            style: TextStyle(
                              fontSize: 12,
                              color: res.conflict ? colors.error : colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.card),
            side: BorderSide(color: colors.error.withValues(alpha: 0.3)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'БЕЗ МЕСТА (ПРАВИЛО 6)',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                        color: colors.error,
                      ),
                    ),
                    AaStatusBadge(
                      label: '${_unassigned.length} чел.',
                      type: _unassigned.isEmpty
                          ? AaStatusType.norm
                          : AaStatusType.alarm,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_unassigned.isEmpty)
                  Text(
                    '✓ Все сотрудники расселены.',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colors.success,
                    ),
                  )
                else
                  ..._unassigned.map(
                    (u) => Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0x0FE22D00),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: colors.error.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${u.name} · ${u.dept}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            u.reason,
                            style: TextStyle(fontSize: 12, color: colors.error),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: () => _resolveUnassigned(u),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: Text(
                              '→ ${u.suggestion}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CampButton extends StatelessWidget {
  const _CampButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? colors.accent : colors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? colors.accent : colors.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : colors.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.valueColor,
    this.highlightError = false,
  });

  final String title;
  final String value;
  final String subtitle;
  final Color valueColor;
  final bool highlightError;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Card(
      color: highlightError ? const Color(0x10E22D00) : colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.card),
        side: BorderSide(
          color: highlightError
              ? colors.error.withValues(alpha: 0.35)
              : colors.border,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: TextStyle(
                color: highlightError ? colors.error : colors.textMuted,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.6,
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    color: valueColor,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: colors.textMuted,
                    fontSize: 11.5,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
