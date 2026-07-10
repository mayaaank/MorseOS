/// Outcome of attempting to open the microphone stream.
sealed class MicrophoneStartResult {
  const MicrophoneStartResult();

  bool get isSuccess => this is MicrophoneStartOk;
}

final class MicrophoneStartOk extends MicrophoneStartResult {
  const MicrophoneStartOk();
}

enum MicrophoneStartError {
  /// TX audio session holds the shared mutex (feedback prevention).
  mutexHeld,

  /// Runtime mic permission denied or restricted.
  permissionDenied,

  /// Recorder failed for any other reason.
  unavailable,
}

final class MicrophoneStartFailed extends MicrophoneStartResult {
  final MicrophoneStartError error;
  final String message;

  const MicrophoneStartFailed(this.error, this.message);
}
