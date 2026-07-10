# Uncommitted Changes Inventory

**Branch:** `fix/audio-interlock-and-confidence`  
**Base:** `main` @ `80349ae` (`feat: implement complete Receiver (RX) feature`)  
**Status:** Working tree only — **nothing committed yet**  
**Last verified:** `TMPDIR=$PWD/.tmp flutter test` → **57 tests passed**  
**Date:** 2026-07-11

This document lists every change in the working tree, grouped into **proposed commits** you can apply later. Each block has a conventional commit message, file list, summary, and a representative snippet.

---

## How to use

1. Review each proposed commit in order (dependencies flow top → bottom).
2. When ready to commit, stage only that commit’s files and use the message as written.
3. Do **not** treat this file as a git history — it is a staging plan only.

Suggested order when you do commit:

1. `docs(license)` / `chore`  
2. `feat(receiver)` core stack  
3. `feat(tx)` TransmissionController + tests seam  
4. `test` suite expansion  
5. `fix(audio)` interlock + confidence + isOn cleanup  
6. `docs` README + TDD evidence  

---

## Proposed commit 1 — License & hygiene

```
docs: Add MIT LICENSE and ignore local test temp dir

Ship the project under MIT and keep .tmp/ out of version control
(used when flutter test needs a writable TMPDIR).
```

| Path | Status |
|---|---|
| `LICENSE` | **new** |
| `.gitignore` | modified (`/.tmp/`) |

### Snippet — LICENSE header

```text
MIT License

Copyright (c) 2026 Mayank Pramod Suryawanshi

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software")...
```

### Snippet — `.gitignore`

```gitignore
/build/
/coverage/
.tmp/
```

---

## Proposed commit 2 — Dependencies & Android permissions

```
build(android): Add record/share_plus and RECORD_AUDIO permissions

Enable mic PCM streaming and system share. Declare camera/mic/flash
uses-feature as optional so devices missing one sensor remain installable.
```

| Path | Status |
|---|---|
| `pubspec.yaml` | modified |
| `pubspec.lock` | modified |
| `android/app/src/main/AndroidManifest.xml` | modified |

### Snippet — `pubspec.yaml` (new deps)

```yaml
  # Receiver
  camera: ^0.12.0+1
  permission_handler: ^11.3.1
  record: ^6.2.0

  # Utilities (Phase 4)
  share_plus: ^10.1.2
```

### Snippet — AndroidManifest

```xml
<uses-permission android:name="android.permission.CAMERA"/>
<uses-permission android:name="android.permission.FLASHLIGHT"/>
<uses-permission android:name="android.permission.RECORD_AUDIO"/>

<uses-feature android:name="android.hardware.camera" android:required="false"/>
<uses-feature android:name="android.hardware.camera.flash" android:required="false"/>
<uses-feature android:name="android.hardware.microphone" android:required="false"/>
```

---

## Proposed commit 3 — Core Morse / hardware foundation

```
feat(core): Add adaptive decoder, signal types, and audio session mutex

Introduce channel-agnostic AdaptiveMorseDecoder (EMA + VVV calibration),
SignalSample/SignalSource contracts, SignalLevelSample meter type, and
AudioSessionMutex singleton for TX/RX audio interlock.
```

| Path | Status |
|---|---|
| `lib/core/hardware/audio_session_mutex.dart` | **new** |
| `lib/core/morse/adaptive_morse_decoder.dart` | **new** |
| `lib/core/morse/signal_sample.dart` | **new** |
| `lib/core/morse/signal_source.dart` | **new** |
| `lib/core/morse/signal_level_sample.dart` | **new** |
| `lib/core/constants/morse_constants.dart` | modified |

### Snippet — `AudioSessionMutex`

```dart
class AudioSessionMutex {
  AudioSessionMutex._();
  static final AudioSessionMutex instance = AudioSessionMutex._();
  bool _txAudioActive = false;
  bool get isTxAudioActive => _txAudioActive;
  void lockTxAudio() => _txAudioActive = true;
  void unlockTxAudio() => _txAudioActive = false;
}
```

### Snippet — `SignalLevelSample`

```dart
class SignalLevelSample {
  final double level;
  final double confidence; // Goertzel ratio in audio; 0.0 in light mode

  const SignalLevelSample({
    required this.level,
    this.confidence = 0.0,
  });
}
```

### Snippet — `SignalSource` contract

```dart
abstract class SignalSource {
  Future<bool> start();
  Future<void> stop();
  Stream<SignalSample> get signalStream;
  Stream<SignalLevelSample> get signalLevelStream;
  Future<void> dispose();
}
```

### Snippet — timing constants (TX base)

```dart
static const int dot = 120;
static const int dash = 400; // ~3.33 units (not pure 3× of 120)
static const double minSpeed = 0.25;
static const double maxSpeed = 3.0;
```

---

## Proposed commit 4 — Receiver feature (audio + light)

```
feat(receiver): Dual-channel RX with Goertzel audio and camera light

Replace legacy morse_decoder with AdaptiveMorseDecoder pipeline.
Add camera YUV source, mic PCM + Goertzel, mode toggle, waveform,
VVV calibration UI, share/copy decoded text, and sensitivity slider.
```

| Path | Status |
|---|---|
| `lib/features/receiver/services/morse_decoder.dart` | **deleted** |
| `lib/features/receiver/services/audio_decoder_service.dart` | **new** |
| `lib/features/receiver/services/goertzel_processor.dart` | **new** |
| `lib/features/receiver/services/microphone_service.dart` | **new** |
| `lib/features/receiver/services/microphone_start_result.dart` | **new** |
| `lib/features/receiver/services/camera_signal_source.dart` | **new** |
| `lib/features/receiver/services/camera_service.dart` | modified |
| `lib/features/receiver/models/receiver_mode.dart` | **new** |
| `lib/features/receiver/models/receiver_state_model.dart` | modified |
| `lib/features/receiver/bloc/receiver_bloc.dart` | modified |
| `lib/features/receiver/bloc/receiver_event.dart` | modified |
| `lib/features/receiver/bloc/receiver_state.dart` | modified |
| `lib/features/receiver/view/receiver_screen.dart` | modified |
| `lib/features/receiver/widgets/audio_waveform_widget.dart` | **new** |
| `lib/features/receiver/widgets/tone_confidence_widget.dart` | **new** |
| `lib/features/receiver/widgets/calibration_banner_widget.dart` | **new** |
| `lib/features/receiver/widgets/receiver_mode_toggle_widget.dart` | **new** |
| `lib/features/receiver/widgets/decoded_text_widget.dart` | modified |
| `lib/features/receiver/widgets/receiver_controls_widget.dart` | modified |

### Snippet — mic start result (distinct errors)

```dart
sealed class MicrophoneStartResult {
  const MicrophoneStartResult();
  bool get isSuccess => this is MicrophoneStartOk;
}

enum MicrophoneStartError { mutexHeld, permissionDenied, unavailable }

final class MicrophoneStartFailed extends MicrophoneStartResult {
  final MicrophoneStartError error;
  final String message;
  const MicrophoneStartFailed(this.error, this.message);
}
```

### Snippet — mutex gate in `MicrophoneService.startDetailed`

```dart
if (AudioSessionMutex.instance.isTxAudioActive) {
  return const MicrophoneStartFailed(
    MicrophoneStartError.mutexHeld,
    'Audio transmission is active. Stop the transmitter and try again.',
  );
}
```

### Snippet — Goertzel confidence emit (`AudioDecoderService`)

```dart
final result = _goertzel.process(_windowBuffer);
_emitLevel(level, confidence: result.confidence);
// ...
void _emitLevel(double level, {required double confidence}) {
  if (_signalLevelController.isClosed) return;
  _signalLevelController.add(SignalLevelSample(
    level: level,
    confidence: confidence.clamp(0.0, 1.0),
  ));
}
```

### Snippet — dead `isOn` removed from frame events

```dart
// Before: InternalFrameAnalysed({ required bool isOn, required double brightness, ...})
// After:
class InternalFrameAnalysed extends ReceiverEvent {
  final double brightness;
  final double confidence;
  const InternalFrameAnalysed({
    required this.brightness,
    this.confidence = 0.0,
  });
}
```

### Snippet — BLoC level subscription carries confidence

```dart
_levelSubscription = source.signalLevelStream.listen((sample) {
  add(InternalFrameAnalysed(
    brightness: sample.level,
    confidence: sample.confidence,
  ));
});
```

### Snippet — camera frame callback (brightness only)

```dart
onFrame: ({required double brightness}) {
  // Light mode: level only. Confidence stays 0 (binary hysteresis).
  _signalLevelController.add(SignalLevelSample(level: brightness));
},
```

### Snippet — UI: confidence bar audio-only

```dart
// receiver_screen.dart _VisualizerSection
if (state.model.activeMode == ReceiverMode.light) {
  return const CameraViewfinderWidget();
} else {
  return const Column(children: [
    AudioWaveformWidget(),
    SizedBox(height: 10),
    ToneConfidenceWidget(), // 700 Hz CONFIDENCE
  ]);
}
```

---

## Proposed commit 5 — Transmitter test seam + mutex wiring

```
fix(tx): Wire AudioSessionMutex during beep and inject TransmissionController

Lock the shared audio mutex only while a beep/both tone is active
(try/finally unlock). Add TransmissionController for BLoC tests and
lazy AudioPlayer construction so fakes avoid platform plugins.
```

| Path | Status |
|---|---|
| `lib/features/transmitter/services/transmission_engine.dart` | modified |
| `lib/features/transmitter/services/audio_service.dart` | modified |
| `lib/features/transmitter/bloc/transmitter_bloc.dart` | modified |

### Snippet — `TransmissionController` seam

```dart
abstract class TransmissionController {
  void pause();
  void resume();
  void cancel();
  Future<void> transmit({
    required List<(bool on, int ms)> signals,
    required TransmissionMode mode,
    required SignalProgressCallback onProgress,
  });
}

class TransmissionEngine implements TransmissionController { ... }
```

### Snippet — mutex in `_activate` (the real interlock fix)

```dart
Future<void> _activate(TransmissionMode mode, int ms) async {
  final needsAudio =
      mode == TransmissionMode.beep || mode == TransmissionMode.both;
  if (needsAudio) AudioSessionMutex.instance.lockTxAudio();
  try {
    switch (mode) {
      case TransmissionMode.torch:
        await _torch.on();
        await _sleep(ms);
        await _torch.off();
      case TransmissionMode.beep:
        await _audio.beep(ms);
        await Future.delayed(Duration(milliseconds: ms));
      case TransmissionMode.both:
        await Future.wait([/* torch + beep */]);
    }
  } finally {
    if (needsAudio) AudioSessionMutex.instance.unlockTxAudio();
  }
}
```

### Snippet — injectable BLoC

```dart
TransmitterBloc({TransmissionController? engine})
    : super(TransmitterState.initial()) {
  if (engine != null) {
    _engine = engine;
  } else {
    final torch = TorchService();
    _ownedAudio = AudioService();
    _engine = TransmissionEngine(torch, _ownedAudio!);
  }
  // ...
}
```

### Snippet — lazy `AudioPlayer`

```dart
class AudioService {
  AudioPlayer? _player;
  AudioPlayer get _playerOrCreate => _player ??= AudioPlayer();
  // beep/stop/dispose use _playerOrCreate / _player?
}
```

---

## Proposed commit 6 — Full test suite

```
test: Add unit, bloc, and interlock integration coverage

Expand from smoke tests to 57 cases: timings, converter, decoder VVV,
Goertzel, mutex class, mic start results, confidence emit, TransmitterBloc
state transitions, and TX↔RX audio session interlock.
```

| Path | Status |
|---|---|
| `test/morse_test.dart` | **new** |
| `test/unit/adaptive_morse_decoder_test.dart` | **new** |
| `test/unit/audio_decoder_confidence_test.dart` | **new** |
| `test/unit/audio_session_mutex_test.dart` | **new** |
| `test/unit/goertzel_processor_test.dart` | **new** |
| `test/unit/internal_frame_event_test.dart` | **new** |
| `test/unit/microphone_start_result_test.dart` | **new** |
| `test/unit/morse_converter_test.dart` | **new** |
| `test/unit/state_models_test.dart` | **new** |
| `test/bloc/transmitter_bloc_test.dart` | **new** |
| `test/integration/audio_session_interlock_test.dart` | **new** |
| `test/support/fake_transmission_controller.dart` | **new** |
| `test/support/fake_tx_hardware.dart` | **new** |

### Snippet — interlock integration assertion

```dart
test('beep mode locks mutex while tone is active and unlocks after', () async {
  var sawLockDuringBeep = false;
  audio.onBeepActive = () {
    sawLockDuringBeep = AudioSessionMutex.instance.isTxAudioActive;
  };

  await engine.transmit(
    signals: const [(true, 40)],
    mode: TransmissionMode.beep,
    onProgress: (_) {},
  );

  expect(sawLockDuringBeep, isTrue);
  expect(AudioSessionMutex.instance.isTxAudioActive, isFalse);
});
```

### Snippet — confidence unit assertion

```dart
expect(
  samples.any((s) => s.confidence > 0.05),
  isTrue,
  reason: 'Goertzel confidence must reach the BLoC via signalLevelStream',
);
```

### Run command

```bash
TMPDIR=$PWD/.tmp flutter test --reporter expanded
# Expected: All tests passed! (57)
```

---

## Proposed commit 7 — Documentation

```
docs: Refresh README and add TDD evidence for interlock/confidence

Document Inter+JetBrains Mono, accurate interlock behavior, audio-only
tone confidence, split-APK paths, test layout, and MIT license reference.
```

| Path | Status |
|---|---|
| `README.md` | modified (large rewrite + later accuracy fixes) |
| `docs/testing/audio-interlock-confidence.tdd.md` | **new** |
| `docs/UNCOMMITTED_CHANGES.md` | **new** (this file) |

### README accuracy highlights (final text)

| Topic | Documented as |
|---|---|
| Fonts | Inter + JetBrains Mono (not Outfit) |
| Interlock | TX locks on beep/both activate; mic returns `mutexHeld` |
| Confidence | Audio mode only (Goertzel); light mode binary hysteresis |
| Tests | `test/unit`, `test/bloc`, `test/integration` |
| Split APK | Per-ABI artifact names |
| IndexedStack note | Tab switch does not auto-stop RX scanning |

### Snippet — TDD evidence location

```text
docs/testing/audio-interlock-confidence.tdd.md
```

---

## Optional / do-not-commit unless needed

| Path | Notes |
|---|---|
| `morseos_receiver_impl.sh` | Large untracked shell dump of receiver implementation history — **likely not for git** unless intentional |

---

## Known open items (not implemented)

These were identified in review but **not** shipped in this working tree:

| # | Item | Status |
|---|---|---|
| Product | RX-blocks-TX policy (block / auto-stop RX / warn) | Open |
| UX | Auto-stop scanning when leaving RX tab (`IndexedStack`) | Open — still does **not** stop |
| Tests | Permission-denied / hardware-unavailable mic paths | Platform mocks still needed |
| Estimate | `estimatedMs` still uses flat 800 ms/letter | Low priority display only |

---

## Full file map (quick reference)

### New (untracked)

```
LICENSE
docs/testing/audio-interlock-confidence.tdd.md
docs/UNCOMMITTED_CHANGES.md
lib/core/hardware/audio_session_mutex.dart
lib/core/morse/adaptive_morse_decoder.dart
lib/core/morse/signal_level_sample.dart
lib/core/morse/signal_sample.dart
lib/core/morse/signal_source.dart
lib/features/receiver/models/receiver_mode.dart
lib/features/receiver/services/audio_decoder_service.dart
lib/features/receiver/services/camera_signal_source.dart
lib/features/receiver/services/goertzel_processor.dart
lib/features/receiver/services/microphone_service.dart
lib/features/receiver/services/microphone_start_result.dart
lib/features/receiver/widgets/audio_waveform_widget.dart
lib/features/receiver/widgets/calibration_banner_widget.dart
lib/features/receiver/widgets/receiver_mode_toggle_widget.dart
lib/features/receiver/widgets/tone_confidence_widget.dart
test/** (all test files under test/)
morseos_receiver_impl.sh  (optional)
```

### Modified

```
.gitignore
README.md
android/app/src/main/AndroidManifest.xml
lib/core/constants/morse_constants.dart
lib/features/receiver/bloc/*
lib/features/receiver/models/receiver_state_model.dart
lib/features/receiver/services/camera_service.dart
lib/features/receiver/view/receiver_screen.dart
lib/features/receiver/widgets/decoded_text_widget.dart
lib/features/receiver/widgets/receiver_controls_widget.dart
lib/features/transmitter/bloc/transmitter_bloc.dart
lib/features/transmitter/services/audio_service.dart
lib/features/transmitter/services/transmission_engine.dart
pubspec.yaml
pubspec.lock
```

### Deleted

```
lib/features/receiver/services/morse_decoder.dart
```

---

## Session highlights (what we fixed that was “dead” before)

| Issue | Before | After (working tree) |
|---|---|---|
| Audio interlock | Mutex never locked by TX | Locked in `_activate` for beep/both |
| Mic start errors | Single `false` / generic message | `mutexHeld` / `permissionDenied` / `unavailable` |
| Tone confidence | Goertzel confidence discarded | Pushed via `SignalLevelSample` → BLoC |
| Frame `isOn` | Computed then dropped | Removed from event/adapter path |
| Test proof of interlock | Only isolated mutex unit tests | Integration tests assert lock during real engine transmit |

---

*No `git commit` was created. This file is the handoff inventory for when you choose to commit.*
