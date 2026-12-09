import 'dart:async';

import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/core/theme/app_colors.dart';
import 'package:app_base/features/worker/domain/models.dart';
import 'package:app_base/features/worker/l10n/strings.dart';
import 'package:app_base/features/worker/presentation/widgets/ui.dart';
import 'package:app_base/features/worker/presentation/widgets/worker_widgets.dart';
import 'package:app_base/features/worker/state/worker_store.dart';
import 'package:flutter/material.dart';

class SportPage extends StatefulWidget {
  const SportPage({super.key});

  @override
  State<SportPage> createState() => _SportPageState();
}

class _SportPageState extends State<SportPage> {
  int _dayIndex = 0;
  bool _onlyMine = true;
  SportKind? _kind;
  String? _lastTabNo;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final c = context.colors;
    final w = store.user;
    if (w == null) return const Scaffold(body: SizedBox.shrink());

    if (_lastTabNo != w.tabNo) {
      _lastTabNo = w.tabNo;
      _dayIndex = 0;
      _onlyMine = true;
      _kind = null;
    }

    final days = store.bookableDays;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          children: [
            PageTitle(store.t('sport.title')),
            Text(
              '${store.t('camp.${w.camp.name}')} · ${store.t(w.shift == Shift.day ? 'shift.day' : 'shift.night')}',
              style: TextStyle(fontSize: 16, color: c.textMuted),
            ),
            const SizedBox(height: 20),
            if (days.isEmpty)
              Notice(
                icon: Icons.lock_clock_outlined,
                color: c.accent,
                title: store.t('sport.closed'),
                text: store.t('sport.closedText', {
                  'date': Strings.dayMonth(store.lang, w.shiftStart),
                }),
              )
            else ...[
              _DayStrip(
                days: days,
                selected: _dayIndex.clamp(0, days.length - 1),
                onSelect: (i) => setState(() => _dayIndex = i),
              ),
              const SizedBox(height: 12),
              _FilterSwitch(
                value: _onlyMine,
                label: store.t('sport.onlyMine'),
                onChanged: (v) => setState(() => _onlyMine = v),
              ),
              if (w.camp == Camp.pioneer) ...[
                const SizedBox(height: 12),
                _KindChips(
                  value: _kind,
                  onChanged: (k) => setState(() => _kind = k),
                ),
              ],
              const SizedBox(height: 12),
              _RulesBar(text: store.t('sport.rulesBar')),
              const SizedBox(height: 12),
              ..._sessionList(
                context,
                w,
                days[_dayIndex.clamp(0, days.length - 1)],
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _sessionList(BuildContext context, Worker w, DateTime day) {
    final store = context.store;
    final all = store.sessionsOn(day);
    final upcoming = all.where((x) => !store.isPast(x)).toList();
    final activeKind = w.camp == Camp.pioneer ? _kind : null;
    final byKind = activeKind == null
        ? upcoming
        : upcoming.where((x) => x.template.kind == activeKind).toList();
    final list = _onlyMine ? byKind.where(store.fitsShift).toList() : byKind;
    if (list.isEmpty) {
      return [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                store.t('sport.empty'),
                style: TextStyle(
                  fontSize: 17,
                  color: context.colors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              BigButton(
                label: store.t('sport.showAll'),
                kind: BigButtonKind.secondary,
                onPressed: () => setState(() => _onlyMine = false),
              ),
            ],
          ),
        ),
      ];
    }
    return [
      for (final s in list)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: RepaintBoundary(child: SessionCard(session: s)),
        ),
    ];
  }
}

class _KindChips extends StatelessWidget {
  const _KindChips({required this.value, required this.onChanged});

  final SportKind? value;
  final ValueChanged<SportKind?> onChanged;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final c = context.colors;
    Widget chip(SportKind? k) {
      final sel = k == value;
      return Material(
        color: sel ? AA.inverted : c.surface,
        borderRadius: BorderRadius.circular(AA.rButton),
        child: InkWell(
          borderRadius: BorderRadius.circular(AA.rButton),
          onTap: () => onChanged(k),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Text(
              k == null ? store.t('sport.allKinds') : store.t('kind.${k.name}'),
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w500,
                color: sel ? Colors.white : c.textPrimary,
              ),
            ),
          ),
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        chip(null),
        for (final k in SportKind.values) chip(k),
      ],
    );
  }
}

class _RulesBar extends StatelessWidget {
  const _RulesBar({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AA.rButton),
        border: Border.all(color: c.border, width: 1.2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: 22, color: c.textMuted),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 15,
                height: 1.4,
                color: c.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DayStrip extends StatelessWidget {
  const _DayStrip({
    required this.days,
    required this.selected,
    required this.onSelect,
  });

  final List<DateTime> days;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final c = context.colors;
    return SizedBox(
      height: 84,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: days.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final d = days[i];
          final sel = i == selected;
          final isToday = d == store.today;
          return Material(
            color: sel ? c.textPrimary : c.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(
                color: sel ? c.textPrimary : c.border,
                width: 1.5,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onSelect(i),
              child: SizedBox(
                width: 76,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      isToday
                          ? store.t('sport.today')
                          : Strings.weekdayShort(store.lang, d),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: sel
                            ? c.background
                            : (isToday ? c.accent : c.textMuted),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${d.day}',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w500,
                        color: sel ? c.background : c.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _FilterSwitch extends StatelessWidget {
  const _FilterSwitch({
    required this.value,
    required this.label,
    required this.onChanged,
  });

  final bool value;
  final String label;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: c.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Icon(Icons.schedule_outlined, color: c.textSecondary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w500,
                    color: c.textPrimary,
                  ),
                ),
              ),
              Switch(
                value: value,
                onChanged: onChanged,
                activeTrackColor: c.accent,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SessionCard extends StatelessWidget {
  const SessionCard({required this.session, super.key});

  final SportSession session;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final c = context.colors;
    final s = session;
    final booking = store.bookingFor(s);
    final free = store.freePlaces(s);
    final queue = store.queueLength(s);
    final full = free <= 0;
    final past = store.isPast(s);
    final fits = store.fitsShift(s);

    final Widget action;
    if (past) {
      action = BigButton(label: store.t('sport.past'), onPressed: null);
    } else if (booking?.status == BookingStatus.booked) {
      action = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c.success.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.check_circle_outline_rounded,
                  color: c.success,
                  size: 26,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    store.t('sport.booked'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w500,
                      color: c.success,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          BigButton(
            label: store.t('sport.cancel'),
            kind: BigButtonKind.danger,
            onPressed: () => unawaited(confirmCancel(context, s)),
          ),
        ],
      );
    } else if (booking?.status == BookingStatus.waitlist) {
      action = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            store.t('sport.inQueue', {'n': booking!.position}),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              color: c.warning,
            ),
          ),
          const SizedBox(height: 10),
          BigButton(
            label: store.t('sport.leaveQueue'),
            kind: BigButtonKind.secondary,
            onPressed: () => unawaited(confirmCancel(context, s)),
          ),
        ],
      );
    } else {
      action = BigButton(
        label: store.t(full ? 'sport.joinQueue' : 'sport.book'),
        icon: full ? Icons.hourglass_empty_rounded : Icons.add_rounded,
        kind: full ? BigButtonKind.secondary : BigButtonKind.primary,
        onPressed: () => unawaited(startBooking(context, s)),
      );
    }

    return Opacity(
      opacity: past ? 0.55 : 1,
      child: Panel(
        borderColor: booking?.status == BookingStatus.booked
            ? c.success.withValues(alpha: 0.6)
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sessionTime(s),
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w500,
                          color: c.textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        store.t('kind.${s.template.kind.name}'),
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w500,
                          color: c.textPrimary,
                        ),
                      ),
                      Text(
                        '${store.t('sport.instructor')}: ${s.template.instructor}',
                        style: TextStyle(fontSize: 15, color: c.textMuted),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: c.surfaceElevated,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    kindIcon(s.template.kind),
                    size: 28,
                    color: c.accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    full
                        ? (queue > 0
                            ? '${store.t('sport.full')} · ${store.t('sport.queue', {'n': queue})}'
                            : store.t('sport.full'))
                        : store.t('sport.free', {'n': free, 'c': s.capacity}),
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w500,
                      color: full ? c.error : c.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            LoadBar(value: store.bookedCount(s) / s.capacity, full: full),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  fits ? Icons.check_rounded : Icons.work_outline_rounded,
                  size: 20,
                  color: fits ? c.success : c.warning,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    store.t(fits ? 'sport.fits' : 'sport.duringShift'),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: fits ? c.success : c.warning,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            action,
          ],
        ),
      ),
    );
  }
}

Future<void> startBooking(BuildContext context, SportSession s) async {
  final store = WorkerScope.read(context);
  final w = store.user;
  if (w == null) return;

  final full = store.freePlaces(s) <= 0;
  final fits = store.fitsShift(s);
  final altitude = w.camp == Camp.camp2700 && w.dayOfRotation(store.now) <= 3;

  final ok = await showBigSheet<bool>(
    context,
    builder: (ctx) {
      final c = ctx.colors;
      Widget row(String label, String value) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 90,
                  child: Text(
                    label,
                    style: TextStyle(fontSize: 17, color: c.textMuted),
                  ),
                ),
                Expanded(
                  child: Text(
                    value,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w500,
                      color: c.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            store.t(full ? 'confirm.askQueue' : 'confirm.ask', {
              'what': store.t('kind.${s.template.kind.name}'),
              'date': dayLabel(store, s.date).toLowerCase(),
              'time': Strings.hm(s.template.startMin),
            }),
            style: TextStyle(
              fontSize: 26,
              height: 1.2,
              fontWeight: FontWeight.w400,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            store.t('confirm.left', {'n': (store.weekLeft - 1).clamp(0, 4)}),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              color: c.accent,
            ),
          ),
          const SizedBox(height: 8),
          row(
            store.t('confirm.when'),
            '${dayLabel(store, s.date)}, ${sessionTime(s)}',
          ),
          row(
            store.t('confirm.where'),
            store.t('kind.${s.template.kind.name}'),
          ),
          row(
            store.t('confirm.places'),
            full
                ? '${store.t('sport.full')} · ${store.t('sport.queue', {'n': store.queueLength(s)})}'
                : store.t(
                    'sport.free',
                    {'n': store.freePlaces(s), 'c': s.capacity},
                  ),
          ),
          if (full) ...[
            const SizedBox(height: 8),
            Notice(
              icon: Icons.info_outline_rounded,
              color: c.accent,
              text: store.t('confirm.queueText'),
            ),
          ],
          if (!fits) ...[
            const SizedBox(height: 8),
            Notice(
              icon: Icons.work_outline_rounded,
              color: c.warning,
              text: store.t('confirm.shiftWarn'),
            ),
          ],
          if (altitude && s.template.kind == SportKind.gym) ...[
            const SizedBox(height: 8),
            Notice(
              icon: Icons.landscape_outlined,
              color: c.warning,
              text: store.t('confirm.alt'),
            ),
          ],
          const SizedBox(height: 20),
          BigButton(
            label: store.t(full ? 'confirm.yesQueue' : 'confirm.yesBook'),
            icon: Icons.check_rounded,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
          const SizedBox(height: 10),
          BigButton(
            label: store.t('confirm.no'),
            kind: BigButtonKind.secondary,
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
        ],
      );
    },
  );
  if (ok != true || store.user == null) return;

  final result = store.book(s);
  final text = switch (result) {
    BookResult.booked => store.t('res.booked'),
    BookResult.queued =>
      store.t('res.queued', {'n': store.bookingFor(s)?.position ?? 1}),
    BookResult.conflict => store.t('res.conflict'),
    BookResult.limit => store.t('res.limit'),
    BookResult.past => store.t('sport.past'),
  };
  store.emit(StoreEvent(text));
}

Future<void> confirmCancel(BuildContext context, SportSession s) async {
  final store = WorkerScope.read(context);
  if (store.user == null) return;
  final ok = await showBigSheet<bool>(
    context,
    builder: (ctx) {
      final c = ctx.colors;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            store.t('confirm.cancelTitle'),
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w500,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${store.t('kind.${s.template.kind.name}')} · ${dayLabel(store, s.date)}, ${sessionTime(s)}',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            store.t('confirm.cancelText'),
            style: TextStyle(fontSize: 17, color: c.textSecondary),
          ),
          const SizedBox(height: 20),
          BigButton(
            label: store.t('confirm.yesCancel'),
            kind: BigButtonKind.danger,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
          const SizedBox(height: 10),
          BigButton(
            label: store.t('confirm.keep'),
            kind: BigButtonKind.secondary,
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
        ],
      );
    },
  );
  if (ok != true || store.user == null) return;
  final undo = store.cancel(s);
  store.emit(StoreEvent(store.t('res.cancelled'), undo: undo));
}
