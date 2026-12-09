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
    this.hasPhoto = false,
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
        hasPhoto: j['hasPhoto'] == true,
        hasAudio: j['hasAudio'] == true,
        audioSeconds: (j['audioSeconds'] as num?)?.toInt() ?? 0,
        answer: j['answer'] as String? ?? '',
      );

  final String id;
  final String tab;
  final String name;

  /// «П2-310, кровать 1» — where the commandant should go.
  final String place;
  final ReportCategory category;
  final String text;
  final DateTime createdAt;
  final ReportStatus status;
  final bool hasPhoto;
  final bool hasAudio;
  final int audioSeconds;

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
        'hasPhoto': hasPhoto,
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
