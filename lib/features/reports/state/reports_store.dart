import 'dart:async';
import 'dart:typed_data';

import 'package:app_base/features/reports/data/relay_server.dart' show kRelayPort;
import 'package:app_base/features/reports/data/reports_backend.dart';
import 'package:app_base/features/reports/domain/report.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Room reports. Cloud mode (Supabase) when the app is built with
/// --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_KEY=...,
/// otherwise the laptop relay on the camp Wi-Fi.
class ReportsStore extends ChangeNotifier {
  ReportsStore([this._prefs, ReportsBackend? backend]) {
    relay = _prefs?.getString(_key) ?? _defaultRelay();
    this.backend = backend ?? _fromEnvironment() ?? RelayBackend(relay);
  }

  static const _key = 'reports.relay';
  static const _env = String.fromEnvironment('RELAY');
  static const _supaUrl = String.fromEnvironment('SUPABASE_URL');
  static const _supaKey = String.fromEnvironment('SUPABASE_KEY');

  /// Demo project. The publishable key is public by design. main() turns this
  /// on; tests leave it off so they never touch the network.
  static bool useDemoCloud = false;
  static const _demoUrl = 'https://xkjjuiluvexxzuowkgth.supabase.co';
  static const _demoKey = 'sb_publishable_orlrUnEbavOJvuIbvqwfNw_SG7JN9hs';

  static ReportsBackend? _fromEnvironment() {
    if (_supaUrl.isNotEmpty && _supaKey.isNotEmpty) {
      return SupabaseBackend(url: _supaUrl, key: _supaKey);
    }
    return useDemoCloud ? SupabaseBackend(url: _demoUrl, key: _demoKey) : null;
  }

  static String _defaultRelay() {
    if (_env.isNotEmpty) return _env;
    // Web build opened from the laptop itself, or the desktop admin.
    if (kIsWeb) return '${Uri.base.host.isEmpty ? 'localhost' : Uri.base.host}:$kRelayPort';
    return '127.0.0.1:$kRelayPort';
  }

  final SharedPreferences? _prefs;
  late ReportsBackend backend;

  /// True when reports live in Supabase: no laptop server, works from any network.
  bool get cloud => backend is SupabaseBackend;

  /// «192.168.1.5:8787» as the commandant reads it from the admin screen.
  late String relay;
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

  String photoUrl(String id) => backend.photoUrl(id);
  String audioUrl(String id) => backend.audioUrl(id);

  Future<void> setRelay(String value) async {
    relay = value.trim().replaceAll(' ', '');
    if (!relay.contains(':') && relay.isNotEmpty) relay = '$relay:$kRelayPort';
    await _prefs?.setString(_key, relay);
    if (!cloud) backend = RelayBackend(relay);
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
    _timer = Timer.periodic(Duration(seconds: cloud ? 3 : 2), (_) => refresh());
  }

  void stopPolling() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> refresh() async {
    try {
      final list = await backend.list(tab: _tab);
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
    online = await backend.ping();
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
      final r = await backend.create(
        tab: tab,
        name: name,
        place: place,
        category: category,
        text: text,
        photo: photo,
        audio: audio,
        audioSeconds: audioSeconds,
      );
      _seen.add(r.id);
      reports = [r, ...reports];
      online = true;
      notifyListeners();
      return null;
    } catch (e) {
      online = false;
      notifyListeners();
      return cloud ? 'Не удалось отправить: нет интернета или облако недоступно' : 'Нет связи с комендантом ($relay)';
    }
  }

  Future<void> update(String id, {ReportStatus? status, String? answer}) async {
    try {
      await backend.update(id, status: status, answer: answer);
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
