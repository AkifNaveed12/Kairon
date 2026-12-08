import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:record/record.dart';

/// Abstraction over microphone capture so widget tests never touch native audio plugins.
abstract interface class VoiceRecorder {
  Future<bool> hasPermission();
  Future<void> start();
  Future<Uint8List> stop();
  Future<void> cancel();
  Future<void> dispose();
}

final voiceRecorderFactoryProvider = Provider<VoiceRecorder Function()>((_) => RecordAudioRecorder.new);

class RecordAudioRecorder implements VoiceRecorder {
  final AudioRecorder _recorder = AudioRecorder();
  final BytesBuilder _pcmBuffer = BytesBuilder(copy: false);
  StreamSubscription<Uint8List>? _sub;

  static const int _sampleRate = 16000;

  @override
  Future<bool> hasPermission() => _recorder.hasPermission();

  @override
  Future<void> start() async {
    _pcmBuffer.clear();
    final stream = await _recorder.startStream(
      const RecordConfig(encoder: AudioEncoder.pcm16bits, sampleRate: _sampleRate, numChannels: 1),
    );
    _sub = stream.listen(_pcmBuffer.add);
  }

  @override
  Future<Uint8List> stop() async {
    await _recorder.stop();
    await _sub?.cancel();
    _sub = null;
    final pcm = _pcmBuffer.takeBytes();
    return encodeWavPcm16(pcm, sampleRate: _sampleRate, channels: 1);
  }

  @override
  Future<void> cancel() async {
    await _recorder.cancel();
    await _sub?.cancel();
    _sub = null;
    _pcmBuffer.clear();
  }

  @override
  Future<void> dispose() async {
    await _sub?.cancel();
    await _recorder.dispose();
  }
}

/// Wraps raw PCM-16 mono/stereo bytes in a standard 44-byte RIFF/WAV header in memory.
Uint8List encodeWavPcm16(Uint8List pcm, {int sampleRate = 16000, int channels = 1}) {
  final dataLen = pcm.lengthInBytes;
  final totalLen = 36 + dataLen;
  final byteRate = sampleRate * channels * 2;
  final blockAlign = channels * 2;
  final header = ByteData(44);

  header.setUint32(0, 0x52494646, Endian.big); // "RIFF"
  header.setUint32(4, totalLen, Endian.little);
  header.setUint32(8, 0x57415645, Endian.big); // "WAVE"
  header.setUint32(12, 0x666d7420, Endian.big); // "fmt "
  header.setUint32(16, 16, Endian.little);
  header.setUint16(20, 1, Endian.little); // PCM
  header.setUint16(22, channels, Endian.little);
  header.setUint32(24, sampleRate, Endian.little);
  header.setUint32(28, byteRate, Endian.little);
  header.setUint16(32, blockAlign, Endian.little);
  header.setUint16(34, 16, Endian.little);
  header.setUint32(36, 0x64617461, Endian.big); // "data"
  header.setUint32(40, dataLen, Endian.little);

  return Uint8List.fromList([...header.buffer.asUint8List(), ...pcm]);
}

/// True when a PCM-16 WAV built by [encodeWavPcm16] never rises above the noise floor (about -40 dBFS).
///
/// A muted or unavailable microphone (for example an emulator without host audio input) records pure zeros.
/// Speech-to-text models invent words for silence, so such a clip is rejected before upload.
bool isSilentPcm16Wav(Uint8List wav, {int peakThreshold = 300}) {
  if (wav.lengthInBytes <= 44) return true;
  final data = ByteData.sublistView(wav, 44);
  for (var i = 0; i + 1 < data.lengthInBytes; i += 2) {
    if (data.getInt16(i, Endian.little).abs() >= peakThreshold) return false;
  }
  return true;
}
