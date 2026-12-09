import 'dart:math';

/// SharedPreferences key shared between Admin and Worker apps on the same device.
const String kActivationCodesKey = 'w.activation_codes';

/// One-time activation code with QR payload issued by the commandant.
/// Valid for 24 hours; the worker scans the QR or types the 6-char code,
/// sees their full name, and sets their own 4-digit PIN (never seen by admin).
class ActivationCode {
  const ActivationCode({
    required this.code,
    required this.tabNo,
    required this.fullName,
    required this.dept,
    required this.camp,
    required this.shift,
    required this.issuedAt,
    required this.expiresAt,
    this.used = false,
  });

  final String code;
  final String tabNo;
  final String fullName;
  final String dept;
  final String camp;
  final String shift;
  final DateTime issuedAt;
  final DateTime expiresAt;
  final bool used;

  static const _alphabet = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';

  /// Generates a human-friendly 6-char code formatted as `XXX-XXX`.
  static String generateShortCode([Random? rng]) {
    final r = rng ?? Random.secure();
    String part() => List.generate(3, (_) => _alphabet[r.nextInt(_alphabet.length)]).join();
    return '${part()}-${part()}';
  }

  static String normalizeCode(String raw) {
    final clean = raw.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (clean.length == 6) {
      return '${clean.substring(0, 3)}-${clean.substring(3)}';
    }
    return clean;
  }

  bool isExpiredAt(DateTime now) => now.isAfter(expiresAt);

  bool isValidAt(DateTime now) => !used && !isExpiredAt(now);

  ActivationCode copyWith({bool? used}) => ActivationCode(
        code: code,
        tabNo: tabNo,
        fullName: fullName,
        dept: dept,
        camp: camp,
        shift: shift,
        issuedAt: issuedAt,
        expiresAt: expiresAt,
        used: used ?? this.used,
      );

  /// Self-contained QR payload so even an offline phone can recognize the worker.
  String get qrPayload => Uri(
        scheme: 'jailoo',
        host: 'activate',
        queryParameters: {
          'c': code,
          't': tabNo,
          'n': fullName,
          'd': dept,
          'cmp': camp,
          'sh': shift,
          'exp': expiresAt.millisecondsSinceEpoch.toString(),
        },
      ).toString();

  /// Parses a scanned `jailoo://activate?...` URI into an [ActivationCode].
  static ActivationCode? tryParseQrPayload(String raw) {
    final trimmed = raw.trim();
    if (!trimmed.startsWith('jailoo://activate')) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return null;
    final code = uri.queryParameters['c'];
    final tab = uri.queryParameters['t'];
    final name = uri.queryParameters['n'];
    final expMs = int.tryParse(uri.queryParameters['exp'] ?? '');
    if (code == null || tab == null || name == null || expMs == null) return null;
    final expiresAt = DateTime.fromMillisecondsSinceEpoch(expMs);
    return ActivationCode(
      code: normalizeCode(code),
      tabNo: tab,
      fullName: name,
      dept: uri.queryParameters['d'] ?? '',
      camp: uri.queryParameters['cmp'] ?? '',
      shift: uri.queryParameters['sh'] ?? '',
      issuedAt: expiresAt.subtract(const Duration(hours: 24)),
      expiresAt: expiresAt,
    );
  }

  Map<String, Object> toJson() => {
        'code': code,
        'tabNo': tabNo,
        'fullName': fullName,
        'dept': dept,
        'camp': camp,
        'shift': shift,
        'issuedAt': issuedAt.toIso8601String(),
        'expiresAt': expiresAt.toIso8601String(),
        'used': used,
      };

  static ActivationCode fromJson(Map<String, dynamic> j) => ActivationCode(
        code: j['code'] as String,
        tabNo: j['tabNo'] as String,
        fullName: j['fullName'] as String,
        dept: (j['dept'] as String?) ?? '',
        camp: (j['camp'] as String?) ?? '',
        shift: (j['shift'] as String?) ?? '',
        issuedAt: DateTime.parse(j['issuedAt'] as String),
        expiresAt: DateTime.parse(j['expiresAt'] as String),
        used: j['used'] == true,
      );
}
