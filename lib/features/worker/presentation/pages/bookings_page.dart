import 'dart:async';

import 'package:app_base/core/theme/app_colors.dart';
import 'package:app_base/features/worker/domain/models.dart';
import 'package:app_base/features/worker/presentation/pages/sport_page.dart';
import 'package:app_base/features/worker/presentation/widgets/ui.dart';
import 'package:app_base/features/worker/presentation/widgets/worker_widgets.dart';
import 'package:app_base/features/worker/state/worker_store.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class BookingsPage extends StatelessWidget {
  const BookingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    if (store.user == null) return const Scaffold(body: SizedBox.shrink());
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
                    Icon(
                      Icons.event_available_outlined,
                      size: 56,
                      color: c.textMuted,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      store.t('book.empty'),
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w500,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      store.t('book.emptyText'),
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 17, color: c.textSecondary),
                    ),
                    const SizedBox(height: 20),
                    BigButton(
                      label: store.t('book.choose'),
                      icon: Icons.fitness_center_outlined,
                      onPressed: () => context.go('/sport'),
                    ),
                  ],
                ),
              )
            else ...[
              if (next != null) ...[
                PassCard(
                  booking: next,
                  onCancel: () => unawaited(
                    confirmCancel(context, next.session),
                  ),
                ),
                const SizedBox(height: 20),
              ],
              Caption(store.t('book.upcoming')),
              const SizedBox(height: 10),
              for (final b in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _BookingTile(booking: b),
                ),
            ],
            const SizedBox(height: 8),
            Text(
              store.t('book.rules'),
              style: TextStyle(
                fontSize: 15,
                height: 1.45,
                color: c.textMuted,
              ),
            ),
          ],
        ),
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
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      store.t('kind.${s.template.kind.name}'),
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w500,
                        color: c.textPrimary,
                      ),
                    ),
                    Text(
                      '${dayLabel(store, s.date)} · ${sessionTime(s)}',
                      style: TextStyle(fontSize: 17, color: c.textSecondary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      queued
                          ? store.t('sport.inQueue', {'n': booking.position})
                          : store.t('sport.booked'),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: queued ? c.warning : c.success,
                      ),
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
                    icon: Icons.qr_code_2_outlined,
                    kind: BigButtonKind.secondary,
                    onPressed: () => unawaited(showQrSheet(context, booking)),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: BigButton(
                  label: store.t(queued ? 'sport.leaveQueue' : 'sport.cancel'),
                  kind: BigButtonKind.danger,
                  onPressed: () => unawaited(confirmCancel(context, s)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
