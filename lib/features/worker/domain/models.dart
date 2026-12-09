enum Camp { pioneer, camp2700 }

enum Shift { day, night }

enum StayStatus { onSite, home, upcoming }

enum Assignment { fixed, algorithm }

enum SportKind { gym, football, volleyball }

String normalizePhoneDigits(String raw) {
  var d = raw.replaceAll(RegExp(r'\D'), '');
  if (d.length == 12 && d.startsWith('996')) {
    d = d.substring(3);
  } else if (d.length == 10 && d.startsWith('0')) {
    d = d.substring(1);
  }
  if (d.length > 9) {
    d = d.substring(d.length - 9);
  }
  return d;
}

String formatKgPhone(String raw) {
  final d = normalizePhoneDigits(raw);
  if (d.isEmpty) return '';
  final p1 = d.substring(0, d.length.clamp(0, 3));
  final p2 = d.length > 3 ? d.substring(3, d.length.clamp(3, 5)) : '';
  final p3 = d.length > 5 ? d.substring(5, d.length.clamp(5, 7)) : '';
  final p4 = d.length > 7 ? d.substring(7, d.length.clamp(7, 9)) : '';
  final buf = StringBuffer('+996 ($p1)');
  if (p2.isNotEmpty) buf.write(' $p2');
  if (p3.isNotEmpty) buf.write('-$p3');
  if (p4.isNotEmpty) buf.write('-$p4');
  return buf.toString();
}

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
    this.phone = '',
  });

  factory Worker.fromJson(Map<String, dynamic> j) => Worker(
        tabNo: j['tabNo'] as String,
        fullName: j['fullName'] as String,
        isFemale: j['isFemale'] == true,
        department: j['department'] as String? ?? 'Участок',
        position: j['position'] as String? ?? 'Сотрудник',
        camp: (j['camp'] as String?) == Camp.camp2700.name
            ? Camp.camp2700
            : Camp.pioneer,
        shift: (j['shift'] as String?) == Shift.night.name
            ? Shift.night
            : Shift.day,
        corpus: j['corpus'] as String? ?? 'П2',
        room: j['room'] as String? ?? '104',
        bed: (j['bed'] as num?)?.toInt() ?? 1,
        floor: (j['floor'] as num?)?.toInt() ?? 1,
        partnerName: j['partnerName'] as String? ?? '',
        shiftStart: DateTime.parse(j['shiftStart'] as String),
        shiftEnd: DateTime.parse(j['shiftEnd'] as String),
        status: StayStatus.values.firstWhere(
          (e) => e.name == j['status'],
          orElse: () => StayStatus.onSite,
        ),
        assignedBy: Assignment.values.firstWhere(
          (e) => e.name == j['assignedBy'],
          orElse: () => Assignment.algorithm,
        ),
        phone: j['phone'] as String? ?? '',
      );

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
  final String phone;

  Worker copyWith({String? phone}) => Worker(
        tabNo: tabNo,
        fullName: fullName,
        isFemale: isFemale,
        department: department,
        position: position,
        camp: camp,
        shift: shift,
        corpus: corpus,
        room: room,
        bed: bed,
        floor: floor,
        partnerName: partnerName,
        shiftStart: shiftStart,
        shiftEnd: shiftEnd,
        status: status,
        assignedBy: assignedBy,
        phone: phone ?? this.phone,
      );

  Map<String, Object> toJson() => {
        'tabNo': tabNo,
        'fullName': fullName,
        'isFemale': isFemale,
        'department': department,
        'position': position,
        'camp': camp.name,
        'shift': shift.name,
        'corpus': corpus,
        'room': room,
        'bed': bed,
        'floor': floor,
        'partnerName': partnerName,
        'shiftStart': shiftStart.toIso8601String(),
        'shiftEnd': shiftEnd.toIso8601String(),
        'status': status.name,
        'assignedBy': assignedBy.name,
        'phone': phone,
      };

  String get formattedPhone => formatKgPhone(phone);

  String get firstName {
    final parts =
        fullName.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    return parts.length > 1 ? parts[1] : fullName;
  }

  String get initials {
    final parts =
        fullName.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  int get rotationDays => shiftEnd.difference(shiftStart).inDays;

  int dayOfRotation(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    if (today.isBefore(shiftStart)) return 0;
    return today.difference(shiftStart).inDays + 1;
  }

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

  final int weekday;
  final int startMin;
  final int endMin;
  final SportKind kind;
  final Camp camp;
  final int capacity;
  final String instructor;
}

class SportSession {
  SportSession({
    required this.template,
    required this.date,
    required this.othersBooked,
    required this.othersWaiting,
  });

  final SportSlotTemplate template;
  final DateTime date;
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
  int position;
}
