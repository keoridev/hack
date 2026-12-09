import 'dart:async';
import 'dart:convert';

import 'package:app_base/features/reports/data/relay_server.dart' show kRelayPort;
import 'package:app_base/features/reports/domain/report.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Room reports over the camp Wi-Fi: phones post, the commandant's laptop
/// hosts the relay and sees them within two seconds.
class ReportsStore extends ChangeNotifier {
  ReportsStore([this._prefs]) : relay = _prefs?.getString(_key) ?? _defaultRelay();

  static const _key = 'reports.relay';
  static const _env = String.fromEnvironment('RELAY');

  static String _defaultRelay() {
    if (_env.isNotEmpty) return _env;
    // Web build opened from the laptop itself, or the desktop admin.
    if (kIsWeb) return '${Uri.base.host.isEmpty ? 'localhost' : Uri.base.host}:$kRelayPort';
    return '127.0.0.1:$kRelayPort';
  }

  final SharedPreferences? _prefs;

  /// «192.168.1.5:8787» as the commandant reads it from the admin screen.
  String relay;
  List<Report> reports = [];
  bool online = false;
  bool _polled = false;
  final _seen = <String>{};
  final _incoming = StreamController<Report>.broadcast();
  Timer? _timer;
  String? _tab;

  /// New reports that arrived while the app was open (admin toast).
  Stream<Report> get incoming => _incoming.stream;

  int get newCount => reports.where((r) => r.status == ReportStatus.sent).length;

  Uri _uri(String path, [Map<String, String>? q]) {
    final base = relay.contains('://') ? relay : 'http://$relay';
    final b = Uri.parse(base);
    return b.replace(path: path, queryParameters: q);
  }

  String photoUrl(String id) => _uri('/reports/$id/photo').toString();
  String audioUrl(String id) => _uri('/reports/$id/audio').toString();

  Future<void> setRelay(String value) async {
    relay = value.trim().replaceAll(' ', '');
    if (!relay.contains(':') && relay.isNotEmpty) relay = '$relay:$kRelayPort';
    await _prefs?.setString(_key, relay);
    _polled = false;
    notifyListeners();
    await refresh();
  }

  /// Admin: all reports. Worker: only their own (tab).
  void startPolling({String? tab}) {
    if (_timer != null && _tab == tab) return;
    _tab = tab;
    _timer?.cancel();
    _polled = false;
    unawaited(refresh());
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => refresh());
  }

  void stopPolling() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> refresh() async {
    try {
      final res = await http
          .get(_uri('/reports', _tab == null ? null : {'tab': _tab!}))
          .timeout(const Duration(seconds: 3));
      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
      final list = (jsonDecode(utf8.decode(res.bodyBytes)) as List)
          .map((j) => Report.fromJson(j as Map<String, dynamic>))
          .toList();
      for (final r in list) {
        if (_seen.add(r.id) && _polled) _incoming.add(r);
      }
      _polled = true;
      reports = list;
      online = true;
    } catch (_) {
      online = false;
    }
    notifyListeners();
  }

  Future<bool> ping() async {
    try {
      final res = await http.get(_uri('/ping')).timeout(const Duration(seconds: 3));
      online = res.statusCode == 200;
    } catch (_) {
      online = false;
    }
    notifyListeners();
    return online;
  }

  /// Returns null on success, otherwise a message for the worker.
  Future<String?> send({
    required String tab,
    required String name,
    required String place,
    required ReportCategory category,
    required String text,
    Uint8List? photo,
    Uint8List? audio,
    int audioSeconds = 0,
  }) async {
    try {
      final res = await http
          .post(
            _uri('/reports'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'tab': tab,
              'name': name,
              'place': place,
              'category': category.name,
              'text': text,
              'audioSeconds': audioSeconds,
              if (photo != null) 'photo': base64Encode(photo),
              if (audio != null) 'audio': base64Encode(audio),
            }),
          )
          .timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) return 'Сервер ответил ${res.statusCode}';
      final r = Report.fromJson(jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>);
      _seen.add(r.id);
      reports = [r, ...reports];
      online = true;
      notifyListeners();
      return null;
    } catch (e) {
      online = false;
      notifyListeners();
      return 'Нет связи с комендантом ($relay)';
    }
  }

  Future<void> update(String id, {ReportStatus? status, String? answer}) async {
    try {
      await http
          .patch(
            _uri('/reports/$id'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'status': ?status?.name, 'answer': ?answer}),
          )
          .timeout(const Duration(seconds: 5));
    } catch (_) {}
    await refresh();
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_incoming.close());
    super.dispose();
  }
}

class ReportsScope extends InheritedNotifier<ReportsStore> {
  const ReportsScope({required ReportsStore store, required super.child, super.key}) : super(notifier: store);

  static ReportsStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ReportsScope>()!.notifier!;

  static ReportsStore read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ReportsScope>()!.notifier!;
}

extension ReportsContext on BuildContext {
  ReportsStore get reports => ReportsScope.of(this);
}
