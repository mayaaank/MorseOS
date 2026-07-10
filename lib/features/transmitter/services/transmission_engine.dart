import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../core/hardware/audio_session_mutex.dart';
import '../models/transmission_mode.dart';
import 'torch_service.dart';
import 'audio_service.dart';

typedef SignalProgressCallback = void Function(int completed);
typedef SleepFn = Future<void> Function(int ms);

/// Hardware-agnostic transmission control surface.
///
/// Production uses [TransmissionEngine]; tests inject a fake implementation
/// so BLoC state transitions can run without torch/audio plugins.
abstract class TransmissionController {
  void pause();
  void resume();
  void cancel();

  Future<void> transmit({
    required List<(bool on, int ms)> signals,
    required TransmissionMode mode,
    required SignalProgressCallback onProgress,
  });
}

class TransmissionEngine implements TransmissionController {
  final TorchService _torch;
  final AudioService _audio;
  final SleepFn _sleepFn;

  /// Optional [sleep] injects delay (used by tests to sample mutex mid-gap).
  TransmissionEngine(this._torch, this._audio, {SleepFn? sleep})
      : _sleepFn = sleep ??
            ((ms) => Future<void>.delayed(Duration(milliseconds: ms)));

  bool _cancelled = false;
  bool _paused    = false;
  Completer<void>? _pauseCompleter;

  @override
  void pause()  {
    _paused = true;
    _pauseCompleter = Completer<void>();
  }

  @override
  void resume() {
    _paused = false;
    _pauseCompleter?.complete();
    _pauseCompleter = null;
  }

  @override
  void cancel() {
    _cancelled = true;
    resume(); // unblock any awaiting pause
  }

  @override
  Future<void> transmit({
    required List<(bool on, int ms)> signals,
    required TransmissionMode mode,
    required SignalProgressCallback onProgress,
  }) async {
    final needsAudio =
        mode == TransmissionMode.beep || mode == TransmissionMode.both;
    // Reverse interlock: refuse audio TX while mic RX holds the session.
    if (needsAudio && AudioSessionMutex.instance.isRxAudioActive) {
      return;
    }

    _cancelled = false;
    _paused    = false;

    for (int i = 0; i < signals.length; i++) {
      if (_cancelled) break;

      // Wait if paused
      while (_paused) {
        await _pauseCompleter!.future;
        if (_cancelled) break;
      }
      if (_cancelled) break;

      final (on, ms) = signals[i];

      if (on) {
        await _activate(mode, ms);
      } else {
        await _deactivate(mode);
        await _sleep(ms);
      }

      onProgress(i + 1);
    }

    // Always ensure hardware is OFF after done or cancelled
    await _deactivate(mode);
  }

  Future<void> _activate(TransmissionMode mode, int ms) async {
    final needsAudio =
        mode == TransmissionMode.beep || mode == TransmissionMode.both;
    // Hold the shared audio session only while a tone is actually sounding
    // so OFF gaps between symbols do not block the microphone.
    if (needsAudio) AudioSessionMutex.instance.lockTxAudio();
    try {
      switch (mode) {
        case TransmissionMode.torch:
          await _torch.on();
          await _sleep(ms);
          await _torch.off();
        case TransmissionMode.beep:
          await _audio.beep(ms);
          await Future.delayed(Duration(milliseconds: ms));
        case TransmissionMode.both:
          await Future.wait([
            Future(() async {
              await _torch.on();
              await _sleep(ms);
              await _torch.off();
            }),
            _audio.beep(ms).then((_) =>
                Future.delayed(Duration(milliseconds: ms))),
          ]);
      }
    } finally {
      if (needsAudio) AudioSessionMutex.instance.unlockTxAudio();
    }
  }

  Future<void> _deactivate(TransmissionMode mode) async {
    if (mode == TransmissionMode.torch || mode == TransmissionMode.both) {
      await _torch.off();
    }
    if (mode == TransmissionMode.beep || mode == TransmissionMode.both) {
      await _audio.stop();
    }
  }

  Future<void> _sleep(int ms) => _sleepFn(ms);
}
