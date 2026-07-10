import 'package:morseos/features/transmitter/models/transmission_mode.dart';
import 'package:morseos/features/transmitter/services/transmission_engine.dart';

/// In-memory [TransmissionController] for BLoC unit tests.
///
/// Immediately reports progress for every signal without sleeping or touching
/// device hardware.
class FakeTransmissionController implements TransmissionController {
  bool paused = false;
  bool cancelled = false;
  int transmitCalls = 0;
  int pauseCalls = 0;
  int resumeCalls = 0;
  int cancelCalls = 0;
  List<(bool on, int ms)> lastSignals = const [];
  TransmissionMode? lastMode;

  @override
  void pause() {
    paused = true;
    pauseCalls++;
  }

  @override
  void resume() {
    paused = false;
    resumeCalls++;
  }

  @override
  void cancel() {
    cancelled = true;
    cancelCalls++;
    paused = false;
  }

  @override
  Future<void> transmit({
    required List<(bool on, int ms)> signals,
    required TransmissionMode mode,
    required SignalProgressCallback onProgress,
  }) async {
    transmitCalls++;
    lastSignals = List<(bool, int)>.from(signals);
    lastMode = mode;
    cancelled = false;

    for (int i = 0; i < signals.length; i++) {
      if (cancelled) break;
      onProgress(i + 1);
    }
  }
}
