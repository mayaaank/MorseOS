import 'package:equatable/equatable.dart';
import '../models/receiver_mode.dart';

abstract class ReceiverEvent extends Equatable {
  const ReceiverEvent();

  @override
  List<Object?> get props => [];
}

// ── User-dispatched ──────────────────────────────────────────────────────────

class ScanStarted extends ReceiverEvent {
  const ScanStarted();
}

class ScanStopped extends ReceiverEvent {
  const ScanStopped();
}

class DecodingReset extends ReceiverEvent {
  const DecodingReset();
}

class ReceiverModeChanged extends ReceiverEvent {
  final ReceiverMode mode;
  const ReceiverModeChanged(this.mode);

  @override
  List<Object?> get props => [mode];
}

/// User adjusted the noise sensitivity slider (audio mode only).
/// [value] is 0.0–1.0 (0 = most sensitive, 1 = most strict).
class AudioSensitivityChanged extends ReceiverEvent {
  final double value;
  const AudioSensitivityChanged(this.value);

  @override
  List<Object?> get props => [value];
}

/// User tapped the Calibrate button while scanning.
/// Starts VVV calibration sequence mode in [AdaptiveMorseDecoder].
class CalibrationStarted extends ReceiverEvent {
  const CalibrationStarted();
}

// ── Internal — dispatched from service/decoder callbacks ─────────────────────

class InternalFrameAnalysed extends ReceiverEvent {
  final double brightness;
  final double confidence;

  const InternalFrameAnalysed({
    required this.brightness,
    this.confidence = 0.0,
  });

  @override
  List<Object?> get props => [brightness, confidence];
}

class InternalSymbolAppended extends ReceiverEvent {
  final String fragment;
  const InternalSymbolAppended(this.fragment);

  @override
  List<Object?> get props => [fragment];
}

class InternalLetterCommitted extends ReceiverEvent {
  final String letter;
  const InternalLetterCommitted(this.letter);

  @override
  List<Object?> get props => [letter];
}

class InternalWordCommitted extends ReceiverEvent {
  const InternalWordCommitted();
}

class InternalWordCommittedWithLetter extends ReceiverEvent {
  final String letter;
  const InternalWordCommittedWithLetter(this.letter);

  @override
  List<Object?> get props => [letter];
}

class InternalCameraError extends ReceiverEvent {
  final String message;
  const InternalCameraError(this.message);

  @override
  List<Object?> get props => [message];
}

class InternalAudioError extends ReceiverEvent {
  final String message;
  const InternalAudioError(this.message);

  @override
  List<Object?> get props => [message];
}

/// Fired by [AdaptiveMorseDecoder.onCalibrationProgress] callback.
/// [progress] is 0–3 (number of V characters successfully decoded).
class InternalCalibrationProgress extends ReceiverEvent {
  final int progress;
  const InternalCalibrationProgress(this.progress);

  @override
  List<Object?> get props => [progress];
}

/// Fired by [AdaptiveMorseDecoder.onCalibrationComplete] callback.
/// [dotMs] is the measured dot-unit duration in milliseconds.
class InternalCalibrationComplete extends ReceiverEvent {
  final int dotMs;
  const InternalCalibrationComplete(this.dotMs);

  @override
  List<Object?> get props => [dotMs];
}
