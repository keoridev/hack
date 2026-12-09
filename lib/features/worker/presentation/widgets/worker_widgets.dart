import 'package:app_base/core/theme/app_colors.dart';
import 'package:app_base/features/worker/domain/models.dart';
import 'package:app_base/features/worker/l10n/strings.dart';
import 'package:app_base/features/worker/presentation/widgets/ui.dart';
import 'package:app_base/features/worker/state/worker_store.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

IconData kindIcon(SportKind k) => switch (k) {
      SportKind.gym => Icons.fitness_center_rounded,
      SportKind.football => Icons.sports_soccer_rounded,
      SportKind.volleyball => Icons.sports_volleyball_rounded,
    };

String sessionTime(SportSession s) =>
    '${Strings.hm(s.template.startMin)}–${Strings.hm(s.template.endMin)}';

/// «Сегодня», «Завтра» or «Пт, 11 декабря».
String dayLabel(WorkerStore store, DateTime day) {
  final diff = day.difference(store.today).inDays;
  if (diff == 0) return store.t('sport.today');
  if (diff == 1) return store.t('sport.tomorrow');
  return '${Strings.weekdayShort(store.lang, day)}, ${Strings.dayMonth(store.lang, day)}';
}

/// The room card styled like a pass: corpus · room · bed in large figures.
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
              Text(label,
                  style: const TextStyle(fontSize: 14, color: Color(0xB3FFFFFF), fontWeight: FontWeight.w500)),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value,
                    style: const TextStyle(
                        fontSize: 40,
                        height: 1.05,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        fontFeatures: [FontFeature.tabularFigures()])),
              ),
            ],
          ),
        );
    Widget divider() => Container(
        width: 1, height: 56, margin: const EdgeInsets.symmetric(horizontal: 14), color: kInkLine);

    return Container(
      decoration: BoxDecoration(
        color: kInk,
        borderRadius: BorderRadius.circular(kRadius),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(height: 5, color: accent),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.bed_outlined, size: 22, color: accent),
                    const SizedBox(width: 8),
                    Text(store.t('home.myRoom').toUpperCase(),
                        style: const TextStyle(
                            fontSize: 13, letterSpacing: 1.0, fontWeight: FontWeight.w700, color: Color(0xB3FFFFFF))),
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
                  style: const TextStyle(fontSize: 17, color: Colors.white, fontWeight: FontWeight.w500),
                ),
                if (worker.assignedBy == Assignment.algorithm) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.auto_awesome_rounded, size: 18, color: accent),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(store.t('home.assignedAlgo'),
                            style: const TextStyle(fontSize: 14, color: Color(0xB3FFFFFF))),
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

/// QR code to show the instructor at the entrance.
Future<void> showQrSheet(BuildContext context, Booking booking) {
  final store = WorkerScope.read(context);
  final s = booking.session;
  return showBigSheet<void>(
    context,
    builder: (ctx) {
      final c = ctx.colors;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(store.t('kind.${s.template.kind.name}'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: c.textPrimary)),
          const SizedBox(height: 4),
          Text('${dayLabel(store, s.date)} · ${sessionTime(s)}',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 18, color: c.textSecondary)),
          const SizedBox(height: 20),
          Center(
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
              child: QrImageView(
                data: 'ZHAILOO|${store.user?.tabNo}|${s.id}',
                size: 240,
                backgroundColor: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('${store.user?.fullName} · ${store.t('prof.tab')} ${store.user?.tabNo}',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: c.textPrimary)),
          const SizedBox(height: 4),
          Text(store.t('book.qr'), textAlign: TextAlign.center, style: TextStyle(fontSize: 16, color: c.textMuted)),
          const SizedBox(height: 20),
          BigButton(
            label: 'OK',
            kind: BigButtonKind.secondary,
            onPressed: () => Navigator.of(ctx).pop(),
          ),
        ],
      );
    },
  );
}
