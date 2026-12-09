import 'dart:async';

import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/core/theme/app_colors.dart';
import 'package:app_base/features/worker/domain/models.dart';
import 'package:app_base/features/worker/l10n/strings.dart';
import 'package:app_base/features/worker/presentation/widgets/ui.dart';
import 'package:app_base/features/worker/state/worker_store.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

IconData kindIcon(SportKind k) => switch (k) {
      SportKind.gym => Icons.fitness_center_outlined,
      SportKind.football => Icons.sports_soccer_outlined,
      SportKind.volleyball => Icons.sports_volleyball_outlined,
    };

String sessionTime(SportSession s) =>
    '${Strings.hm(s.template.startMin)}–${Strings.hm(s.template.endMin)}';

String dayLabel(WorkerStore store, DateTime day) {
  final diff = day.difference(store.today).inDays;
  if (diff == 0) return store.t('sport.today');
  if (diff == 1) return store.t('sport.tomorrow');
  return '${Strings.weekdayShort(store.lang, day)}, ${Strings.dayMonth(store.lang, day)}';
}

class RoomPass extends StatelessWidget {
  const RoomPass({required this.worker, super.key});

  final Worker worker;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final accent = context.colors.accent;
    Widget cell(String label, String value) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 14, color: AA.lightGray),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, style: AA.number(48, color: Colors.white)),
              ),
            ],
          ),
        );
    Widget divider() => Container(
          width: 1,
          height: 56,
          margin: const EdgeInsets.symmetric(horizontal: 14),
          color: kInkLine,
        );

    return Container(
      decoration: BoxDecoration(
        color: kInk,
        borderRadius: BorderRadius.circular(kRadius),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        store.t('home.myRoom').toUpperCase(),
                        style: AA.label().copyWith(fontSize: 13),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Container(height: 1, color: kInkLine)),
                    const Padding(
                      padding: EdgeInsets.only(left: 8),
                      child: CrossMark(size: 12, color: AA.lightGray),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    cell(store.t('home.corpus'), worker.corpus),
                    divider(),
                    cell(store.t('home.room'), worker.room),
                    divider(),
                    cell(store.t('home.bed'), '${worker.bed}'),
                  ],
                ),
                const SizedBox(height: 16),
                Container(height: 1, color: kInkLine),
                const SizedBox(height: 14),
                Text(
                  '${store.t('camp.${worker.camp.name}')} · ${worker.floor} ${store.t('home.floor')}',
                  style: const TextStyle(fontSize: 17, color: Colors.white),
                ),
                if (worker.assignedBy == Assignment.algorithm) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.auto_awesome_outlined,
                        size: 18,
                        color: accent,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          store.t('home.assignedAlgo'),
                          style: const TextStyle(
                            fontSize: 14,
                            color: Color(0xB3FFFFFF),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class NoticeBanner extends StatelessWidget {
  const NoticeBanner({required this.notice, super.key});

  final HomeNotice notice;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final c = context.colors;
    final color = notice.kind == NoticeKind.success ? c.success : c.accent;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 6, 16),
      decoration: BoxDecoration(
        color: c.background,
        borderRadius: BorderRadius.circular(AA.rInput),
        border: Border.all(color: color, width: 2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            notice.kind == NoticeKind.success
                ? Icons.check_circle_outline_rounded
                : Icons.swap_horiz_rounded,
            color: color,
            size: 28,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  store.t(notice.titleKey),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                    color: color,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  store.t(notice.textKey, notice.args),
                  style: TextStyle(
                    fontSize: 17,
                    height: 1.4,
                    color: c.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: store.t('notice.close'),
            onPressed: () => store.dismissNotice(notice),
            iconSize: 26,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: Icon(Icons.close_rounded, color: c.textMuted),
          ),
        ],
      ),
    );
  }
}

class PassCard extends StatelessWidget {
  const PassCard({required this.booking, required this.onCancel, super.key});

  final Booking booking;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final w = store.user;
    if (w == null) return const SizedBox.shrink();
    final s = booking.session;
    return Container(
      decoration: BoxDecoration(
        color: kInk,
        borderRadius: BorderRadius.circular(kRadius),
      ),
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Flexible(
                flex: 4,
                child: Text(
                  store.t('pass.title').toUpperCase(),
                  style: AA.label().copyWith(fontSize: 13),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: Container(height: 1, color: kInkLine)),
              const Padding(
                padding: EdgeInsets.only(left: 8),
                child: CrossMark(size: 12, color: AA.lightGray),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            store.t('kind.${s.template.kind.name}'),
            style: const TextStyle(
              fontSize: 26,
              height: 1.15,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${dayLabel(store, s.date)} · ${sessionTime(s)}',
            style: AA.number(22, color: Colors.white).copyWith(height: 1.25),
          ),
          const SizedBox(height: 4),
          Text(
            store.t('pass.place', {
              'kind': store.t('kind.${s.template.kind.name}'),
              'camp': store.t('camp.${w.camp.name}'),
            }),
            style: const TextStyle(
              fontSize: 16,
              height: 1.35,
              color: AA.lightGray,
            ),
          ),
          const SizedBox(height: 18),
          Center(
            child: GestureDetector(
              onTap: () => unawaited(showQrSheet(context, booking)),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: RepaintBoundary(
                  child: QrImageView(
                    data: 'ZHAILOO|${w.tabNo}|${s.id}',
                    size: 196,
                    padding: EdgeInsets.zero,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '№ ${w.tabNo}',
                style: AA.number(44, color: Colors.white),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            w.fullName,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, color: Colors.white),
          ),
          const SizedBox(height: 4),
          Text(
            store.t('book.qr'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15,
              height: 1.35,
              color: AA.lightGray,
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: AA.control + 4,
            child: OutlinedButton.icon(
              onPressed: onCancel,
              icon: const Icon(Icons.close_rounded, size: 22),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Color(0x66FFFFFF), width: 1.2),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AA.rButton),
                ),
                textStyle: const TextStyle(
                  fontFamily: AA.font,
                  fontSize: 17,
                  fontWeight: FontWeight.w500,
                ),
              ),
              label: Text(
                store.t('pass.cancel'),
                maxLines: 2,
                textAlign: TextAlign.center,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            store.t('pass.cancelRule'),
            style: const TextStyle(
              fontSize: 14,
              height: 1.4,
              color: AA.lightGray,
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showQrSheet(BuildContext context, Booking booking) {
  final store = WorkerScope.read(context);
  if (store.user == null) return Future.value();
  final s = booking.session;
  return showBigSheet<void>(
    context,
    builder: (ctx) {
      final c = ctx.colors;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            store.t('kind.${s.template.kind.name}'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w400,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${dayLabel(store, s.date)} · ${sessionTime(s)}',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, color: c.textSecondary),
          ),
          const SizedBox(height: 20),
          Center(
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: QrImageView(
                data: 'ZHAILOO|${store.user?.tabNo ?? ''}|${s.id}',
                size: 240,
                backgroundColor: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            '${store.user?.fullName ?? ''} · ${store.t('prof.tab')} ${store.user?.tabNo ?? ''}',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w500,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            store.t('book.qr'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: c.textMuted),
          ),
          const SizedBox(height: 20),
          BigButton(
            label: 'OK',
            kind: BigButtonKind.dark,
            onPressed: () => Navigator.of(ctx).pop(),
          ),
        ],
      );
    },
  );
}
