import 'dart:async';
import 'dart:typed_data';

import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/features/admin/presentation/admin_ui.dart';
import 'package:app_base/features/reports/data/relay_host.dart';
import 'package:app_base/features/reports/data/relay_server.dart' show kRelayPort;
import 'package:app_base/features/reports/domain/report.dart';
import 'package:app_base/features/reports/presentation/report_page.dart' show kReportIcons;
import 'package:app_base/features/reports/state/reports_store.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

enum _Filter { open, done, all }

/// Commandant: every report from the rooms, newest first, with photo, voice
/// and one-tap status that the worker sees on the phone.
class AdminReportsPage extends StatefulWidget {
  const AdminReportsPage({super.key});

  @override
  State<AdminReportsPage> createState() => _AdminReportsPageState();
}

class _AdminReportsPageState extends State<AdminReportsPage> {
  _Filter filter = _Filter.open;
  List<String> ips = const [];

  @override
  void initState() {
    super.initState();
    _Voice.warmUp();
    unawaited(
      relayAddresses().then((v) {
        if (mounted) setState(() => ips = v);
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = context.reports;
    final list = r.reports.where(
      (x) => switch (filter) {
        _Filter.open => x.status != ReportStatus.done,
        _Filter.done => x.status == ReportStatus.done,
        _Filter.all => true,
      },
    );
    final open = r.reports.where((x) => x.status != ReportStatus.done).length;
    return AdminPage(
      title: 'Заявки из комнат',
      subtitle: 'Вахтовик нажимает «Сообщить о проблеме» в приложении, заявка появляется здесь за 1–2 секунды.',
      children: [
        _Connection(online: r.online, ips: ips, cloud: r.cloud, error: r.lastError),
        const SizedBox(height: 24),
        KpiRow(
          children: [
            Kpi(
              label: 'Новые',
              value: '${r.newCount}',
              color: r.newCount > 0 ? AA.avariya : null,
              note: 'ещё никто не взял',
            ),
            Kpi(label: 'Открытые', value: '$open', note: 'новые и в работе'),
            Kpi(
              label: 'Закрыто',
              value: '${r.reports.where((x) => x.status == ReportStatus.done).length}',
              note: 'вахтовик видит «Готово»',
            ),
          ],
        ),
        const SizedBox(height: 24),
        Segments<_Filter>(
          values: _Filter.values,
          value: filter,
          label: (f) => switch (f) {
            _Filter.open => 'Открытые · $open',
            _Filter.done => 'Готово',
            _Filter.all => 'Все · ${r.reports.length}',
          },
          onChanged: (f) => setState(() => filter = f),
        ),
        const SizedBox(height: 16),
        if (list.isEmpty)
          const Panel(
            child: Text(
              'Заявок нет. Дайте телефон вахтовика и нажмите «Сообщить о проблеме в комнате».',
              style: TextStyle(fontSize: 16, color: AA.gray),
            ),
          ),
        for (final x in list) _ReportCard(report: x),
      ],
    );
  }
}

class _Connection extends StatelessWidget {
  const _Connection({required this.online, required this.ips, required this.cloud, this.error});

  final bool online;
  final List<String> ips;
  final bool cloud;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final addr = ips.isEmpty ? 'IP этого компьютера:$kRelayPort' : ips.map((i) => '$i:$kRelayPort').join('   или   ');
    if (cloud) {
      return Callout(
        color: online ? AA.norma : AA.avariya,
        icon: online ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
        title: online ? 'Приём заявок включён · облако' : 'Облако не отвечает',
        text: online
            ? 'Заявки приходят через интернет: телефон может быть в любой сети, один адрес приложения для всех.'
            : (error == null ? 'Проверьте интернет и ключи Supabase.' : 'Причина: $error'),
      );
    }
    return Callout(
      color: online ? AA.norma : AA.avariya,
      icon: online ? Icons.wifi : Icons.wifi_off,
      title: online ? 'Приём заявок включён' : 'Сервер заявок не отвечает',
      text: online
          ? 'Телефоны в той же Wi-Fi сети отправляют на адрес: $addr'
          : 'Откройте админку как приложение на компьютере или запустите «dart run tool/relay_server.dart». '
                'Windows может спросить разрешение для сети: нажмите «Разрешить».',
    );
  }
}

class _ReportCard extends StatefulWidget {
  const _ReportCard({required this.report});

  final Report report;

  @override
  State<_ReportCard> createState() => _ReportCardState();
}

/// One audio player for the whole app. Several players (one per report) make the
/// Windows plugin send events from a non-platform thread and can crash the app, so
/// only one exists, created once and only when somebody opens the reports page.
class _Voice {
  static AudioPlayer? _player;

  /// Report whose voice is playing now, or null.
  static final playing = ValueNotifier<String?>(null);
  static bool _busy = false;

  static AudioPlayer get player => _player ??= AudioPlayer()
    ..onPlayerComplete.listen((_) => playing.value = null);

  static void warmUp() {
    player;
  }

  /// One tap = one playback: taps while it is starting are ignored, a tap on the
  /// playing report stops it, a tap on another one switches to it.
  static Future<String?> toggle(ReportsStore store, String id) async {
    if (_busy) return null;
    final p = player;
    if (playing.value == id) {
      await p.stop();
      playing.value = null;
      return null;
    }
    _busy = true;
    try {
      final bytes = store.cachedMedia(id, 'a.wav') ?? await store.loadMedia(id, 'a.wav');
      if (bytes == null) return 'голосовое ещё не загрузилось с телефона';
      await p.stop();
      await p.setSource(BytesSource(bytes, mimeType: 'audio/wav'));
      playing.value = id;
      await p.resume();
      return null;
    } catch (e) {
      playing.value = null;
      return '$e';
    } finally {
      _busy = false;
    }
  }
}

class _ReportCardState extends State<_ReportCard> {
  String? playError;

  Future<void> _play(ReportsStore store, String id) async {
    setState(() => playError = null);
    final err = await _Voice.toggle(store, id);
    if (err != null && mounted) setState(() => playError = 'Не удалось воспроизвести: $err');
  }

  @override
  Widget build(BuildContext context) {
    final x = widget.report;
    final store = context.reports;
    final voice = x.hasAudio ? store.cachedMedia(x.id, 'a.wav') : null;
    final isNew = x.status == ReportStatus.sent;
    final ago = DateTime.now().difference(x.createdAt);
    final when = ago.inMinutes < 1 ? 'только что' : (ago.inHours < 1 ? '${ago.inMinutes} мин назад' : hm(x.createdAt));
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Panel(
        color: Colors.white,
        border: isNew ? AA.avariya : AA.gray200,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: isNew ? AA.avariya : AA.gray100,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(kReportIcons[x.category], size: 30, color: isNew ? Colors.white : AA.black),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        kReportCategoryRu[x.category]!,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(width: 12),
                      if (isNew)
                        const Tag('Новая', color: AA.avariya, filled: true)
                      else
                        Tag(kReportStatusRu[x.status]!, color: AA.norma),
                      const Spacer(),
                      Text(when, style: const TextStyle(fontSize: 14, color: AA.gray)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text('${x.place} · ${x.name} (${x.tab})', style: const TextStyle(fontSize: 16, color: AA.darkGray)),
                  if (x.text.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text('«${x.text}»', style: const TextStyle(fontSize: 18, height: 1.4)),
                  ],
                  if (x.photos.isNotEmpty || x.video != null || x.hasAudio) ...[
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        for (final f in x.photos)
                          GestureDetector(
                            onTap: () => showDialog<void>(
                              context: context,
                              builder: (_) =>
                                  Dialog(child: InteractiveViewer(child: Image.network(store.mediaUrl(x.id, f)))),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: _Photo(bytes: store.cachedMedia(x.id, f), width: 170, height: 124),
                            ),
                          ),
                        if (x.video != null)
                          Btn(
                            'Смотреть видео',
                            icon: Icons.play_circle_outline,
                            kind: BtnKind.dark,
                            onPressed: () => launchUrl(Uri.parse(store.mediaUrl(x.id, x.video!))),
                          ),
                        if (x.hasAudio)
                          ValueListenableBuilder<String?>(
                            valueListenable: _Voice.playing,
                            builder: (_, now, _) {
                              final playing = now == x.id;
                              return Btn(
                                playing
                                    ? 'Остановить'
                                    : '${voice == null ? 'Голосовое загружается' : 'Голосовое'} · 0:${x.audioSeconds.toString().padLeft(2, '0')}',
                                icon: playing ? Icons.stop : Icons.play_arrow,
                                kind: BtnKind.dark,
                                onPressed: () => _play(store, x.id),
                              );
                            },
                          ),
                      ],
                    ),
                  ],
                  if (playError != null) ...[
                    const SizedBox(height: 8),
                    SelectableText(playError!, style: const TextStyle(fontSize: 14, color: AA.avariya)),
                  ],
                  if (x.answer.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text('Ваш ответ: ${x.answer}', style: const TextStyle(fontSize: 15, color: AA.gray)),
                  ],
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      if (x.status == ReportStatus.sent)
                        Btn(
                          'Принять',
                          icon: Icons.check,
                          kind: BtnKind.primary,
                          onPressed: () => store.update(x.id, status: ReportStatus.accepted),
                        ),
                      if (x.status.index < ReportStatus.inWork.index)
                        Btn(
                          'Отправить мастера',
                          icon: Icons.handyman_outlined,
                          onPressed: () =>
                              store.update(x.id, status: ReportStatus.inWork, answer: 'Мастер придёт сегодня'),
                        ),
                      if (x.status != ReportStatus.done)
                        Btn(
                          'Готово',
                          icon: Icons.done_all,
                          onPressed: () => store.update(x.id, status: ReportStatus.done),
                        ),
                      Btn(
                        'Ответить',
                        icon: Icons.chat_bubble_outline,
                        kind: BtnKind.ghost,
                        onPressed: () async {
                          final a = await askReason(
                            context,
                            title: 'Ответ вахтовику',
                            hint: 'Например: заменим кран завтра до 12:00',
                            ok: 'Отправить',
                          );
                          if (a != null && a.isNotEmpty) await store.update(x.id, answer: a);
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A photo from the store's memory; a spinner until it has been downloaded.
class _Photo extends StatelessWidget {
  const _Photo({required this.bytes, required this.width, required this.height});

  final Uint8List? bytes;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: height,
        child: bytes == null
            ? const ColoredBox(
                color: AA.gray100,
                child: Center(child: SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.5))),
              )
            : Image.memory(bytes!, fit: BoxFit.cover, cacheWidth: (width * 2).round(), gaplessPlayback: true),
      );
}

/// Wraps the admin shell: starts the relay on desktop, polls, and shows a
/// toast for every new report wherever the commandant is.
class ReportsListener extends StatefulWidget {
  const ReportsListener({required this.child, required this.onOpen, super.key});

  final Widget child;
  final VoidCallback onOpen;

  @override
  State<ReportsListener> createState() => _ReportsListenerState();
}

class _ReportsListenerState extends State<ReportsListener> {
  StreamSubscription<Report>? _sub;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_sub != null) return;
    final store = ReportsScope.read(context);
    _sub = store.incoming.listen(_toast);
    if (store.cloud) {
      store.startPolling();
    } else {
      unawaited(startEmbeddedRelay().whenComplete(() => store.startPolling()));
    }
  }

  void _toast(Report r) {
    final m = ScaffoldMessenger.maybeOf(context);
    if (m == null) return;
    m
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          width: 560,
          duration: const Duration(seconds: 8),
          backgroundColor: AA.black,
          content: Row(
            children: [
              Icon(kReportIcons[r.category], color: AA.yellow, size: 30),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Новая заявка · ${r.place}',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Colors.white),
                    ),
                    Text(
                      '${kReportCategoryRu[r.category]} · ${r.name}',
                      style: const TextStyle(fontSize: 15, color: AA.lightGray),
                    ),
                  ],
                ),
              ),
            ],
          ),
          action: SnackBarAction(label: 'Открыть', textColor: AA.yellow, onPressed: widget.onOpen),
        ),
      );
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
