/// A problem in a room, sent by a worker from the phone to the commandant.
enum ReportCategory { water, power, heat, furniture, cleaning, noise, other }

enum ReportStatus { sent, accepted, inWork, done }

class Report {
  const Report({
    required this.id,
    required this.tab,
    required this.name,
    required this.place,
    required this.category,
    required this.text,
    required this.createdAt,
    this.status = ReportStatus.sent,
    this.media = const [],
    this.hasAudio = false,
    this.audioSeconds = 0,
    this.answer = '',
  });

  factory Report.fromJson(Map<String, dynamic> j) => Report(
    id: j['id'] as String,
    tab: j['tab'] as String? ?? '',
    name: j['name'] as String? ?? '',
    place: j['place'] as String? ?? '',
    category: ReportCategory.values.firstWhere((c) => c.name == j['category'], orElse: () => ReportCategory.other),
    text: j['text'] as String? ?? '',
    createdAt: (DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now()).toLocal(),
    status: ReportStatus.values.firstWhere((s) => s.name == j['status'], orElse: () => ReportStatus.sent),
    media: _media(j['media']),
    hasAudio: j['hasAudio'] == true,
    audioSeconds: (j['audioSeconds'] as num?)?.toInt() ?? 0,
    answer: j['answer'] as String? ?? '',
  );

  static List<String> _media(Object? v) => v is String ? v.split(',').where((e) => e.isNotEmpty).toList() : const [];

  final String id;
  final String tab;
  final String name;

  /// «П2-310, кровать 1» — where the commandant should go.
  final String place;
  final ReportCategory category;
  final String text;
  final DateTime createdAt;
  final ReportStatus status;

  /// Names of the files uploaded for this report: `p0.jpg`, `p1.jpg`, `v.mp4`, `a.wav`.
  /// They are uploaded right after capture, so a file may appear a moment after the report.
  final List<String> media;
  final bool hasAudio;
  final int audioSeconds;

  List<String> get photos => media.where((m) => m.startsWith('p')).toList();
  bool get hasPhoto => photos.isNotEmpty;
  String? get video => media.where((m) => m.startsWith('v')).firstOrNull;

  /// Short reply from the commandant, shown on the worker's phone.
  final String answer;

  Map<String, dynamic> toJson() => {
    'id': id,
    'tab': tab,
    'name': name,
    'place': place,
    'category': category.name,
    'text': text,
    'createdAt': createdAt.toIso8601String(),
    'status': status.name,
    'media': media.join(','),
    'hasAudio': hasAudio,
    'audioSeconds': audioSeconds,
    'answer': answer,
  };
}

const kReportCategoryRu = {
  ReportCategory.water: 'Вода, сантехника',
  ReportCategory.power: 'Свет, розетки',
  ReportCategory.heat: 'Холодно, отопление',
  ReportCategory.furniture: 'Дверь, окно, мебель',
  ReportCategory.cleaning: 'Уборка, бельё',
  ReportCategory.noise: 'Шум, соседи',
  ReportCategory.other: 'Другое',
};

const kReportStatusRu = {
  ReportStatus.sent: 'Отправлено',
  ReportStatus.accepted: 'Комендант принял',
  ReportStatus.inWork: 'Мастер в пути',
  ReportStatus.done: 'Готово',
};
