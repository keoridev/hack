import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:record/record.dart';

/// Records the microphone into memory and returns a WAV file.
/// No files on disk, so it works the same on Android, web and desktop.
class VoiceRecorder {
  final _rec = AudioRecorder();
  final _chunks = BytesBuilder(copy: false);
  StreamSubscription<Uint8List>? _sub;
  static const _rate = 16000;

  final _level = StreamController<double>.broadcast();

  /// Loudness 0..1 about every 100 ms, measured from the samples themselves, so it
  /// works the same on every platform.
  Stream<double> get levels => _level.stream;

  static double _loudness(Uint8List pcm) {
    final n = pcm.length ~/ 2;
    if (n == 0) return 0;
    final d = ByteData.sublistView(pcm);
    var sum = 0.0;
    for (var i = 0; i < n; i++) {
      final v = d.getInt16(i * 2, Endian.little) / 32768.0;
      sum += v * v;
    }
    final rms = math.sqrt(sum / n);
    if (rms < 1e-5) return 0;
    // -50 dBFS and below is silence, -5 dBFS is shouting.
    return ((20 * math.log(rms) / math.ln10 + 50) / 45).clamp(0.0, 1.0);
  }

  Future<bool> start() async {
    if (!await _rec.hasPermission()) return false;
    _chunks.clear();
    final stream = await _rec.startStream(
      const RecordConfig(encoder: AudioEncoder.pcm16bits, sampleRate: _rate, numChannels: 1),
    );
    _sub = stream.listen((d) {
      _chunks.add(d);
      if (_level.hasListener) _level.add(_loudness(d));
    });
    return true;
  }

  /// WAV bytes and length in seconds.
  Future<(Uint8List, int)> stop() async {
    await _rec.stop();
    await _sub?.cancel();
    _sub = null;
    final pcm = _chunks.takeBytes();
    return (_wav(pcm), pcm.length ~/ (_rate * 2));
  }

  Future<void> dispose() async {
    await _sub?.cancel();
    await _level.close();
    await _rec.dispose();
  }

  static Uint8List _wav(Uint8List pcm) {
    final h = ByteData(44);
    void str(int o, String s) {
      for (var i = 0; i < s.length; i++) {
        h.setUint8(o + i, s.codeUnitAt(i));
      }
    }

    str(0, 'RIFF');
    h.setUint32(4, 36 + pcm.length, Endian.little);
    str(8, 'WAVE');
    str(12, 'fmt ');
    h.setUint32(16, 16, Endian.little);
    h.setUint16(20, 1, Endian.little);
    h.setUint16(22, 1, Endian.little);
    h.setUint32(24, _rate, Endian.little);
    h.setUint32(28, _rate * 2, Endian.little);
    h.setUint16(32, 2, Endian.little);
    h.setUint16(34, 16, Endian.little);
    str(36, 'data');
    h.setUint32(40, pcm.length, Endian.little);
    return (BytesBuilder()
          ..add(h.buffer.asUint8List())
          ..add(pcm))
        .takeBytes();
  }
}
