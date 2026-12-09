import 'package:app_base/core/theme/app_colors.dart';
import 'package:app_base/core/widgets/aa_brand_widgets.dart';
import 'package:app_base/features/worker/domain/models.dart';
import 'package:app_base/features/worker/l10n/strings.dart';
import 'package:app_base/features/worker/presentation/widgets/ui.dart';
import 'package:app_base/features/worker/presentation/widgets/worker_widgets.dart';
import 'package:app_base/features/worker/state/worker_store.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final c = context.colors;
    final w = store.user!;
    final day = w.dayOfRotation(store.now);
    final next = store.nextBooking;
    final queued = store.myBookings.where((b) => b.status == BookingStatus.waitlist).toList();

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            Row(
              children: [
                const AaLogoMark(size: 26),
                const SizedBox(width: 8),
                Text(store.t('app'),
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c.textPrimary)),
                const Spacer(),
                Icon(Icons.wifi_rounded, size: 20, color: c.success),
              ],
            ),
            const SizedBox(height: 24),
            PageTitle('${store.t('home.hello')} ${w.firstName}!'),
            Text(
              '${_cap(Strings.weekdayFull(store.lang, store.today))}, ${Strings.dayMonth(store.lang, store.today)}',
              style: TextStyle(fontSize: 17, color: c.textMuted),
            ),
            const SizedBox(height: 20),
            if (w.status == StayStatus.home) ...[
              Notice(
                icon: Icons.home_outlined,
                color: c.success,
                title: store.t('home.statusHome'),
                text: store.t('home.statusHomeText',
                    {'start': Strings.short(w.shiftStart), 'end': Strings.short(w.shiftEnd)}),
              ),
              const SizedBox(height: kGap),
            ],
            if (w.status == StayStatus.upcoming) ...[
              Notice(
                icon: Icons.directions_bus_outlined,
                color: c.accent,
                title: store.t('home.statusUpcoming'),
                text: store.t('home.statusUpcomingText', {'date': Strings.dayMonth(store.lang, w.shiftStart)}),
              ),
              const SizedBox(height: kGap),
            ],
            if (w.camp == Camp.camp2700 && w.status == StayStatus.onSite && day >= 1 && day <= 3) ...[
              Notice(
                icon: Icons.landscape_outlined,
                color: c.warning,
                title: store.t('home.alt.title', {'d': day}),
                text: store.t('home.alt.text'),
              ),
              const SizedBox(height: kGap),
            ],
            RoomPass(worker: w),
            const SizedBox(height: kGap),
            Panel(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  InfoRow(
                    icon: w.shift == Shift.day ? Icons.wb_sunny_outlined : Icons.nightlight_outlined,
                    label: store.t('home.shift'),
                    value: store.t(w.shift == Shift.day ? 'shift.day' : 'shift.night'),
                  ),
                  InfoRow(
                    icon: Icons.event_outlined,
                    label: store.t('home.rotation'),
                    value: '${Strings.short(w.shiftStart)} – ${Strings.short(w.shiftEnd)}'
                        '${w.status == StayStatus.onSite ? ' · ${store.t('home.dayOf', {'d': day, 'n': w.rotationDays})}' : ''}',
                  ),
                  if (w.status == StayStatus.onSite)
                    Padding(
                      padding: const EdgeInsets.only(left: 58, bottom: 6),
                      child: LoadBar(value: day / w.rotationDays, full: false),
                    ),
                  InfoRow(
                    icon: Icons.people_alt_outlined,
                    label: store.t('home.partner'),
                    value: w.partnerName.isEmpty
                        ? store.t('home.noPartner')
                        : '${w.partnerName} — ${w.status == StayStatus.onSite ? store.t('home.partnerHome', {'date': Strings.short(w.shiftEnd)}) : store.t('home.partnerOnSite', {'date': Strings.short(w.shiftStart)})}',
                  ),
                ],
              ),
            ),
            const SizedBox(height: kGap),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Caption(store.t('home.nextWorkout')),
                  const SizedBox(height: 12),
                  if (next != null) ...[
                    Row(
                      children: [
                        Icon(kindIcon(next.session.template.kind), size: 30, color: c.accent),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(store.t('kind.${next.session.template.kind.name}'),
                                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: c.textPrimary)),
                              Text('${dayLabel(store, next.session.date)} · ${sessionTime(next.session)}',
                                  style: TextStyle(fontSize: 17, color: c.textSecondary)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    BigButton(
                      label: store.t('home.showQr'),
                      icon: Icons.qr_code_2_rounded,
                      onPressed: () => showQrSheet(context, next),
                    ),
                  ] else ...[
                    Text(store.t('home.noWorkout'), style: TextStyle(fontSize: 17, color: c.textSecondary)),
                    const SizedBox(height: 16),
                    BigButton(
                      label: store.t('home.bookGym'),
                      icon: Icons.fitness_center_rounded,
                      onPressed: () => context.go('/sport'),
                    ),
                  ],
                  for (final q in queued) ...[
                    const SizedBox(height: 12),
                    Text(
                      '${store.t('kind.${q.session.template.kind.name}')} ${sessionTime(q.session)} — ${store.t('home.waitlist', {'n': q.position})}',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: c.warning),
                    ),
                  ],
                ],
              ),
            ),
            if (next != null) ...[
              const SizedBox(height: 12),
              BigButton(
                label: store.t('home.bookGym'),
                icon: Icons.add_rounded,
                kind: BigButtonKind.secondary,
                onPressed: () => context.go('/sport'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}
