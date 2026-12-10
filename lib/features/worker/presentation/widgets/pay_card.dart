import 'dart:async';

import 'package:app_base/core/payroll/payroll.dart';
import 'package:app_base/core/theme/app_colors.dart';
import 'package:app_base/features/worker/domain/models.dart';
import 'package:app_base/features/worker/l10n/strings.dart';
import 'package:app_base/features/worker/presentation/widgets/ui.dart';
import 'package:app_base/features/worker/state/worker_store.dart';
import 'package:flutter/material.dart';

/// Rotation pay on the home screen: one big number, details in a sheet.
class PayCard extends StatelessWidget {
  const PayCard({required this.worker, super.key});

  final Worker worker;

  Payslip _slip(WorkerStore store) {
    final w = worker;
    final onSite = w.status == StayStatus.onSite;
    final total = w.rotationDays;
    return Payslip.of(
      tabNo: w.tabNo,
      position: w.position,
      nightShift: w.shift == Shift.night,
      camp2700: w.camp == Camp.camp2700,
      shifts: onSite ? w.dayOfRotation(store.now).clamp(1, total) : total,
      totalShifts: total,
      rotationEnd: onSite ? w.shiftEnd : w.shiftStart.subtract(Duration(days: total)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final c = context.colors;
    final onSite = worker.status == StayStatus.onSite;
    final p = _slip(store);
    return Panel(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Caption(store.t(onSite ? 'pay.title' : 'pay.lastTitle')),
          const SizedBox(height: 10),
          Text(
            '${som(p.net)} ${store.t('pay.som')}',
            style: TextStyle(fontSize: 34, fontWeight: FontWeight.w600, color: c.textPrimary, height: 1.1),
          ),
          Text(
            store.t(onSite ? 'pay.net' : 'pay.netLast'),
            style: TextStyle(fontSize: 16, color: c.textMuted),
          ),
          if (onSite && p.shifts < p.totalShifts) ...[
            const SizedBox(height: 6),
            Text(
              store.t('pay.forecast', {'sum': som(p.forecastNet)}),
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: c.success),
            ),
          ],
          const SizedBox(height: 8),
          InfoRow(
            icon: Icons.payments_outlined,
            label: store.t('pay.rate'),
            value: store.t('pay.rateValue', {'sum': som(p.rate)}),
          ),
          InfoRow(
            icon: Icons.task_alt_outlined,
            label: store.t('pay.shifts'),
            value: store.t('pay.shiftsValue', {'n': p.shifts, 'total': p.totalShifts}),
          ),
          InfoRow(
            icon: Icons.event_available_outlined,
            label: store.t('pay.payDay'),
            value: Strings.dayMonth(store.lang, p.payDay),
          ),
          const SizedBox(height: 8),
          BigButton(
            label: store.t('pay.details'),
            icon: Icons.receipt_long_outlined,
            kind: BigButtonKind.secondary,
            onPressed: () => unawaited(_showSlip(context, p)),
          ),
        ],
      ),
    );
  }

  Future<void> _showSlip(BuildContext context, Payslip p) {
    final store = context.store;
    return showBigSheet<void>(
      context,
      builder: (ctx) {
        final c = ctx.colors;
        Widget line(String label, int sum, {bool minus = false, bool strong = false}) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(children: [
                Expanded(
                  child: Text(label,
                      style: TextStyle(
                          fontSize: strong ? 19 : 17,
                          fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
                          color: c.textPrimary)),
                ),
                Text(
                  '${minus ? '− ' : ''}${som(sum)} ${store.t('pay.som')}',
                  style: TextStyle(
                    fontSize: strong ? 19 : 17,
                    fontWeight: strong ? FontWeight.w600 : FontWeight.w500,
                    color: minus ? c.error : c.textPrimary,
                  ),
                ),
              ]),
            );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(store.t('pay.details'), style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: c.textPrimary)),
            const SizedBox(height: 4),
            Text(
              '${worker.fullName} · ${worker.position} · ${store.t('pay.shiftsValue', {'n': p.shifts, 'total': p.totalShifts})}',
              style: TextStyle(fontSize: 15, color: c.textMuted),
            ),
            const SizedBox(height: 14),
            line(store.t('pay.base'), p.base),
            if (p.night) line(store.t('pay.night'), p.nightPay),
            line(store.t('pay.highland', {'p': p.highland}), p.highlandPay),
            line(store.t('pay.rotation'), p.rotationPay),
            Divider(color: c.border),
            line(store.t('pay.gross'), p.gross, strong: true),
            line(store.t('pay.social'), p.socialFund, minus: true),
            line(store.t('pay.tax'), p.incomeTax, minus: true),
            Divider(color: c.border),
            line(store.t('pay.netRow'), p.net, strong: true),
            const SizedBox(height: 10),
            InfoRow(
              icon: Icons.beach_access_outlined,
              label: store.t('pay.vacation'),
              value: store.t('pay.vacationValue', {'n': p.vacationLeft}),
            ),
            const SizedBox(height: 6),
            Text(store.t('pay.source'), style: TextStyle(fontSize: 14, color: c.textMuted)),
          ],
        );
      },
    );
  }
}
