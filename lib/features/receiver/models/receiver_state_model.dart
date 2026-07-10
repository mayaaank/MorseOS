import 'receiver_mode.dart';

enum ReceiverStatus { idle, scanning, stopped }

/// Immutable data class for all receiver runtime state.
class ReceiverStateModel {
  final ReceiverStatus status;
  final ReceiverMode   activeMode;
  final String         currentMorseFragment;
  final String         currentWord;
  final List<String>   committedWords;
  final double         signalLevel;
  final bool           signalIsOn;

  /// Goertzel spectral ratio 0.0–1.0 for tone confidence indicator.
  final double toneConfidence;

  /// Decoder calibration confidence 0.0–1.0 (Phase 3).
  /// How reliable the current dot-unit estimate is.
  final double decoderConfidence;

  /// Noise sensitivity threshold 0.0–1.0 for the sensitivity slider (Phase 3).
  /// 0.0 = most sensitive, 1.0 = most strict.
  final double noiseThreshold;

  final String statusMessage;

  // ── Phase 4 calibration fields ────────────────────────────────────────────

  /// True while VVV calibration mode is active.
  final bool   isCalibrating;

  /// Number of V characters decoded during calibration (0–3).
  final int    calibrationProgress;

  /// Human-readable speed label after calibration complete.
  /// e.g. "~1.2x · 100ms/dot". Empty before calibration.
  final String detectedSpeedLabel;

  const ReceiverStateModel({
    this.status               = ReceiverStatus.idle,
    this.activeMode           = ReceiverMode.light,
    this.currentMorseFragment = '',
    this.currentWord          = '',
    this.committedWords       = const [],
    this.signalLevel          = 0.0,
    this.signalIsOn           = false,
    this.toneConfidence       = 0.0,
    this.decoderConfidence    = 0.0,
    this.noiseThreshold       = 0.5,
    this.statusMessage        = 'READY',
    this.isCalibrating        = false,
    this.calibrationProgress  = 0,
    this.detectedSpeedLabel   = '',
  });

  String get fullDecodedText {
    final parts = <String>[
      ...committedWords,
      if (currentWord.isNotEmpty) currentWord,
    ];
    return parts.join(' ');
  }

  bool get hasContent => committedWords.isNotEmpty || currentWord.isNotEmpty;

  ReceiverStateModel copyWith({
    ReceiverStatus? status,
    ReceiverMode?   activeMode,
    String?         currentMorseFragment,
    String?         currentWord,
    List<String>?   committedWords,
    double?         signalLevel,
    bool?           signalIsOn,
    double?         toneConfidence,
    double?         decoderConfidence,
    double?         noiseThreshold,
    String?         statusMessage,
    bool?           isCalibrating,
    int?            calibrationProgress,
    String?         detectedSpeedLabel,
  }) {
    return ReceiverStateModel(
      status:               status               ?? this.status,
      activeMode:           activeMode           ?? this.activeMode,
      currentMorseFragment: currentMorseFragment ?? this.currentMorseFragment,
      currentWord:          currentWord          ?? this.currentWord,
      committedWords:       committedWords        ?? this.committedWords,
      signalLevel:          signalLevel          ?? this.signalLevel,
      signalIsOn:           signalIsOn           ?? this.signalIsOn,
      toneConfidence:       toneConfidence       ?? this.toneConfidence,
      decoderConfidence:    decoderConfidence    ?? this.decoderConfidence,
      noiseThreshold:       noiseThreshold       ?? this.noiseThreshold,
      statusMessage:        statusMessage        ?? this.statusMessage,
      isCalibrating:        isCalibrating        ?? this.isCalibrating,
      calibrationProgress:  calibrationProgress  ?? this.calibrationProgress,
      detectedSpeedLabel:   detectedSpeedLabel   ?? this.detectedSpeedLabel,
    );
  }
}
