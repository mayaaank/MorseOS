import 'package:morseos/features/transmitter/services/audio_service.dart';
import 'package:morseos/features/transmitter/services/torch_service.dart';

/// No-op torch for unit tests (never touches the platform plugin).
class FakeTorchService extends TorchService {
  int onCalls = 0;
  int offCalls = 0;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<void> on() async {
    onCalls++;
  }

  @override
  Future<void> off() async {
    offCalls++;
  }
}

/// No-op tone player. Requires [AudioService] lazy player init so construction
/// does not create a platform [AudioPlayer].
class FakeAudioService extends AudioService {
  int beepCalls = 0;
  int stopCalls = 0;
  final List<int> beepDurations = [];

  /// Optional hook invoked while [beep] is "playing" (before return).
  void Function()? onBeepActive;

  @override
  Future<void> beep(int durationMs) async {
    beepCalls++;
    beepDurations.add(durationMs);
    onBeepActive?.call();
  }

  @override
  Future<void> stop() async {
    stopCalls++;
  }

  @override
  Future<void> dispose() async {}
}
