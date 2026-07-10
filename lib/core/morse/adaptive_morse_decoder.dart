import '../constants/morse_constants.dart';

// ── Sealed output type ────────────────────────────────────────────────────────

sealed class DecoderOutput {
  const DecoderOutput();
}

final class SymbolAppended extends DecoderOutput {
  final String fragment;
  SymbolAppended(this.fragment);
}

final class LetterCommitted extends DecoderOutput {
  final String letter;
  LetterCommitted(this.letter);
}

final class WordCommitted extends DecoderOutput {
  WordCommitted();
}

final class WordCommittedWithLetter extends DecoderOutput {
  final String letter;
  WordCommittedWithLetter(this.letter);
}

final class DecoderIdle extends DecoderOutput {
  DecoderIdle();
}

// ── AdaptiveMorseDecoder ──────────────────────────────────────────────────────

/// Channel-agnostic Morse timing state machine with EMA recalibration,
/// confidence tracking, and VVV calibration sequence support.
class AdaptiveMorseDecoder {
  String _fragment    = '';
  int    _adaptiveDotMs = MorseDecoderThresholds.dotDashBoundary;
  bool   _calibrated  = false;

  // ── EMA recalibration (Phase 3) ───────────────────────────────────────────
  // After initial calibration, subsequent dot pulses update _adaptiveDotMs
  // via exponential moving average. α=0.15 means each new measurement has
  // 15% weight — slow enough to reject outliers, fast enough to track drift.
  static const double _emaAlpha = 0.15;

  // ── Confidence tracking (Phase 3) ─────────────────────────────────────────
  // Rises by 0.08 per correct symbol (known char), decays by 0.15 per unknown.
  // Clamped to [0.0, 1.0]. Starts at 0 and rises once calibration settles.
  double _confidence = 0.0;
  static const double _confidenceRisePerSymbol  = 0.08;
  static const double _confidenceDecayPerUnknown = 0.15;
  static const double _confidenceDecayPerIdle   = 0.02;

  // ── Calibration mode (Phase 4) ────────────────────────────────────────────
  // When _calibrationMode is true, the decoder watches for the V character
  // (···─ = dot dot dot dash) and collects dot-unit measurements from each
  // dot pulse. After [_calibrationTarget] V characters, it fires
  // [onCalibrationComplete] with the averaged dot-unit estimate.
  bool _calibrationMode     = false;
  int  _calibrationProgress = 0;
  static const int _calibrationTarget = 3;

  // Dot measurements collected during calibration
  final List<int> _calibrationDotSamples = [];

  // Callbacks for calibration events — set by ReceiverBloc
  void Function(int progress)? onCalibrationProgress;
  void Function(int dotMs)?    onCalibrationComplete;

  // ── Public API ─────────────────────────────────────────────────────────────

  String get currentFragment => _fragment;

  /// Current decoder confidence 0.0–1.0.
  /// 0.0 = uncalibrated or many unknown sequences.
  /// 1.0 = well-calibrated, clean signal, all symbols recognised.
  double get decoderConfidence => _confidence;

  bool get isCalibrated => _calibrated;

  /// Process a completed signal state transition.
  DecoderOutput processTransition({
    required bool wasOn,
    required int  durationMs,
  }) {
    return wasOn
        ? _processOnPulse(durationMs)
        : _processOffGap(durationMs);
  }

  DecoderOutput _processOnPulse(int durationMs) {
    final isDot = durationMs < _adaptiveDotMs * 2;

    if (isDot && durationMs >= 20) {
      if (!_calibrated) {
        // Initial calibration from first dot
        _adaptiveDotMs = durationMs;
        _calibrated    = true;
      } else {
        // EMA recalibration — continuous adaptation to sender speed drift
        _adaptiveDotMs = (_adaptiveDotMs * (1.0 - _emaAlpha) +
                          durationMs      * _emaAlpha).round();
      }

      // Collect dot sample for calibration mode
      if (_calibrationMode) {
        _calibrationDotSamples.add(durationMs);
      }
    }

    _fragment += isDot ? '.' : '-';
    return SymbolAppended(_fragment);
  }

  DecoderOutput _processOffGap(int durationMs) {
    final symbolGapMax = (_adaptiveDotMs * MorseTimings.symbolGapRatio * 2).round();
    final letterGapMax = (_adaptiveDotMs *
        (MorseTimings.letterGapRatio + MorseTimings.wordGapRatio) / 2).round();

    if (durationMs <= symbolGapMax) {
      _confidence = (_confidence - _confidenceDecayPerIdle).clamp(0.0, 1.0);
      return DecoderIdle();
    }

    if (durationMs <= letterGapMax) {
      return _commitLetter();
    }

    if (_fragment.isNotEmpty) {
      final letter = kMorseToChar[_fragment] ?? '?';
      _updateConfidence(letter);
      _checkCalibrationProgress(letter);
      _fragment = '';
      return WordCommittedWithLetter(letter);
    }
    return WordCommitted();
  }

  DecoderOutput _commitLetter() {
    if (_fragment.isEmpty) return DecoderIdle();
    final letter = kMorseToChar[_fragment] ?? '?';
    _updateConfidence(letter);
    _checkCalibrationProgress(letter);
    _fragment = '';
    return LetterCommitted(letter);
  }

  void _updateConfidence(String letter) {
    if (letter == '?') {
      _confidence = (_confidence - _confidenceDecayPerUnknown).clamp(0.0, 1.0);
    } else {
      _confidence = (_confidence + _confidenceRisePerSymbol).clamp(0.0, 1.0);
    }
  }

  // ── Calibration mode helpers (Phase 4) ────────────────────────────────────

  /// Check if [letter] is V (···─) and update calibration progress.
  void _checkCalibrationProgress(String letter) {
    if (!_calibrationMode) return;
    if (letter != 'V') return;

    _calibrationProgress++;
    onCalibrationProgress?.call(_calibrationProgress);

    if (_calibrationProgress >= _calibrationTarget) {
      _finishCalibration();
    }
  }

  void _finishCalibration() {
    if (_calibrationDotSamples.isEmpty) return;

    // Average the collected dot samples from V sequences
    final avgDot = _calibrationDotSamples.reduce((a, b) => a + b) ~/
        _calibrationDotSamples.length;

    _adaptiveDotMs    = avgDot;
    _calibrated       = true;
    _calibrationMode  = false;
    _confidence       = 0.5; // reset to moderate confidence after calibration

    onCalibrationComplete?.call(avgDot);
  }

  /// Enable calibration mode. The decoder will watch for V characters
  /// and collect dot timing data. After 3 V characters, [onCalibrationComplete]
  /// is called with the measured dot-unit duration in ms.
  void startCalibrationMode() {
    _calibrationMode      = true;
    _calibrationProgress  = 0;
    _calibrationDotSamples.clear();
    _fragment             = '';
    // Do NOT reset _adaptiveDotMs — keep current estimate as starting point
  }

  /// Flush any in-progress letter. Call when scanning stops.
  DecoderOutput flush() {
    if (_fragment.isEmpty) return DecoderIdle();
    return _commitLetter();
  }

  /// Full reset including adaptive calibration and confidence.
  void reset() {
    _fragment             = '';
    _adaptiveDotMs        = MorseDecoderThresholds.dotDashBoundary;
    _calibrated           = false;
    _confidence           = 0.0;
    _calibrationMode      = false;
    _calibrationProgress  = 0;
    _calibrationDotSamples.clear();
  }
}
