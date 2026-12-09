import 'dart:async';
import 'dart:typed_data';

import 'package:record/record.dart';

/// Records the microphone into memory and returns a WAV file.
/// No files on disk, so it works the same on Android, web and desktop.
class VoiceRecorder {
  final _rec = AudioRecorder();
  final _chunks = BytesBuilder(copy: false);
  StreamSubscription<Uint8List>? _sub;
  static const _rate = 16000;

  Future<bool> start() async {
    if (!await _rec.hasPermission()) return false;
    _chunks.clear();
    final stream = await _rec.startStream(
      const RecordConfig(encoder: AudioEncoder.pcm16bits, sampleRate: _rate, numChannels: 1),
    );
    _sub = stream.listen(_chunks.add);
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
