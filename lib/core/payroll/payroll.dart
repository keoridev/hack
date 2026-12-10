/// Demo payroll for one rotation. In production these numbers come from 1C:ZUP
/// (rates, accruals, deductions); the camp system only sends the timesheet:
/// how many shifts a person actually spent on site.
library;

/// Shift rate in som by position (demo values, not company data).
int shiftRateFor(String position) {
  final p = position.toLowerCase();
  bool has(List<String> w) => w.any(p.contains);
  if (has(['начальник'])) return 4200;
  if (has(['инженер', 'мастер'])) return 3500;
  if (has(['машинист', 'самосвал', 'бурильщик', 'взрывник'])) return 3000;
  if (has(['электр', 'слесар', 'токар', 'сварщ', 'оператор', 'аппаратчик'])) return 2500;
  if (has(['фельдшер', 'лаборант'])) return 2300;
  if (has(['охранник', 'горничная', 'кладовщик', 'сантехник', 'вахтовки'])) return 1800;
  return 2200;
}

class Payslip {
  const Payslip({
    required this.rate,
    required this.shifts,
    required this.totalShifts,
    required this.night,
    required this.highland,
    required this.base,
    required this.nightPay,
    required this.highlandPay,
    required this.rotationPay,
    required this.payDay,
    required this.vacationLeft,
  });

  /// Night shift +40 %, highland bonus 30 % in camp 2700 and 20 % in Pioneer,
  /// rotation allowance 500 som per shift. Social fund 10 %, income tax 10 %
  /// of what is left after it. All demo rules, configured in 1C in reality.
  factory Payslip.of({
    required String tabNo,
    required String position,
    required bool nightShift,
    required bool camp2700,
    required int shifts,
    required int totalShifts,
    required DateTime rotationEnd,
  }) {
    final rate = shiftRateFor(position);
    final base = rate * shifts;
    final highland = camp2700 ? 30 : 20;
    final payMonth = DateTime(rotationEnd.year, rotationEnd.month + 1, 10);
    final seed = int.tryParse(tabNo.replaceAll(RegExp(r'\D'), '')) ?? 0;
    return Payslip(
      rate: rate,
      shifts: shifts,
      totalShifts: totalShifts,
      night: nightShift,
      highland: highland,
      base: base,
      nightPay: nightShift ? (base * 0.4).round() : 0,
      highlandPay: (base * highland / 100).round(),
      rotationPay: 500 * shifts,
      payDay: payMonth,
      vacationLeft: 6 + seed % 23,
    );
  }

  final int rate;
  final int shifts;
  final int totalShifts;
  final bool night;
  final int highland;
  final int base;
  final int nightPay;
  final int highlandPay;
  final int rotationPay;
  final DateTime payDay;
  final int vacationLeft;

  int get gross => base + nightPay + highlandPay + rotationPay;
  int get socialFund => (gross * 0.10).round();
  int get incomeTax => ((gross - socialFund) * 0.10).round();
  int get net => gross - socialFund - incomeTax;

  /// Full rotation, if every remaining shift is worked.
  int get forecastNet => shifts == 0
      ? 0
      : (net * totalShifts / shifts).round();
}

/// 41380 → "41 380".
String som(int v) {
  final s = v.abs().toString();
  final b = StringBuffer(v < 0 ? '−' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(' ');
    b.write(s[i]);
  }
  return b.toString();
}
