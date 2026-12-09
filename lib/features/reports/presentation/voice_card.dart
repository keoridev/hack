import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/core/theme/app_colors.dart';
import 'package:app_base/features/reports/data/voice_recorder.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

enum UploadState { sending, done, failed }

/// Voice message for the worker: one big round button, a clock and live level
/// bars while talking, then play / redo. Calls [onRecorded] the moment the
/// recording stops so the parent can start uploading at once.
class VoiceCard extends StatefulWidget {
  const VoiceCard({
    required this.onRecorded,
    required this.onCleared,
    required this.onError,
    required this.upload,
    this.maxSeconds = 60,
    super.key,
  });

  final void Function(Uint8List bytes, int seconds) onRecorded;
  final VoidCallback onCleared;

  /// Called with a short reason when nothing could be recorded.
  final void Function(String reason) onError;
  final UploadState? upload;
  final int maxSeconds;

  @override
  State<VoiceCard> createState() => _VoiceCardState();
}

class _VoiceCardState extends State<VoiceCard> with SingleTickerProviderStateMixin {
  VoiceRecorder? _rec;
  AudioPlayer? _player;
  StreamSubscription<double>? _levelSub;
  Timer? _clock;
  Timer? _idle;
  bool gotLevel = false;
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  bool recording = false;
  bool playing = false;
  int seconds = 0;
  Uint8List? bytes;
  final levels = List<double>.filled(32, 0, growable: true);

  @override
  void dispose() {
    _clock?.cancel();
    _idle?.cancel();
    unawaited(_levelSub?.cancel());
    unawaited(_rec?.dispose());
    unawaited(_player?.dispose());
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    _rec ??= VoiceRecorder();
    bool ok;
    try {
      ok = await _rec!.start();
    } catch (_) {
      ok = false;
    }
    if (!ok) {
      widget.onError('mic');
      return;
    }
    setState(() {
      recording = true;
      seconds = 0;
      levels.fillRange(0, levels.length, 0);
    });
    unawaited(_pulse.repeat(reverse: true));
    gotLevel = false;
    _levelSub = _rec!.levels.listen((v) {
      if (!mounted) return;
      gotLevel = true;
      setState(() {
        levels
          ..removeAt(0)
          ..add(v);
      });
    });
    // Some platforms give no loudness: keep the bars alive so it is clear it is recording.
    _idle = Timer.periodic(const Duration(milliseconds: 120), (_) {
      if (gotLevel || !mounted) return;
      setState(() {
        levels
          ..removeAt(0)
          ..add(0.12 + 0.3 * math.Random().nextDouble());
      });
    });
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => seconds++);
      if (seconds >= widget.maxSeconds) unawaited(_stop());
    });
  }

  Future<void> _stop() async {
    _clock?.cancel();
    _idle?.cancel();
    await _levelSub?.cancel();
    _pulse
      ..stop()
      ..value = 0;
    final (b, secs) = await _rec!.stop();
    if (!mounted) return;
    // 44 bytes is a WAV header without a single sample: the microphone gave nothing.
    if (b.length <= 44) {
      setState(() => recording = false);
      widget.onError('empty');
      return;
    }
    setState(() {
      recording = false;
      bytes = b;
      seconds = secs < 1 ? 1 : secs;
    });
    widget.onRecorded(b, seconds);
  }

  Future<void> _togglePlay() async {
    final p = _player ??= AudioPlayer()
      ..onPlayerComplete.listen((_) => mounted ? setState(() => playing = false) : null);
    if (playing) {
      await p.stop();
      setState(() => playing = false);
      return;
    }
    setState(() => playing = true);
    try {
      await p.play(BytesSource(bytes!, mimeType: 'audio/wav'));
    } catch (_) {
      if (mounted) setState(() => playing = false);
    }
  }

  Future<void> _redo() async {
    await _player?.stop();
    setState(() {
      bytes = null;
      playing = false;
      seconds = 0;
    });
    widget.onCleared();
    await _start();
  }

  String _clockText(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: BoxDecoration(
        color: recording ? c.error.withValues(alpha: 0.07) : c.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: recording ? c.error : c.border, width: recording ? 1.6 : 1.2),
      ),
      child: bytes != null && !recording ? _recorded(c) : _recorder(c),
    );
  }

  Widget _recorder(AppColors c) {
    return Column(
      children: [
        Row(
          children: [
            GestureDetector(
              onTap: recording ? _stop : _start,
              child: AnimatedBuilder(
                animation: _pulse,
                builder: (_, child) => Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: recording ? c.error : AA.yellow,
                    boxShadow: recording
                        ? [
                            BoxShadow(
                              color: c.error.withValues(alpha: 0.35 * (1 - _pulse.value)),
                              blurRadius: 4 + 22 * _pulse.value,
                              spreadRadius: 10 * _pulse.value,
                            ),
                          ]
                        : null,
                  ),
                  child: child,
                ),
                child: Icon(
                  recording ? Icons.stop_rounded : Icons.mic_rounded,
                  size: 44,
                  color: recording ? Colors.white : AA.ink,
                ),
              ),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: recording
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _clockText(seconds),
                          style: const TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w600,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Идёт запись · нажмите, чтобы закончить',
                          style: TextStyle(fontSize: 15, color: c.textSecondary),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Рассказать голосом', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text('Нажмите на микрофон и говорите', style: TextStyle(fontSize: 15, color: c.textSecondary)),
                      ],
                    ),
            ),
          ],
        ),
        if (recording) ...[
          const SizedBox(height: 16),
          SizedBox(
            height: 48,
            child: CustomPaint(painter: _Bars(levels, c.error), size: const Size.fromHeight(48)),
          ),
        ],
      ],
    );
  }

  Widget _recorded(AppColors c) {
    final up = widget.upload;
    return Column(
      children: [
        Row(
          children: [
            GestureDetector(
              onTap: _togglePlay,
              child: Container(
                width: 64,
                height: 64,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: AA.ink),
                child: Icon(playing ? Icons.stop_rounded : Icons.play_arrow_rounded, size: 38, color: AA.yellow),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Голосовое · ${_clockText(seconds)}',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (up == UploadState.sending)
                        const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                      else
                        Icon(
                          up == UploadState.failed ? Icons.error_outline : Icons.check_circle,
                          size: 18,
                          color: up == UploadState.failed ? c.error : c.success,
                        ),
                      const SizedBox(width: 8),
                      Text(switch (up) {
                        UploadState.sending => 'Отправляется…',
                        UploadState.failed => 'Не отправилось, повторим при отправке',
                        _ => 'Готово, можно слушать',
                      }, style: TextStyle(fontSize: 15, color: c.textSecondary)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _redo,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  side: BorderSide(color: c.borderStrong, width: 1.3),
                ),
                icon: Icon(Icons.replay_rounded, color: c.textPrimary),
                label: Text('Записать заново', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: c.textPrimary)),
              ),
            ),
            const SizedBox(width: 10),
            IconButton(
              onPressed: () async {
                await _player?.stop();
                setState(() {
                  bytes = null;
                  playing = false;
                });
                widget.onCleared();
              },
              iconSize: 28,
              tooltip: 'Удалить',
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
      ],
    );
  }
}

class _Bars extends CustomPainter {
  _Bars(this.levels, this.color);

  final List<double> levels;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width / levels.length;
    final p = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w * 0.55;
    for (var i = 0; i < levels.length; i++) {
      final h = 4 + (size.height - 4) * levels[i];
      final x = w * i + w / 2;
      canvas.drawLine(Offset(x, (size.height - h) / 2), Offset(x, (size.height + h) / 2), p);
    }
  }

  @override
  bool shouldRepaint(_Bars old) => true;
}
