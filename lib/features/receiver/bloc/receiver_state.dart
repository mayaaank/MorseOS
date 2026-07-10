import 'package:camera/camera.dart';
import 'package:equatable/equatable.dart';
import '../models/receiver_state_model.dart';

class ReceiverState extends Equatable {
  final ReceiverStateModel model;

  /// CameraController for CameraPreview in light mode.
  /// Null when mode is audio or status is idle/stopped.
  final CameraController? cameraController;

  /// Direct reference to the waveform data stream from AudioDecoderService.
  /// Consumed by AudioWaveformWidget without going through BLoC state emissions.
  /// Null when mode is light or status is idle/stopped.
  /// Equatable ignores this field (streams are not equatable by value).
  final Stream<List<double>>? waveformStream;

  const ReceiverState({
    required this.model,
    this.cameraController,
    this.waveformStream,
  });

  factory ReceiverState.initial() => const ReceiverState(
    model:            ReceiverStateModel(),
    cameraController: null,
    waveformStream:   null,
  );

  ReceiverState copyWith({
    ReceiverStateModel?  model,
    CameraController?    cameraController,
    Stream<List<double>>? waveformStream,
    bool                 clearCamera  = false,
    bool                 clearWaveform = false,
  }) {
    return ReceiverState(
      model:            model            ?? this.model,
      cameraController: clearCamera
          ? null
          : (cameraController ?? this.cameraController),
      waveformStream:   clearWaveform
          ? null
          : (waveformStream ?? this.waveformStream),
    );
  }

  // waveformStream intentionally excluded from props — Stream equality
  // is reference-based and would cause unnecessary rebuilds.
  @override
  List<Object?> get props => [model, cameraController];
}
