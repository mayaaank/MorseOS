import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/morse/adaptive_morse_decoder.dart';
import '../../../core/morse/signal_level_sample.dart';
import '../../../core/morse/signal_sample.dart';
import '../../../core/morse/signal_source.dart';
import '../models/receiver_mode.dart';
import '../models/receiver_state_model.dart';
import '../services/camera_service.dart';
import '../services/camera_signal_source.dart';
import '../services/microphone_service.dart';
import '../services/microphone_start_result.dart';
import 'receiver_event.dart';
import 'receiver_state.dart';

class ReceiverBloc extends Bloc<ReceiverEvent, ReceiverState> {
  SignalSource?                     _signalSource;
  final AdaptiveMorseDecoder        _decoder = AdaptiveMorseDecoder();
  StreamSubscription<SignalSample>? _signalSubscription;
  StreamSubscription<SignalLevelSample>? _levelSubscription;

  // Reference to active MicrophoneService for sensitivity control.
  // Null when in light mode.
  MicrophoneService? _micService;

  ReceiverBloc() : super(ReceiverState.initial()) {
    _decoder.onCalibrationProgress = (progress) {
      add(InternalCalibrationProgress(progress));
    };
    _decoder.onCalibrationComplete = (dotMs) {
      add(InternalCalibrationComplete(dotMs));
    };

    on<ScanStarted>                    (_onScanStarted);
    on<ScanStopped>                    (_onScanStopped);
    on<DecodingReset>                  (_onDecodingReset);
    on<ReceiverModeChanged>            (_onModeChanged);
    on<AudioSensitivityChanged>        (_onSensitivityChanged);
    on<CalibrationStarted>             (_onCalibrationStarted);
    on<InternalFrameAnalysed>          (_onFrameAnalysed);
    on<InternalSymbolAppended>         (_onSymbolAppended);
    on<InternalLetterCommitted>        (_onLetterCommitted);
    on<InternalWordCommitted>          (_onWordCommitted);
    on<InternalWordCommittedWithLetter>(_onWordCommittedWithLetter);
    on<InternalCameraError>            (_onCameraError);
    on<InternalAudioError>             (_onAudioError);
    on<InternalCalibrationProgress>    (_onCalibrationProgress);
    on<InternalCalibrationComplete>    (_onCalibrationComplete);
  }

  // ── Scan start ─────────────────────────────────────────────────────────────

  Future<void> _onScanStarted(
    ScanStarted event,
    Emitter<ReceiverState> emit,
  ) async {
    final mode = state.model.activeMode;

    emit(state.copyWith(
      model: state.model.copyWith(
        status:        ReceiverStatus.scanning,
        statusMessage: mode == ReceiverMode.light
            ? 'OPENING CAMERA'
            : 'OPENING MICROPHONE',
      ),
    ));

    _decoder.reset();

    if (mode == ReceiverMode.light) {
      await _startLightMode(emit);
    } else {
      await _startAudioMode(emit);
    }
  }

  Future<void> _startLightMode(Emitter<ReceiverState> emit) async {
    _micService = null;
    final source = CameraSignalSource(CameraService());
    _signalSource = source;
    _subscribeToSource(source);

    final success = await source.start();
    if (!success) {
      await _cancelSubscriptions();
      _signalSource = null;
      add(const InternalCameraError(
          'Camera unavailable. Grant camera permission and try again.'));
      return;
    }

    emit(state.copyWith(
      cameraController: source.cameraController,
      clearWaveform:    true,
      model: state.model.copyWith(
        status:        ReceiverStatus.scanning,
        statusMessage: 'RX · LIGHT',
      ),
    ));
  }

  Future<void> _startAudioMode(Emitter<ReceiverState> emit) async {
    final mic = MicrophoneService();
    _micService   = mic;
    _signalSource = mic;
    _subscribeToSource(mic);

    // Apply stored sensitivity before starting
    mic.setSensitivity(state.model.noiseThreshold);

    final result = await mic.startDetailed();
    if (result is MicrophoneStartFailed) {
      await _cancelSubscriptions();
      _signalSource = null;
      _micService   = null;
      add(InternalAudioError(result.message));
      return;
    }

    emit(state.copyWith(
      clearCamera:    true,
      waveformStream: mic.waveformStream,
      model: state.model.copyWith(
        status:        ReceiverStatus.scanning,
        statusMessage: 'RX · AUDIO',
      ),
    ));
  }

  void _subscribeToSource(SignalSource source) {
    _levelSubscription = source.signalLevelStream.listen((sample) {
      add(InternalFrameAnalysed(
        brightness: sample.level,
        confidence: sample.confidence,
      ));
    });

    _signalSubscription = source.signalStream.listen((SignalSample sample) {
      final output = _decoder.processTransition(
        wasOn:      sample.isHigh,
        durationMs: sample.durationMs,
      );
      switch (output) {
        case SymbolAppended(:final fragment):
          add(InternalSymbolAppended(fragment));
        case LetterCommitted(:final letter):
          add(InternalLetterCommitted(letter));
        case WordCommitted():
          add(const InternalWordCommitted());
        case WordCommittedWithLetter(:final letter):
          add(InternalWordCommittedWithLetter(letter));
        case DecoderIdle():
          break;
      }
    });
  }

  // ── Scan stop ──────────────────────────────────────────────────────────────

  Future<void> _onScanStopped(
    ScanStopped event,
    Emitter<ReceiverState> emit,
  ) async {
    final flush = _decoder.flush();
    if (flush case LetterCommitted(:final letter)) {
      emit(state.copyWith(
        model: state.model.copyWith(
          currentWord: state.model.currentWord + letter,
        ),
      ));
    }

    await _cancelSubscriptions();
    await _signalSource?.stop();
    _signalSource = null;
    _micService   = null;

    emit(state.copyWith(
      clearCamera:   true,
      clearWaveform: true,
      model: state.model.copyWith(
        status:               ReceiverStatus.stopped,
        statusMessage:        'STOPPED',
        currentMorseFragment: '',
        signalIsOn:           false,
        signalLevel:          0.0,
        toneConfidence:       0.0,
        isCalibrating:        false,
      ),
    ));
  }

  // ── Reset ──────────────────────────────────────────────────────────────────

  void _onDecodingReset(
    DecodingReset event,
    Emitter<ReceiverState> emit,
  ) {
    _decoder.reset();
    final mode      = state.model.activeMode;
    final threshold = state.model.noiseThreshold;
    final speed     = state.model.detectedSpeedLabel;
    emit(ReceiverState.initial().copyWith(
      model: ReceiverState.initial().model.copyWith(
        activeMode:          mode,
        noiseThreshold:      threshold,
        detectedSpeedLabel:  speed,
      ),
    ));
  }

  // ── Mode switch ────────────────────────────────────────────────────────────

  Future<void> _onModeChanged(
    ReceiverModeChanged event,
    Emitter<ReceiverState> emit,
  ) async {
    if (event.mode == state.model.activeMode) return;
    if (state.model.status == ReceiverStatus.scanning) return;

    _decoder.reset();

    emit(state.copyWith(
      clearCamera:   true,
      clearWaveform: true,
      model: state.model.copyWith(
        activeMode:           event.mode,
        statusMessage:        'READY',
        status:               ReceiverStatus.idle,
        signalLevel:          0.0,
        signalIsOn:           false,
        toneConfidence:       0.0,
        decoderConfidence:    0.0,
        currentMorseFragment: '',
        isCalibrating:        false,
        calibrationProgress:  0,
      ),
    ));
  }

  // ── Sensitivity control (Phase 3) ─────────────────────────────────────────

  void _onSensitivityChanged(
    AudioSensitivityChanged event,
    Emitter<ReceiverState> emit,
  ) {
    // Persist threshold in state so it survives mode switches
    emit(state.copyWith(
      model: state.model.copyWith(noiseThreshold: event.value),
    ));

    // Push to active microphone service if running
    _micService?.setSensitivity(event.value);
  }

  // ── Calibration (Phase 4) ─────────────────────────────────────────────────

  void _onCalibrationStarted(
    CalibrationStarted event,
    Emitter<ReceiverState> emit,
  ) {
    if (state.model.status != ReceiverStatus.scanning) return;

    _decoder.startCalibrationMode();

    emit(state.copyWith(
      model: state.model.copyWith(
        isCalibrating:       true,
        calibrationProgress: 0,
        detectedSpeedLabel:  '',
        statusMessage:       'CALIBRATING — SEND VVV',
      ),
    ));
  }

  void _onCalibrationProgress(
    InternalCalibrationProgress event,
    Emitter<ReceiverState> emit,
  ) {
    emit(state.copyWith(
      model: state.model.copyWith(
        calibrationProgress: event.progress,
        statusMessage:       'CALIBRATING ${event.progress}/3',
      ),
    ));
  }

  void _onCalibrationComplete(
    InternalCalibrationComplete event,
    Emitter<ReceiverState> emit,
  ) {
    // Build human-readable speed label
    final dotMs      = event.dotMs;
    final speedRatio = (120.0 / dotMs);
    final speedLabel =
        '~${speedRatio.toStringAsFixed(1)}x · ${dotMs}ms/dot';

    emit(state.copyWith(
      model: state.model.copyWith(
        isCalibrating:       false,
        calibrationProgress: 3,
        detectedSpeedLabel:  speedLabel,
        decoderConfidence:   0.5,
        statusMessage:       'CALIBRATED · $speedLabel',
      ),
    ));
  }

  // ── Internal events ────────────────────────────────────────────────────────

  void _onFrameAnalysed(
    InternalFrameAnalysed event,
    Emitter<ReceiverState> emit,
  ) {
    emit(state.copyWith(
      model: state.model.copyWith(
        signalLevel:    event.brightness,
        toneConfidence: event.confidence,
      ),
    ));
  }

  void _onSymbolAppended(
    InternalSymbolAppended event,
    Emitter<ReceiverState> emit,
  ) {
    emit(state.copyWith(
      model: state.model.copyWith(
        currentMorseFragment: event.fragment,
        signalIsOn:           true,
        decoderConfidence:    _decoder.decoderConfidence,
      ),
    ));
  }

  void _onLetterCommitted(
    InternalLetterCommitted event,
    Emitter<ReceiverState> emit,
  ) {
    emit(state.copyWith(
      model: state.model.copyWith(
        currentWord:          state.model.currentWord + event.letter,
        currentMorseFragment: '',
        signalIsOn:           false,
        decoderConfidence:    _decoder.decoderConfidence,
        statusMessage:        'LETTER: ${event.letter}',
      ),
    ));
  }

  void _onWordCommitted(
    InternalWordCommitted event,
    Emitter<ReceiverState> emit,
  ) {
    final word = state.model.currentWord;
    if (word.isEmpty) return;

    emit(state.copyWith(
      model: state.model.copyWith(
        committedWords: List<String>.from(state.model.committedWords)..add(word),
        currentWord:          '',
        currentMorseFragment: '',
        signalIsOn:           false,
        statusMessage:        'WORD: $word',
      ),
    ));
  }

  void _onWordCommittedWithLetter(
    InternalWordCommittedWithLetter event,
    Emitter<ReceiverState> emit,
  ) {
    final wordWithLetter = state.model.currentWord + event.letter;

    emit(state.copyWith(
      model: state.model.copyWith(
        committedWords: List<String>.from(state.model.committedWords)
            ..add(wordWithLetter),
        currentWord:          '',
        currentMorseFragment: '',
        signalIsOn:           false,
        statusMessage:        'WORD: $wordWithLetter',
      ),
    ));
  }

  void _onCameraError(
    InternalCameraError event,
    Emitter<ReceiverState> emit,
  ) {
    emit(state.copyWith(
      clearCamera: true,
      model: state.model.copyWith(
        status: ReceiverStatus.idle, statusMessage: event.message),
    ));
  }

  void _onAudioError(
    InternalAudioError event,
    Emitter<ReceiverState> emit,
  ) {
    emit(state.copyWith(
      clearWaveform: true,
      model: state.model.copyWith(
        status: ReceiverStatus.idle, statusMessage: event.message),
    ));
  }

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  Future<void> _cancelSubscriptions() async {
    await _signalSubscription?.cancel();
    await _levelSubscription?.cancel();
    _signalSubscription = null;
    _levelSubscription  = null;
  }

  @override
  Future<void> close() async {
    await _cancelSubscriptions();
    await _signalSource?.dispose();
    _signalSource = null;
    _micService   = null;
    return super.close();
  }
}
