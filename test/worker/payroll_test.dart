import 'package:app_base/core/payroll/payroll.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Payslip slip({bool night = false, bool c2700 = false, int shifts = 10}) => Payslip.of(
        tabNo: '1116',
        position: 'Машинист мельницы',
        nightShift: night,
        camp2700: c2700,
        shifts: shifts,
        totalShifts: 15,
        rotationEnd: DateTime(2026, 12, 23),
      );

  test('day shift in Pioneer: rate, bonuses, deductions add up', () {
    final p = slip();
    expect(p.rate, 3000);
    expect(p.base, 30000);
    expect(p.nightPay, 0);
    expect(p.highlandPay, 6000);
    expect(p.rotationPay, 5000);
    expect(p.gross, 41000);
    expect(p.socialFund, 4100);
    expect(p.incomeTax, 3690);
    expect(p.net, 41000 - 4100 - 3690);
    expect(p.payDay, DateTime(2027, 1, 10));
  });

  test('night shift in camp 2700 pays more', () {
    expect(slip(night: true, c2700: true).net, greaterThan(slip().net));
  });

  test('forecast scales to the full rotation', () {
    expect(slip(shifts: 5).forecastNet, closeTo(slip(shifts: 15).net, 3));
  });

  test('money format groups thousands', () {
    expect(som(41380), '41 380');
    expect(som(950), '950');
  });
}
