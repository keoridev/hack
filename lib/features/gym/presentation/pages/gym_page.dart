import 'package:app_base/core/theme/app_colors.dart';
import 'package:app_base/core/theme/app_spacing.dart';
import 'package:app_base/core/widgets/aa_brand_widgets.dart';
import 'package:flutter/material.dart';

class _GymSession {
  _GymSession({
    required this.id,
    required this.title,
    required this.time,
    required this.booked,
    required this.capacity,
    required this.recommended,
    this.waitlist = 0,
  });

  final String id;
  final String title;
  final String time;
  int booked;
  final int capacity;
  final bool recommended;
  int waitlist;
  String? userStatus; // null | booked | waitlist
}

class _Attendee {
  _Attendee({
    required this.name,
    required this.room,
    required this.status,
  });

  final String name;
  final String room;
  String status; // present | absent | pending
}

class GymPage extends StatefulWidget {
  const GymPage({super.key});

  @override
  State<GymPage> createState() => _GymPageState();
}

class _GymPageState extends State<GymPage> {
  bool _isInstructor = false;
  String _camp = 'pioner';

  final Map<String, List<_GymSession>> _sessions = {
    'pioner': [
      _GymSession(
        id: 'g1',
        title: 'Фитнес-зал (вечер)',
        time: '19:00 – 20:00',
        booked: 14,
        capacity: 15,
        recommended: true,
      ),
      _GymSession(
        id: 'g2',
        title: 'Волейбол · Площадка',
        time: '20:30 – 21:30',
        booked: 12,
        capacity: 12,
        recommended: true,
        waitlist: 1,
      ),
      _GymSession(
        id: 'g3',
        title: 'Футбол · Поле',
        time: '18:00 – 19:30',
        booked: 18,
        capacity: 22,
        recommended: false,
      ),
    ],
    '2700': [
      _GymSession(
        id: 'g4',
        title: 'Фитнес-зал · Лёгкая растяжка',
        time: '11:00 – 12:00',
        booked: 6,
        capacity: 12,
        recommended: true,
      ),
      _GymSession(
        id: 'g5',
        title: 'Фитнес-зал · Силовая',
        time: '14:00 – 15:00',
        booked: 12,
        capacity: 12,
        recommended: true,
        waitlist: 2,
      ),
    ],
  };

  final List<_Attendee> _attendees = [
    _Attendee(name: 'Асанов Б.', room: 'П2-214', status: 'present'),
    _Attendee(name: 'Жумабеков Т.', room: 'П2-214', status: 'present'),
    _Attendee(name: 'Сыдыков Э.', room: 'П1-102', status: 'present'),
    _Attendee(name: 'Каримов Д.', room: 'П2-214', status: 'pending'),
    _Attendee(name: 'Абдрахманова Г.', room: 'П3-201', status: 'absent'),
  ];

  void _toggleBook(_GymSession s) {
    setState(() {
      if (s.userStatus == 'booked') {
        s.userStatus = null;
        s.booked = (s.booked - 1).clamp(0, s.capacity);
      } else if (s.userStatus == 'waitlist') {
        s.userStatus = null;
        s.waitlist = (s.waitlist - 1).clamp(0, 99);
      } else if (s.booked < s.capacity) {
        s.booked += 1;
        s.userStatus = 'booked';
      } else {
        s.waitlist += 1;
        s.userStatus = 'waitlist';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppSpacing.md,
        title: Row(
          children: [
            const AaLogoMark(size: 26),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _isInstructor ? 'Инструктор' : 'Спортзал',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.md),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Вахтовик')),
                ButtonSegment(value: true, label: Text('Инструктор')),
              ],
              selected: {_isInstructor},
              onSelectionChanged: (v) => setState(() => _isInstructor = v.first),
              style: ButtonStyle(
                visualDensity: VisualDensity.compact,
                textStyle: WidgetStateProperty.all(
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: _isInstructor
                ? _buildInstructorView(colors)
                : _buildWorkerView(colors),
          ),
        ),
      ),
    );
  }

  Widget _buildWorkerView(AppColors colors) {
    final is2700 = _camp == '2700';
    final sessions = _sessions[_camp]!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AaSectorHeader(
          leftLabel: 'Сектор 02-1 · Личный кабинет',
          rightLabel: is2700 ? 'Лагерь 2700 м' : 'Пионерский 1800 м',
        ),
        const SizedBox(height: 12),

        // Profile Switcher
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Асанов Б. · Пионерский (День)'),
              selected: !is2700,
              onSelected: (_) => setState(() => _camp = 'pioner'),
            ),
            ChoiceChip(
              label: const Text('Кыдыров Т. · 2700 м (Ночь, 1-й день)'),
              selected: is2700,
              onSelected: (_) => setState(() => _camp = '2700'),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Active Brand Gradient Card: My Room
        AaGradientCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'МОЯ КОМНАТА',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.7,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(AppRadii.full),
                    ),
                    child: Text(
                      is2700 ? 'Ночная смена' : 'Дневная смена',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                is2700 ? 'Корпус Л2 · Комн. 209' : 'Корпус П2 · Комн. 214',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                is2700
                    ? 'Кровать 1 · Сменщик: Султанов Н. (дома)'
                    : 'Кровать 2 · Сменщик: Исаев Н. (дома)',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.94),
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 14),
              Container(height: 1, color: Colors.white.withValues(alpha: 0.25)),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    is2700 ? 'Лагерь 2700 (2700 м)' : 'Пионерский (1800 м)',
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                  const Text(
                    'Вахта: 10–25 дек',
                    style: TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Acclimatization hint on 2700m
        if (is2700) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0x1FFF760D),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.accent.withValues(alpha: 0.4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '⛰ Высота 2700 м · День 1 после заезда',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: colors.accent,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'В первые 48 часов советуем лёгкую нагрузку и растяжку для акклиматизации. Запись не ограничивается.',
                  style: TextStyle(fontSize: 12.5, color: colors.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Спортзал и секции',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
            Text(
              'Под вашу смену',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colors.accent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        ...sessions.map((s) {
          final isFull = s.booked >= s.capacity;
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadii.card),
              side: BorderSide(
                color: s.recommended ? colors.brandYellow : colors.border,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.title,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: colors.textPrimary,
                              ),
                            ),
                            Text(
                              s.time,
                              style: TextStyle(fontSize: 12.5, color: colors.textMuted),
                            ),
                          ],
                        ),
                      ),
                      AaStatusBadge(
                        label: '${s.booked}/${s.capacity}',
                        type: isFull ? AaStatusType.alarm : AaStatusType.norm,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        s.recommended
                            ? '★ Удобно для вашей смены'
                            : 'Доступно по записи',
                        style: TextStyle(fontSize: 12, color: colors.textMuted),
                      ),
                      FilledButton(
                        onPressed: () => _toggleBook(s),
                        style: FilledButton.styleFrom(
                          backgroundColor: s.userStatus == 'booked'
                              ? colors.success
                              : s.userStatus == 'waitlist'
                                  ? colors.brandYellow
                                  : isFull
                                      ? colors.surfaceElevated
                                      : colors.accent,
                          foregroundColor: s.userStatus == 'waitlist' ||
                                  (isFull && s.userStatus == null)
                              ? colors.textPrimary
                              : Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                        ),
                        child: Text(
                          s.userStatus == 'booked'
                              ? '✓ Вы записаны (Отменить)'
                              : s.userStatus == 'waitlist'
                                  ? '⏳ Ожидание #${s.waitlist}'
                                  : isFull
                                      ? 'В лист ожидания'
                                      : 'Записаться',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildInstructorView(AppColors colors) {
    final presentCount = _attendees.where((a) => a.status == 'present').length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AaSectorHeader(
          leftLabel: 'Сектор 03-1 · Инструктор',
          rightLabel: 'Отметка явки',
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'СЕГОДНЯ · 19:00 – 20:00',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: colors.accent,
                            ),
                          ),
                          Text(
                            'Фитнес-зал · Пионерский',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    AaStatusBadge(
                      label: 'Пришли: $presentCount из ${_attendees.length}',
                      type: AaStatusType.norm,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Divider(color: colors.border),
                ..._attendees.map(
                  (a) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                a.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: colors.textPrimary,
                                ),
                              ),
                              Text(
                                'Комната ${a.room}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: colors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Row(
                          children: [
                            ChoiceChip(
                              label: const Text('Пришёл'),
                              selected: a.status == 'present',
                              selectedColor: const Color(0x2900948D),
                              onSelected: (_) =>
                                  setState(() => a.status = 'present'),
                            ),
                            const SizedBox(width: 6),
                            ChoiceChip(
                              label: const Text('Не пришёл'),
                              selected: a.status == 'absent',
                              selectedColor: const Color(0x29E22D00),
                              onSelected: (_) =>
                                  setState(() => a.status = 'absent'),
                            ),
                          ],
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
