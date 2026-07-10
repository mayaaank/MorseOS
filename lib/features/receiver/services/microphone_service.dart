import 'dart:async';
import 'dart:typed_data';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import '../../../core/hardware/audio_session_mutex.dart';
import '../../../core/morse/signal_level_sample.dart';
import '../../../core/morse/signal_sample.dart';
import '../../../core/morse/signal_source.dart';
import 'audio_decoder_service.dart';
import 'microphone_start_result.dart';

/// Hardware wrapper for the microphone using the modern `record` package.
/// Implements [SignalSource] via [AudioDecoderService].
class MicrophoneService implements SignalSource {
  final AudioDecoderService _decoder = AudioDecoderService();

  /// Lazily created so mutex-held rejection does not open a platform channel.
  AudioRecorder? _recorder;

  StreamSubscription<Uint8List>? _pcmSubscription;
  bool _active = false;

  AudioRecorder get _recorderOrCreate => _recorder ??= AudioRecorder();

  // ── SignalSource contract ──────────────────────────────────────────────────

  @override
  Stream<SignalSample> get signalStream => _decoder.signalStream;

  @override
  Stream<SignalLevelSample> get signalLevelStream =>
      _decoder.signalLevelStream;

  Stream<List<double>> get waveformStream => _decoder.waveformStream;

  @override
  Future<bool> start() async => (await startDetailed()).isSuccess;

  /// Opens the mic with distinct failure reasons for mutex / permission / HW.
  Future<MicrophoneStartResult> startDetailed() async {
    try {
      // Prevent feedback when transmitting audio (no recorder needed).
      if (AudioSessionMutex.instance.isTxAudioActive) {
        return const MicrophoneStartFailed(
          MicrophoneStartError.mutexHeld,
          'Audio transmission is active. Stop the transmitter and try again.',
        );
      }

      // Request permission
      final status = await Permission.microphone.request();
      if (!status.isGranted) {
        return const MicrophoneStartFailed(
          MicrophoneStartError.permissionDenied,
          'Microphone permission denied. Grant access in system settings.',
        );
      }

      _decoder.reset();

      // Start streaming PCM 16-bit data
      final stream = await _recorderOrCreate.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: AudioDecoderService.kSampleRate, // 44100
          numChannels: 1,
        ),
      );

      _pcmSubscription = stream.listen(
        (Uint8List pcmChunk) {
          // Convert Uint8List (bytes) to List<int> (16-bit samples)
          final samples = <int>[];
          for (int i = 0; i < pcmChunk.length - 1; i += 2) {
            final sample = pcmChunk[i] | (pcmChunk[i + 1] << 8);
            samples
                .add(sample > 32767 ? sample - 65536 : sample); // signed 16-bit
          }
          _decoder.processPcmChunk(samples);
        },
        onError: (_) {},
        cancelOnError: false,
      );

      _active = true;
      // Mark RX audio in use so TX beep/both cannot start (reverse interlock).
      AudioSessionMutex.instance.lockRxAudio();
      return const MicrophoneStartOk();
    } catch (_) {
      await _cleanup();
      return const MicrophoneStartFailed(
        MicrophoneStartError.unavailable,
        'Microphone unavailable. Check hardware and try again.',
      );
    }
  }

  @override
  Future<void> stop() async {
    _active = false;
    await _cleanup();
  }

  @override
  Future<void> dispose() async {
    await stop();
    try {
      await _recorder?.dispose();
    } catch (_) {}
    _recorder = null;
    await _decoder.dispose();
  }

  /// Forwards sensitivity adjustment to [AudioDecoderService].
  /// Safe to call at any time, including while recording.
  void setSensitivity(double value) => _decoder.setSensitivity(value);

  bool get isActive => _active;

  Future<void> _cleanup() async {
    try {
      await _pcmSubscription?.cancel();
      _pcmSubscription = null;
      final recorder = _recorder;
      if (recorder != null && await recorder.isRecording()) {
        await recorder.stop();
      }
    } catch (_) {}
    // Always release reverse interlock so TX beep can resume.
    AudioSessionMutex.instance.unlockRxAudio();
    _active = false;
  }
}
