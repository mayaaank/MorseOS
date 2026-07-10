import 'dart:math' as math;
import 'dart:typed_data';

/// Result of processing one PCM window through the Goertzel algorithm.
///
/// [magnitude]     — energy at the target frequency (700Hz). Higher = stronger tone.
/// [totalEnergy]   — total RMS energy of the window. Used for spectral ratio.
/// [spectralRatio] — magnitude / totalEnergy. A genuine 700Hz tone has a high
///                   ratio (energy concentrated at one frequency). Broadband noise
///                   has a low ratio even when absolute energy is high.
///                   Range: 0.0 – 1.0 (clamped).
/// [isTonePresent] — true when both magnitude and spectralRatio exceed their
///                   respective thresholds. The primary output consumed by
///                   [AudioDecoderService].
class GoertzelResult {
  final double magnitude;
  final double totalEnergy;
  final double spectralRatio;
  final bool   isTonePresent;

  const GoertzelResult({
    required this.magnitude,
    required this.totalEnergy,
    required this.spectralRatio,
    required this.isTonePresent,
  });

  /// Confidence score 0.0–1.0 for the tone presence indicator in the UI.
  /// Derived from spectralRatio, clamped and normalised.
  double get confidence => spectralRatio.clamp(0.0, 1.0);
}

/// Pure Dart implementation of the Goertzel algorithm for single-frequency
/// tone detection.
///
/// Goertzel is O(N) per window and requires no FFT library. It is the correct
/// choice for detecting a single known frequency (700Hz) in a PCM stream.
///
/// Usage:
///   final processor = GoertzelProcessor();
///   final result = processor.process(float64Samples);
///   if (result.isTonePresent) { ... }
class GoertzelProcessor {
  // ── Constants ──────────────────────────────────────────────────────────────

  /// PCM sample rate in Hz. Must match MicrophoneService configuration.
  static const int sampleRate = 44100;

  /// Number of samples per processing window.
  /// 882 samples at 44100Hz = 20ms window.
  /// Balances frequency resolution (~50Hz bins) with processing latency.
  static const int windowSize = 882;

  /// Target detection frequency in Hz.
  static const double targetFrequency = 700.0;

  /// Goertzel frequency bin index.
  /// k = round(windowSize * targetFrequency / sampleRate)
  ///   = round(882 * 700 / 44100) = round(14.0) = 14
  static const int k = 14;

  // ── Precomputed Goertzel coefficients ─────────────────────────────────────
  // Computed once at construction, not per window.

  late final double _coefficient;
  late final double _cosine;
  late final double _sine;

  /// Magnitude threshold. Windows with magnitude below this are classified
  /// as silent/noise even if spectralRatio is high.
  /// Calibrated adaptively by [AudioDecoderService]; this is the initial value.
  double magnitudeThreshold;

  /// Spectral ratio threshold. Windows below this are broadband noise.
  /// A genuine 700Hz tone typically achieves ratio > 0.35.
  static const double spectralRatioThreshold = 0.25;

  GoertzelProcessor({this.magnitudeThreshold = 500.0}) {
    final omega = 2.0 * math.pi * k / windowSize;
    _cosine      = math.cos(omega);
    _sine        = math.sin(omega);
    _coefficient = 2.0 * _cosine;
  }

  /// Process one window of [windowSize] PCM samples.
  ///
  /// [samples] must be a [Float64List] of length [windowSize] with values
  /// normalised to the range [-1.0, 1.0]. See [AudioDecoderService] for
  /// the Int16 → Float64 conversion.
  ///
  /// Returns a [GoertzelResult] with magnitude, energy, ratio, and detection.
  GoertzelResult process(Float64List samples) {
    assert(samples.length == windowSize,
        'GoertzelProcessor.process: expected $windowSize samples, '
        'got ${samples.length}');

    // ── Goertzel IIR filter ─────────────────────────────────────────────────
    double s0 = 0.0;
    double s1 = 0.0;
    double s2 = 0.0;
    double energyAccum = 0.0;

    for (int i = 0; i < windowSize; i++) {
      final x = samples[i];
      s0 = x + _coefficient * s1 - s2;
      s2 = s1;
      s1 = s0;
      energyAccum += x * x;
    }

    // ── Magnitude of the DFT bin at frequency k ─────────────────────────────
    // power = s1² + s2² - s1*s2*coefficient
    final power    = s1 * s1 + s2 * s2 - s1 * s2 * _coefficient;
    final magnitude = math.sqrt(power.abs());

    // ── RMS energy of the whole window ─────────────────────────────────────
    final totalEnergy = math.sqrt(energyAccum / windowSize);

    // ── Spectral ratio ──────────────────────────────────────────────────────
    // Ratio of tone energy to total window energy.
    // Prevents broadband noise from triggering tone detection.
    final spectralRatio = totalEnergy > 0
        ? (magnitude / (totalEnergy * windowSize + 1e-10)).clamp(0.0, 1.0)
        : 0.0;

    final isTonePresent = magnitude      >= magnitudeThreshold &&
                          spectralRatio  >= spectralRatioThreshold;

    return GoertzelResult(
      magnitude:     magnitude,
      totalEnergy:   totalEnergy,
      spectralRatio: spectralRatio,
      isTonePresent: isTonePresent,
    );
  }
}
