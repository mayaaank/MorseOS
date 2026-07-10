import 'dart:async';
import 'package:camera/camera.dart';
import '../../../core/morse/signal_level_sample.dart';
import '../../../core/morse/signal_sample.dart';
import '../../../core/morse/signal_source.dart';
import 'camera_service.dart';

class CameraSignalSource implements SignalSource {
  final CameraService _service;
  final StreamController<SignalSample> _signalController =
      StreamController.broadcast();
  final StreamController<SignalLevelSample> _signalLevelController =
      StreamController.broadcast();

  CameraSignalSource(this._service);

  CameraController? get cameraController => _service.controller;

  @override
  Stream<SignalSample> get signalStream => _signalController.stream;
  @override
  Stream<SignalLevelSample> get signalLevelStream =>
      _signalLevelController.stream;

  @override
  Future<bool> start() async {
    return _service.startScanning(
      onFrame: ({required double brightness}) {
        // Light mode: level only. Confidence stays 0 (binary hysteresis).
        _signalLevelController.add(SignalLevelSample(level: brightness));
      },
      onTransition: ({required bool wasOn, required int durationMs}) {
        _signalController.add(SignalSample(
          isHigh: wasOn,
          durationMs: durationMs,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
      },
    );
  }

  @override Future<void> stop() => _service.stopScanning();
  @override Future<void> dispose() async {
    await stop();
    await _signalController.close();
    await _signalLevelController.close();
    await _service.dispose();
  }
}
