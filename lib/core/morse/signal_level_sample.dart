/// Meter sample from a [SignalSource]: normalized level plus optional confidence.
///
/// [confidence] is Goertzel spectral ratio in audio mode (0–1).
/// Light/camera mode always reports [confidence] = 0.0 (binary hysteresis only).
class SignalLevelSample {
  final double level;
  final double confidence;

  const SignalLevelSample({
    required this.level,
    this.confidence = 0.0,
  });
}
