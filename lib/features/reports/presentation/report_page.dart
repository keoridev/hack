import 'dart:async';
import 'dart:typed_data';

import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/core/theme/app_colors.dart';
import 'package:app_base/features/reports/data/reports_backend.dart' show newReportId;
import 'package:app_base/features/reports/presentation/voice_card.dart';
import 'package:app_base/features/reports/domain/report.dart';
import 'package:app_base/features/reports/state/reports_store.dart';
import 'package:app_base/features/worker/presentation/widgets/ui.dart';
import 'package:app_base/features/worker/state/worker_store.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

const kReportIcons = {
  ReportCategory.water: Icons.water_drop_outlined,
  ReportCategory.power: Icons.lightbulb_outline,
  ReportCategory.heat: Icons.ac_unit,
  ReportCategory.furniture: Icons.door_front_door_outlined,
  ReportCategory.cleaning: Icons.cleaning_services_outlined,
  ReportCategory.noise: Icons.volume_up_outlined,
  ReportCategory.other: Icons.more_horiz,
};

/// Worker: one screen, three steps — what happened, details (any of text,
/// photo, voice), send. Big targets for a tired person after a 12-hour shift.
class ReportPage extends StatefulWidget {
  const ReportPage({super.key});

  @override
  State<ReportPage> createState() => _ReportPageState();
}

/// A photo, video or voice message the worker added. It starts uploading the
/// moment it exists, while they keep typing, so «Send» has little left to do.
class _Att {
  _Att(this.file, this.bytes);

  final String file;
  final Uint8List bytes;
  UploadState state = UploadState.sending;
}

const _maxPhotos = 6;
const _maxVideoBytes = 25 * 1024 * 1024;

class _ReportPageState extends State<ReportPage> {
  ReportCategory? category;
  final _text = TextEditingController();
  final _scroll = ScrollController();
  final _id = newReportId();
  final photos = <_Att>[];
  _Att? video;
  _Att? voice;
  int voiceSeconds = 0;
  int _n = 0;
  bool sending = false;
  bool flushing = false;
  String? error;

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _up(_Att a) {
    final reports = ReportsScope.read(context);
    a.state = UploadState.sending;
    unawaited(
      reports.upload(_id, a.file, a.bytes).then((ok) {
        a.state = ok ? UploadState.done : UploadState.failed;
        if (mounted) setState(() {});
      }),
    );
  }

  Future<ImageSource?> _ask(String camera, String gallery) => showModalBottomSheet<ImageSource>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
            leading: const Icon(Icons.photo_camera_outlined, size: 30),
            title: Text(camera, style: const TextStyle(fontSize: 19)),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
            leading: const Icon(Icons.photo_library_outlined, size: 30),
            title: Text(gallery, style: const TextStyle(fontSize: 19)),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
          const SizedBox(height: 12),
        ],
      ),
    ),
  );

  Future<void> _addPhoto() async {
    if (photos.length >= _maxPhotos) {
      setState(() => error = 'Не больше $_maxPhotos фото');
      return;
    }
    final src = await _ask('Снять фото', 'Выбрать из галереи (можно несколько)');
    if (src == null) return;
    final picker = ImagePicker();
    var files = <XFile>[];
    try {
      if (src == ImageSource.camera) {
        final f = await picker.pickImage(source: src, maxWidth: 1280, imageQuality: 70);
        if (f != null) files = [f];
      } else {
        files = await picker.pickMultiImage(maxWidth: 1280, imageQuality: 70, limit: _maxPhotos - photos.length);
      }
    } catch (_) {
      // No camera (desktop, some browsers): fall back to files.
      final f = await picker.pickImage(source: ImageSource.gallery, maxWidth: 1280, imageQuality: 70);
      if (f != null) files = [f];
    }
    for (final f in files.take(_maxPhotos - photos.length)) {
      final a = _Att('p${_n++}.jpg', await f.readAsBytes());
      if (!mounted) return;
      setState(() {
        photos.add(a);
        error = null;
      });
      _up(a);
    }
  }

  Future<void> _addVideo() async {
    final src = await _ask('Снять видео (до 30 секунд)', 'Выбрать из галереи');
    if (src == null) return;
    final picker = ImagePicker();
    XFile? f;
    try {
      f = await picker.pickVideo(source: src, maxDuration: const Duration(seconds: 30));
    } catch (_) {
      f = await picker.pickVideo(source: ImageSource.gallery);
    }
    if (f == null) return;
    final bytes = await f.readAsBytes();
    if (!mounted) return;
    if (bytes.length > _maxVideoBytes) {
      setState(() => error = 'Видео слишком большое (${bytes.length ~/ 1048576} МБ). Снимите покороче, до 25 МБ');
      return;
    }
    final a = _Att('v.mp4', bytes);
    setState(() {
      video = a;
      error = null;
    });
    _up(a);
  }

  void _voiceRecorded(Uint8List bytes, int secs) {
    final a = _Att('a.wav', bytes);
    setState(() {
      voice = a;
      voiceSeconds = secs;
      error = null;
    });
    _up(a);
  }

  void _voiceError(String reason) {
    final store = WorkerScope.read(context);
    if (reason == 'empty') {
      setState(() => error = store.t('rep.emptyAudio'));
      return;
    }
    // Browsers give the microphone only to https pages (and localhost).
    final plainHttp =
        kIsWeb && Uri.base.scheme == 'http' && Uri.base.host != 'localhost' && Uri.base.host != '127.0.0.1';
    setState(() => error = store.t(plainHttp ? 'rep.micHttps' : 'rep.noMic'));
  }

  Future<void> _send() async {
    final store = WorkerScope.read(context);
    final reports = ReportsScope.read(context);
    final w = store.user!;
    setState(() {
      sending = true;
      error = null;
    });
    // Anything that failed on the way is tried again now.
    final all = [...photos, ?video, ?voice];
    for (final a in all.where((a) => a.state == UploadState.failed)) {
      _up(a);
    }
    final err = await reports.send(
      id: _id,
      tab: w.tabNo,
      name: w.fullName,
      place: '${w.corpus}-${w.room}, кровать ${w.bed}',
      category: category!,
      text: _text.text.trim(),
      media: [...photos.map((a) => a.file), ?video?.file],
      hasAudio: voice != null,
      audioSeconds: voiceSeconds,
    );
    if (!mounted) return;
    if (err == null) {
      // The commandant already sees the report. Give files that are still on
      // their way a moment before the screen closes (closing the page does not stop them).
      if (reports.pendingUploads > 0) {
        setState(() => flushing = true);
        await reports.flushUploads();
        if (!mounted) return;
      }
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(store.t('rep.sent'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500)),
        ),
      );
    } else {
      setState(() {
        sending = false;
        error = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final reports = context.reports;
    final c = context.colors;
    final w = store.user;
    if (w == null) return const Scaffold(body: SizedBox.shrink());

    return Scaffold(
      appBar: AppBar(
        title: Text(store.t('rep.title'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w500)),
        toolbarHeight: 64,
      ),
      body: SafeArea(
        child: ListView(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            Panel(
              child: Row(
                children: [
                  Icon(Icons.bed_outlined, size: 28, color: c.textSecondary),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      '${store.t('home.corpus')} ${w.corpus} · ${store.t('home.room')} ${w.room} · ${store.t('home.bed')} ${w.bed}',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Caption(store.t('rep.what')),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.5,
              children: [
                for (final cat in ReportCategory.values)
                  _CategoryTile(
                    icon: kReportIcons[cat]!,
                    label: store.t('rep.cat.${cat.name}'),
                    selected: category == cat,
                    onTap: () {
                      final first = category == null;
                      setState(() => category = cat);
                      if (first) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (_scroll.hasClients) {
                            unawaited(
                              _scroll.animateTo(
                                _scroll.position.maxScrollExtent,
                                duration: const Duration(milliseconds: 350),
                                curve: Curves.easeOut,
                              ),
                            );
                          }
                        });
                      }
                    },
                  ),
              ],
            ),
            if (category != null) ...[
              const SizedBox(height: 24),
              Caption(store.t('rep.details')),
              const SizedBox(height: 12),
              TextField(
                controller: _text,
                minLines: 2,
                maxLines: 5,
                style: const TextStyle(fontSize: 18),
                decoration: InputDecoration(hintText: store.t('rep.textHint')),
              ),
              const SizedBox(height: 12),
              VoiceCard(
                onRecorded: _voiceRecorded,
                onCleared: () => setState(() => voice = null),
                onError: _voiceError,
                upload: voice?.state,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _MediaButton(
                      icon: Icons.photo_camera_outlined,
                      label: photos.isEmpty ? store.t('rep.photo') : '${store.t('rep.photo')} · ${photos.length}',
                      active: photos.isNotEmpty,
                      onTap: _addPhoto,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MediaButton(
                      icon: Icons.videocam_outlined,
                      label: video == null
                          ? 'Видео'
                          : 'Видео · ${(video!.bytes.length / 1048576).toStringAsFixed(1)} МБ',
                      active: video != null,
                      onTap: _addVideo,
                    ),
                  ),
                ],
              ),
              if (photos.isNotEmpty || video != null) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final a in photos)
                      _Thumb(att: a, onRemove: () => setState(() => photos.remove(a)), onRetry: () => _up(a)),
                    if (video != null)
                      _Thumb(
                        att: video!,
                        isVideo: true,
                        onRemove: () => setState(() => video = null),
                        onRetry: () => _up(video!),
                      ),
                  ],
                ),
              ],
            ],
            if (error != null) ...[
              const SizedBox(height: 16),
              Notice(
                icon: Icons.error_outline_rounded,
                color: c.error,
                title: error!,
                text: reports.online ? '' : store.t(reports.cloud ? 'rep.cloudHint' : 'rep.offlineHint'),
              ),
              if (!reports.cloud && !reports.online) ...[const SizedBox(height: 10), _RelayField(store: reports)],
            ],
            const SizedBox(height: 24),
            BigButton(
              label: flushing ? 'Догружаем фото…' : (sending ? store.t('rep.sending') : store.t('rep.send')),
              icon: Icons.send_rounded,
              onPressed: category == null || sending ? null : _send,
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.icon, required this.label, required this.selected, required this.onTap});

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: selected ? AA.yellow : c.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? AA.yellow : c.border, width: 1.2),
          ),
          child: Row(
            children: [
              Icon(icon, size: 28, color: selected ? AA.ink : c.textPrimary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 16,
                    height: 1.2,
                    fontWeight: FontWeight.w500,
                    color: selected ? AA.ink : c.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.att, required this.onRemove, required this.onRetry, this.isVideo = false});

  final _Att att;
  final bool isVideo;
  final VoidCallback onRemove;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 104,
      height: 104,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: isVideo
                ? ColoredBox(
                    color: AA.ink,
                    child: const Icon(Icons.play_circle_fill_rounded, color: AA.yellow, size: 44),
                  )
                : Image.memory(att.bytes, fit: BoxFit.cover, cacheWidth: 260),
          ),
          if (att.state == UploadState.sending)
            Positioned(
              left: 6,
              bottom: 6,
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                child: const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                ),
              ),
            ),
          if (att.state == UploadState.failed)
            Positioned.fill(
              child: Material(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: onRetry,
                  child: Icon(
                    Icons.refresh_rounded,
                    color: Colors.white,
                    size: 36,
                  ),
                ),
              ),
            ),
          Positioned(
            right: 4,
            top: 4,
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                width: 28,
                height: 28,
                decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                child: const Icon(Icons.close, size: 18, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MediaButton extends StatelessWidget {
  const _MediaButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = active ? c.success : c.textPrimary;
    return OutlinedButton.icon(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(64),
        side: BorderSide(color: active ? c.success : c.borderStrong, width: 1.4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        foregroundColor: color,
      ),
      icon: Icon(icon, size: 26),
      label: Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
    );
  }
}

class _RelayField extends StatefulWidget {
  const _RelayField({required this.store});

  final ReportsStore store;

  @override
  State<_RelayField> createState() => _RelayFieldState();
}

class _RelayFieldState extends State<_RelayField> {
  late final _c = TextEditingController(text: widget.store.relay);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _c,
            keyboardType: TextInputType.url,
            style: const TextStyle(fontSize: 18),
            decoration: InputDecoration(labelText: store.t('rep.relay'), hintText: '192.168.1.5:8787'),
          ),
        ),
        const SizedBox(width: 10),
        FilledButton(
          onPressed: () => widget.store.setRelay(_c.text),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
          child: Text(store.t('rep.check')),
        ),
      ],
    );
  }
}

/// Home screen block: the big button and the status of my recent reports.
class MyReports extends StatelessWidget {
  const MyReports({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final reports = context.reports;
    final c = context.colors;
    final mine = reports.reports.where((r) => r.tab == store.user?.tabNo).take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BigButton(
          label: store.t('rep.button'),
          icon: Icons.build_outlined,
          kind: BigButtonKind.dark,
          onPressed: () => Navigator.of(
            context,
            rootNavigator: true,
          ).push(MaterialPageRoute<void>(builder: (_) => const ReportPage())),
        ),
        for (final r in mine) ...[
          const SizedBox(height: 10),
          Panel(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(kReportIcons[r.category], size: 22, color: c.textSecondary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        store.t('rep.cat.${r.category.name}'),
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500),
                      ),
                    ),
                    Text(
                      store.t('rep.st.${r.status.name}'),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: r.status == ReportStatus.done
                            ? c.success
                            : (r.status == ReportStatus.sent ? c.textMuted : c.accent),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (var i = 0; i < ReportStatus.values.length; i++) ...[
                      if (i > 0) const SizedBox(width: 4),
                      Expanded(
                        child: Container(
                          height: 6,
                          decoration: BoxDecoration(
                            color: i <= r.status.index
                                ? (r.status == ReportStatus.done ? c.success : c.accent)
                                : c.border,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (r.answer.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text('${store.t('rep.answer')}: ${r.answer}', style: TextStyle(fontSize: 16, color: c.textSecondary)),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
