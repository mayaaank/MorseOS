import 'dart:async';
import 'dart:typed_data';
import '../../../core/morse/signal_level_sample.dart';
import '../../../core/morse/signal_sample.dart';
import 'goertzel_processor.dart';

/// Orchestrates the audio signal processing pipeline.
///
/// Phase 3 improvements over Phase 2:
///   - Spectral ratio used as a secondary gate (not just magnitude)
///   - Robust ON/OFF separated noise floor tracking
///   - Activity timeout (5s silence → 80% CPU reduction)
///   - External sensitivity control via [setSensitivity]
class AudioDecoderService {
  static const int kSampleRate = GoertzelProcessor.sampleRate;

  final GoertzelProcessor _goertzel = GoertzelProcessor();

  // ── Stream controllers ────────────────────────────────────────────────────
  final StreamController<SignalSample> _signalController =
      StreamController<SignalSample>.broadcast();
  final StreamController<SignalLevelSample> _signalLevelController =
      StreamController<SignalLevelSample>.broadcast();
  final StreamController<List<double>> _waveformController =
      StreamController<List<double>>.broadcast();

  // ── PCM accumulation ──────────────────────────────────────────────────────
  final Float64List _windowBuffer = Float64List(GoertzelProcessor.windowSize);
  int _windowFillCount = 0;

  // ── Adaptive calibration ──────────────────────────────────────────────────
  static const int    _calibrationWindows  = 10;
  static const double _thresholdMultiplier = 3.0;
  int    _calibrationCount  = 0;
  double _noiseMagnitudeSum = 0.0;
  bool   _calibrated        = false;

  // ── Noise floor — separate ON/OFF tracking (Phase 3) ─────────────────────
  // Only OFF-frame RMS contributes to noise floor estimate.
  // This prevents the tone itself from raising the gate threshold.
  double _noiseFloorRms     = 0.02;
  static const double _noiseEmaAlpha    = 0.03;
  static const double _rmsGateMultiplier = 2.0;

  // ── Spectral ratio sensitivity (Phase 3) ─────────────────────────────────
  // Default 0.25. User-adjustable via setSensitivity(0.0–1.0).
  // Lower = more sensitive (more false positives in noise).
  // Higher = stricter (misses weak signals).
  double _spectralRatioThreshold = GoertzelProcessor.spectralRatioThreshold;

  // ── Debounce state ────────────────────────────────────────────────────────
  static const int _debounceOnCount  = 2;
  static const int _debounceOffCount = 3;
  bool _currentState     = false;
  int  _consecutiveOn    = 0;
  int  _consecutiveOff   = 0;
  int  _stateStartMs     = 0;

  // ── Activity timeout (Phase 3) ────────────────────────────────────────────
  // After [_activityTimeoutMs] of silence, reduce processing to 20%.
  static const int _activityTimeoutMs = 5000;
  int  _lastActivityMs   = 0;
  bool _inLowPowerMode   = false;
  int  _lowPowerSkipCount = 0;
  static const int _lowPowerSkipTarget = 4; // process 1 in 5 windows

  // ── Public streams ────────────────────────────────────────────────────────
  Stream<SignalSample> get signalStream => _signalController.stream;
  Stream<SignalLevelSample> get signalLevelStream =>
      _signalLevelController.stream;
  Stream<List<double>> get waveformStream => _waveformController.stream;

  // ── Sensitivity control (Phase 3) ─────────────────────────────────────────
  /// [value] 0.0–1.0 maps to spectral ratio threshold 0.10–0.50.
  /// 0.0 = most sensitive (lowest threshold, picks up weaker signals).
  /// 1.0 = most strict (highest threshold, rejects more noise).
  void setSensitivity(double value) {
    _spectralRatioThreshold = 0.10 + (value.clamp(0.0, 1.0) * 0.40);
  }

  // ── PCM input ─────────────────────────────────────────────────────────────
  void processPcmChunk(List<int> samples) {
    for (final rawSample in samples) {
      _windowBuffer[_windowFillCount] = rawSample / 32768.0;
      _windowFillCount++;
      if (_windowFillCount == GoertzelProcessor.windowSize) {
        _processWindow();
        _windowFillCount = 0;
      }
    }
  }

  void _processWindow() {
    final now = DateTime.now().millisecondsSinceEpoch;

    // ── Activity timeout: low-power mode (Phase 3) ────────────────────────
    if (_inLowPowerMode) {
      _lowPowerSkipCount++;
      if (_lowPowerSkipCount < _lowPowerSkipTarget) return;
      _lowPowerSkipCount = 0;
    }

    // ── Waveform snapshot (downsample to 100 points for UI) ───────────────
    if (!_waveformController.isClosed) {
      final step = GoertzelProcessor.windowSize ~/ 100;
      final waveform = List<double>.generate(
          100, (i) => _windowBuffer[i * step].clamp(-1.0, 1.0));
      _waveformController.add(waveform);
    }

    // ── RMS energy ────────────────────────────────────────────────────────
    double sumSq = 0.0;
    for (int i = 0; i < GoertzelProcessor.windowSize; i++) {
      sumSq += _windowBuffer[i] * _windowBuffer[i];
    }
    final rmsEnergy = sumSq / GoertzelProcessor.windowSize;
    final level = (rmsEnergy * 10).clamp(0.0, 1.0);

    // ── Activity detection ────────────────────────────────────────────────
    final isActive = rmsEnergy > _noiseFloorRms * _rmsGateMultiplier;

    if (isActive) {
      _lastActivityMs  = now;
      _inLowPowerMode  = false;
      _lowPowerSkipCount = 0;
    } else {
      // Update noise floor from confirmed-silent windows (Phase 3 improvement)
      if (!_currentState) {
        _noiseFloorRms = _noiseFloorRms * (1.0 - _noiseEmaAlpha) +
                         rmsEnergy      * _noiseEmaAlpha;
      }

      // Check for activity timeout
      if (!_inLowPowerMode &&
          _lastActivityMs > 0 &&
          (now - _lastActivityMs) > _activityTimeoutMs) {
        _inLowPowerMode = true;
      }

      _emitLevel(level, confidence: 0.0);
      _applyDebounce(false, now);
      return;
    }

    // ── Goertzel tone detection ───────────────────────────────────────────
    final result = _goertzel.process(_windowBuffer);

    // Push level + spectral-ratio confidence for the tone confidence UI.
    _emitLevel(level, confidence: result.confidence);

    // ── Adaptive magnitude threshold calibration ──────────────────────────
    if (!_calibrated && !result.isTonePresent) {
      _noiseMagnitudeSum += result.magnitude;
      _calibrationCount++;
      if (_calibrationCount >= _calibrationWindows) {
        final avgNoise = _noiseMagnitudeSum / _calibrationWindows;
        _goertzel.magnitudeThreshold = avgNoise * _thresholdMultiplier;
        _calibrated = true;
      }
    }

    // ── Dual gate: magnitude AND spectral ratio (Phase 3) ─────────────────
    // A window must pass BOTH thresholds to be classified as tone-present.
    // This prevents broadband noise (high magnitude, low ratio) from
    // triggering false positives.
    final isTone = result.magnitude >= _goertzel.magnitudeThreshold &&
                   result.spectralRatio >= _spectralRatioThreshold;

    _applyDebounce(isTone, now);
  }

  void _emitLevel(double level, {required double confidence}) {
    if (_signalLevelController.isClosed) return;
    _signalLevelController.add(SignalLevelSample(
      level: level,
      confidence: confidence.clamp(0.0, 1.0),
    ));
  }

  void _applyDebounce(bool rawIsOn, int now) {
    if (rawIsOn) {
      _consecutiveOn++;
      _consecutiveOff = 0;
    } else {
      _consecutiveOff++;
      _consecutiveOn = 0;
    }

    // OFF → ON transition
    if (!_currentState && _consecutiveOn >= _debounceOnCount) {
      final duration = _stateStartMs > 0 ? now - _stateStartMs : 0;
      if (duration > 0 && !_signalController.isClosed) {
        _signalController.add(SignalSample(
          isHigh:      false, // the OFF state just ended
          durationMs:  duration,
          timestampMs: now,
        ));
      }
      _currentState  = true;
      _stateStartMs  = now;
      _consecutiveOn = 0;
    }

    // ON → OFF transition
    else if (_currentState && _consecutiveOff >= _debounceOffCount) {
      final duration = _stateStartMs > 0 ? now - _stateStartMs : 0;
      if (duration > 0 && !_signalController.isClosed) {
        _signalController.add(SignalSample(
          isHigh:      true,  // the ON state just ended
          durationMs:  duration,
          timestampMs: now,
        ));
      }
      _currentState   = false;
      _stateStartMs   = now;
      _consecutiveOff = 0;
    }
  }

  void reset() {
    _windowFillCount     = 0;
    _calibrationCount    = 0;
    _noiseMagnitudeSum   = 0.0;
    _calibrated          = false;
    _currentState        = false;
    _consecutiveOn       = 0;
    _consecutiveOff      = 0;
    _stateStartMs        = 0;
    _noiseFloorRms       = 0.02;
    _inLowPowerMode      = false;
    _lowPowerSkipCount   = 0;
    _lastActivityMs      = 0;
    _spectralRatioThreshold = GoertzelProcessor.spectralRatioThreshold;
    _goertzel.magnitudeThreshold = 500.0;
  }

  Future<void> dispose() async {
    if (!_signalController.isClosed)      await _signalController.close();
    if (!_signalLevelController.isClosed) await _signalLevelController.close();
    if (!_waveformController.isClosed)    await _waveformController.close();
  }
}
