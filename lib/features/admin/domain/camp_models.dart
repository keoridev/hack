const String kPioneer = 'Пионерский лагерь';
const String kCamp2700 = 'Лагерь 2700';

String campShort(String camp) => camp == kCamp2700 ? '2700' : 'Пионерский';

class Room {
  Room({
    required this.id,
    required this.corpus,
    required this.camp,
    required this.floor,
    required this.places,
    required this.female,
    required this.repair,
  });

  final String id;
  final String corpus;
  final String camp;
  final int floor;
  final int places;
  final bool female;
  bool repair;

  String get short => id.substring(id.indexOf('-') + 1);
}

class Bed {
  const Bed({required this.id, required this.roomId, this.fixedTab, this.partnerTab});

  final String id;
  final String roomId;
  final String? fixedTab;
  final String? partnerTab;

  int get number => int.tryParse(id.substring(id.lastIndexOf('-') + 1)) ?? 1;
  bool isFixedFor(String tab) => fixedTab == tab || partnerTab == tab;
}

class Person {
  Person({
    required this.id,
    required this.name,
    required this.sex,
    required this.dept,
    required this.position,
    required this.category,
    required this.camp,
    required this.shift,
    this.group = '',
    this.partner,
    this.isNew = false,
    this.isGuest = false,
  });

  final String id;
  final String name;
  final String sex;
  final String dept;
  final String position;
  final String category;
  final String camp;
  final String shift;
  final String group;
  final String? partner;
  final bool isNew;
  final bool isGuest;

  bool get female => sex == 'Ж';
  bool get night => shift == 'Ночная';
}

enum StaySource { initial, ownBed, algorithm, manual, guest }

class Stay {
  Stay({
    required this.bedId,
    required this.personId,
    required this.from,
    required this.to,
    this.source = StaySource.initial,
    this.why = const [],
  });

  final String bedId;
  final String personId;
  final DateTime from;
  DateTime to;
  final StaySource source;
  final List<String> why;
}

class GuestBooking {
  const GuestBooking({
    required this.id,
    required this.name,
    required this.sex,
    required this.org,
    required this.purpose,
    required this.from,
    required this.to,
  });

  final String id;
  final String name;
  final String sex;
  final String org;
  final String purpose;
  final DateTime from;
  final DateTime to;
}

class RotationRow {
  const RotationRow({
    required this.line,
    required this.tab,
    required this.name,
    required this.sex,
    required this.dept,
    required this.position,
    required this.shift,
    required this.camp,
    required this.from,
    required this.to,
    required this.note,
    this.sheet = '',
  });

  final int line;

  /// Sheet the row came from («Заезд», «Выезд» or the only sheet).
  final String sheet;
  final String tab;
  final String name;
  final String sex;
  final String dept;
  final String position;
  final String shift;
  final String camp;
  final DateTime? from;
  final DateTime? to;
  final String note;

  bool get isNew => note.toLowerCase().contains('нов');

  RotationRow copyWith({
    String? tab,
    String? name,
    String? sex,
    String? dept,
    String? position,
    String? shift,
    String? camp,
    DateTime? from,
    DateTime? to,
    String? note,
  }) =>
      RotationRow(
        line: line,
        sheet: sheet,
        tab: tab ?? this.tab,
        name: name ?? this.name,
        sex: sex ?? this.sex,
        dept: dept ?? this.dept,
        position: position ?? this.position,
        shift: shift ?? this.shift,
        camp: camp ?? this.camp,
        from: from ?? this.from,
        to: to ?? this.to,
        note: note ?? this.note,
      );
}

/// A row that did not get into the lists because of a blocking error (empty or
/// repeated tab, wrong dates). Kept so the commandant can correct it in the app.
class HeldRow {
  const HeldRow(this.row, {required this.isOut});

  final RotationRow row;
  final bool isOut;
}

enum IssueLevel { block, warn }

/// Which check found the issue: the import screen shows one line per check.
enum IssueCode { columns, tab, fields, directory, interval, date, other }

class ImportIssue {
  const ImportIssue(this.level, this.sheet, this.line, this.text, {this.code = IssueCode.other, this.field});

  final String? field;

  final IssueCode code;
  final IssueLevel level;
  final String sheet;
  final int line;
  final String text;
}

class RotationList {
  RotationList({
    required this.fileName,
    required this.date,
    required this.arrivals,
    required this.departures,
    required this.columns,
    this.issues = const [],
    List<HeldRow>? held,
  }) : held = held ?? [];

  final String fileName;
  final DateTime date;
  final List<RotationRow> arrivals;
  final List<RotationRow> departures;

  final Map<String, String> columns;
  List<ImportIssue> issues;
  List<HeldRow> held;

  bool get blocked => issues.any((i) => i.level == IssueLevel.block);
  int get newcomers => arrivals.where((r) => r.isNew).length;
}

class Placement {
  const Placement({required this.person, required this.bedId, required this.why, this.requiresReview = false});

  final bool requiresReview;

  final Person person;
  final String bedId;
  final List<String> why;
}

class NoPlace {
  const NoPlace({required this.person, required this.corpus, required this.reason, required this.why, required this.options, this.requiresClarification = false});

  final bool requiresClarification;

  final Person person;
  final String corpus;

  /// One plain sentence: why there is no bed.
  final String reason;
  final List<String> why;
  final List<String> options;
}

class Departure {
  const Departure({required this.person, this.bedId});

  final Person person;
  final String? bedId;
}

class AllocationResult {
  AllocationResult({
    required this.date,
    required this.fileName,
    required this.returned,
    required this.placed,
    required this.noPlace,
    required this.departed,
    required this.stays,
    required this.newPeople,
  });

  final DateTime date;
  final String fileName;
  final List<Placement> returned;
  final List<Placement> placed;
  final List<NoPlace> noPlace;
  final List<Departure> departed;

  final Map<String, Stay> stays;
  final Map<String, Person> newPeople;
}

class LogEntry {
  const LogEntry(this.time, this.who, this.text, {this.reason});

  final DateTime time;
  final String who;
  final String text;
  final String? reason;
}
