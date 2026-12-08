import 'package:intl/intl.dart';

/// Common formatting helpers for dates, durations, and compact numbers.
abstract final class Formatters {
  static final DateFormat _shortDate = DateFormat('MMM d, HH:mm');
  static final NumberFormat _compact = NumberFormat.compact();

  static String shortDate(DateTime dateTime) => _shortDate.format(dateTime);

  static String compactNumber(num value) => _compact.format(value);

  static String relativeTime(DateTime dateTime) {
    final diff = DateTime.now().difference(dateTime);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return _shortDate.format(dateTime);
  }
}
