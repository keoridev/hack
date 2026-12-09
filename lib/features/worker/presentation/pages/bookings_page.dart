import 'package:app_base/core/theme/app_colors.dart';
import 'package:app_base/features/worker/domain/models.dart';
import 'package:app_base/features/worker/presentation/pages/sport_page.dart';
import 'package:app_base/features/worker/presentation/widgets/ui.dart';
import 'package:app_base/features/worker/presentation/widgets/worker_widgets.dart';
import 'package:app_base/features/worker/state/worker_store.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

class BookingsPage extends StatelessWidget {
  const BookingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final c = context.colors;
    final list = store.myBookings;
    final next = store.nextBooking;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          children: [
            PageTitle(store.t('book.title')),
            const SizedBox(height: 16),
            if (list.isEmpty)
              Panel(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(Icons.event_available_outlined, size: 56, color: c.textMuted),
                    const SizedBox(height: 12),
                    Text(store.t('book.empty'),
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: c.textPrimary)),
                    const SizedBox(height: 6),
                    Text(store.t('book.emptyText'),
                        textAlign: TextAlign.center, style: TextStyle(fontSize: 17, color: c.textSecondary)),
                    const SizedBox(height: 20),
                    BigButton(
                      label: store.t('book.choose'),
                      icon: Icons.fitness_center_rounded,
                      onPressed: () => context.go('/sport'),
                    ),
                  ],
                ),
              )
            else ...[
              if (next != null) ...[
                _QrTicket(booking: next),
                const SizedBox(height: 20),
              ],
              Caption(store.t('book.upcoming')),
              const SizedBox(height: 10),
              for (final b in list)
                Padding(padding: const EdgeInsets.only(bottom: 12), child: _BookingTile(booking: b)),
            ],
            const SizedBox(height: 8),
            Text(store.t('book.rules'), style: TextStyle(fontSize: 15, height: 1.45, color: c.textMuted)),
          ],
        ),
      ),
    );
  }
}

/// The nearest booking as a large ticket with the QR code shown right away.
class _QrTicket extends StatelessWidget {
  const _QrTicket({required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final s = booking.session;
    return Container(
      decoration: BoxDecoration(color: kInk, borderRadius: BorderRadius.circular(kRadius)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(height: 5, color: context.colors.accent),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(store.t('home.nextWorkout').toUpperCase(),
                          style: const TextStyle(
                              fontSize: 13, letterSpacing: 1, fontWeight: FontWeight.w700, color: Color(0xB3FFFFFF))),
                      const SizedBox(height: 10),
                      Text(store.t('kind.${s.template.kind.name}'),
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: Colors.white)),
                      const SizedBox(height: 2),
                      Text(dayLabel(store, s.date),
                          style: const TextStyle(fontSize: 18, color: Color(0xDDFFFFFF))),
                      Text(sessionTime(s),
                          style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              fontFeatures: [FontFeature.tabularFigures()])),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () => showQrSheet(context, booking),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                    child: QrImageView(
                      data: 'ZHAILOO|${store.user?.tabNo}|${s.id}',
                      size: 112,
                      padding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Text(store.t('book.qr'), style: const TextStyle(fontSize: 15, color: Color(0xB3FFFFFF))),
          ),
        ],
      ),
    );
  }
}

class _BookingTile extends StatelessWidget {
  const _BookingTile({required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final c = context.colors;
    final s = booking.session;
    final queued = booking.status == BookingStatus.waitlist;
    return Panel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: c.surfaceElevated, borderRadius: BorderRadius.circular(14)),
                child: Icon(kindIcon(s.template.kind), size: 28, color: c.accent),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(store.t('kind.${s.template.kind.name}'),
                        style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
                    Text('${dayLabel(store, s.date)} · ${sessionTime(s)}',
                        style: TextStyle(fontSize: 17, color: c.textSecondary)),
                    const SizedBox(height: 2),
                    Text(
                      queued ? store.t('sport.inQueue', {'n': booking.position}) : store.t('sport.booked'),
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700, color: queued ? c.warning : c.success),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              if (!queued) ...[
                Expanded(
                  child: BigButton(
                    label: 'QR',
                    icon: Icons.qr_code_2_rounded,
                    kind: BigButtonKind.secondary,
                    onPressed: () => showQrSheet(context, booking),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: BigButton(
                  label: store.t(queued ? 'sport.leaveQueue' : 'sport.cancel'),
                  kind: BigButtonKind.danger,
                  onPressed: () => confirmCancel(context, s),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
