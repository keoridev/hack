enum Camp { pioneer, camp2700 }

enum Shift { day, night }

/// Where the worker is right now relative to their rotation.
enum StayStatus { onSite, home, upcoming }

/// Who assigned the bed: a fixed bed shared with the shift partner,
/// or the allocation algorithm (new employees).
enum Assignment { fixed, algorithm }

enum SportKind { gym, football, volleyball }

class Worker {
  const Worker({
    required this.tabNo,
    required this.fullName,
    required this.isFemale,
    required this.department,
    required this.position,
    required this.camp,
    required this.shift,
    required this.corpus,
    required this.room,
    required this.bed,
    required this.floor,
    required this.partnerName,
    required this.shiftStart,
    required this.shiftEnd,
    required this.status,
    required this.assignedBy,
  });

  final String tabNo;
  final String fullName;
  final bool isFemale;
  final String department;
  final String position;
  final Camp camp;
  final Shift shift;
  final String corpus;
  final String room;
  final int bed;
  final int floor;
  final String partnerName;
  final DateTime shiftStart;
  final DateTime shiftEnd;
  final StayStatus status;
  final Assignment assignedBy;

  String get firstName {
    final parts = fullName.split(' ');
    return parts.length > 1 ? parts[1] : fullName;
  }

  String get initials {
    final parts = fullName.split(' ').where((p) => p.isNotEmpty).toList();
    return parts.take(2).map((p) => p[0]).join();
  }

  int get rotationDays => shiftEnd.difference(shiftStart).inDays;

  /// 1-based day of the rotation for [now]; 0 when the rotation has not started.
  int dayOfRotation(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    if (today.isBefore(shiftStart)) return 0;
    return today.difference(shiftStart).inDays + 1;
  }

  /// Working hours as minute ranges within a calendar day.
  /// Day shift 08:00–20:00, night shift 20:00–08:00 (crosses midnight).
  List<(int, int)> get workRanges => shift == Shift.day
      ? const [(8 * 60, 20 * 60)]
      : const [(0, 8 * 60), (20 * 60, 24 * 60)];

  bool overlapsWork(int startMin, int endMin) {
    for (final (a, b) in workRanges) {
      if (startMin < b && endMin > a) return true;
    }
    return false;
  }
}

class SportSlotTemplate {
  const SportSlotTemplate({
    required this.weekday,
    required this.startMin,
    required this.endMin,
    required this.kind,
    required this.camp,
    required this.capacity,
    required this.instructor,
  });

  final int weekday; // 1 = Monday
  final int startMin;
  final int endMin;
  final SportKind kind;
  final Camp camp;
  final int capacity;
  final String instructor;
}

/// A concrete session on a date, generated from a weekly template.
class SportSession {
  SportSession({
    required this.template,
    required this.date,
    required this.othersBooked,
    required this.othersWaiting,
  });

  final SportSlotTemplate template;
  final DateTime date;

  /// Bookings by other people (mock), excluding the current user.
  int othersBooked;
  int othersWaiting;

  String get id =>
      '${template.camp.name}-${template.kind.name}-${date.year}${date.month}${date.day}-${template.startMin}';

  int get capacity => template.capacity;

  DateTime get start => date.add(Duration(minutes: template.startMin));

  DateTime get end => date.add(Duration(minutes: template.endMin));
}

enum BookingStatus { booked, waitlist }

class Booking {
  Booking({required this.session, required this.status, this.position = 0});

  final SportSession session;
  BookingStatus status;

  /// Place in the waitlist (1-based) when [status] is waitlist.
  int position;
}
