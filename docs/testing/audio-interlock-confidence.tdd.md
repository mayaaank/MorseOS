# TDD Evidence: Audio Interlock + Tone Confidence

**Branch:** `fix/audio-interlock-and-confidence`  
**Date:** 2026-07-11  
**Source plan:** Session plan (items 1, 3, 4, 6, 7) — not a `*.plan.md` file  
**Runner:** `TMPDIR=$PWD/.tmp flutter test`

## User journeys

1. As a user transmitting Morse via **beep**, I want the mic receiver blocked only while a tone is sounding, so feedback does not occur and gaps between symbols can still allow RX.
2. As a user opening audio RX while TX audio is locked, I want a clear error that transmission is active (not a generic “mic unavailable”).
3. As a user in **audio** RX mode, I want the 700 Hz confidence bar to reflect Goertzel spectral ratio in real time.
4. As a developer, I want dead frame `isOn` plumbing removed so level events only carry brightness + confidence.

## Task → test → RED/GREEN

| Task | Test target | RED | GREEN |
|---|---|---|---|
| TX locks mutex during beep/both | `test/integration/audio_session_interlock_test.dart` | Would fail before `TransmissionEngine._activate` lock (mutex stayed false during beep) | PASS: lock seen mid-beep, unlocked after |
| Torch-only never locks | same file | N/A after implementation | PASS |
| OFF gaps unlock mutex | same file | N/A | PASS |
| Mic `mutexHeld` when locked | integration + `test/unit/microphone_start_result_test.dart` | Failed until lazy `AudioRecorder` + `startDetailed` | PASS |
| Distinct mic start errors | `microphone_start_result.dart` + unit | API introduced as compile contract | PASS for mutex path; permission/HW need platform |
| Goertzel confidence to UI path | `test/unit/audio_decoder_confidence_test.dart` | Would fail when stream was `double` only | PASS: `SignalLevelSample.confidence > 0` on 700 Hz |
| Remove dead `isOn` | `test/unit/internal_frame_event_test.dart` | Compile/prop mismatch if field remained | PASS: props = brightness, confidence |

## Test specification

| # | Guarantee | File | Type | Result |
|---|---|---|---|---|
| 1 | Beep `_activate` holds mutex while fake beep runs | `audio_session_interlock_test.dart` | integration | PASS |
| 2 | Mutex released after activate (finally) | same | integration | PASS |
| 3 | Both mode locks mutex | same | integration | PASS |
| 4 | Torch-only never locks | same | integration | PASS |
| 5 | Mutex unlocked between beep symbols | same | integration | PASS |
| 6 | Mic `startDetailed` → `mutexHeld` when locked | unit + integration | PASS |
| 7 | 700 Hz windows emit non-zero confidence | `audio_decoder_confidence_test.dart` | unit | PASS |
| 8 | Silence emits confidence 0 | same | unit | PASS |
| 9 | `InternalFrameAnalysed` has no `isOn` | `internal_frame_event_test.dart` | unit | PASS |

## Validation command (actual)

```bash
TMPDIR=$PWD/.tmp flutter test --reporter expanded
# → 00:01 +57: All tests passed!
```

## Coverage / intentional gaps

- Permission-denied and hardware-unavailable mic paths require platform channels / mocks of `permission_handler` and `record` — not fully unit-tested.
- RX does **not** auto-stop on tab change (`IndexedStack`); product decision for RX-blocks-TX still open (plan item 2).
- Light-mode confidence intentionally remains 0.0 (by design).

## Production files touched

- `lib/features/transmitter/services/transmission_engine.dart` — mutex lock/unlock in `_activate`
- `lib/features/transmitter/services/audio_service.dart` — lazy `AudioPlayer`
- `lib/features/receiver/services/microphone_service.dart` — `startDetailed`, lazy recorder, error split
- `lib/features/receiver/services/microphone_start_result.dart` — sealed result
- `lib/features/receiver/services/audio_decoder_service.dart` — emit `SignalLevelSample`
- `lib/core/morse/signal_level_sample.dart`, `signal_source.dart`
- `lib/features/receiver/services/camera_signal_source.dart`, `camera_service.dart`
- `lib/features/receiver/bloc/receiver_event.dart`, `receiver_bloc.dart`
- `README.md` — interlock + confidence accuracy

## Merge evidence summary

- **RED:** Interlock tests asserted lock during beep against unwired engine; confidence tests required non-zero spectral ratio on level stream.
- **GREEN:** 57/57 tests pass after mutex wiring, `SignalLevelSample` plumbing, mic result split, and dead `isOn` removal.
