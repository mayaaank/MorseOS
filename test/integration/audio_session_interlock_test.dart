import 'package:flutter_test/flutter_test.dart';
import 'package:morseos/core/hardware/audio_session_mutex.dart';
import 'package:morseos/features/receiver/services/microphone_service.dart';
import 'package:morseos/features/receiver/services/microphone_start_result.dart';
import 'package:morseos/features/transmitter/bloc/transmitter_bloc.dart';
import 'package:morseos/features/transmitter/bloc/transmitter_event.dart';
import 'package:morseos/features/transmitter/models/transmission_mode.dart';
import 'package:morseos/features/transmitter/models/transmitter_state_model.dart';
import 'package:morseos/features/transmitter/services/transmission_engine.dart';

import '../support/fake_transmission_controller.dart';
import '../support/fake_tx_hardware.dart';

void main() {
  group('Audio session interlock (TX ↔ RX)', () {
    late FakeTorchService torch;
    late FakeAudioService audio;
    late TransmissionEngine engine;

    setUp(() {
      AudioSessionMutex.instance.reset();
      torch = FakeTorchService();
      audio = FakeAudioService();
      engine = TransmissionEngine(torch, audio);
    });

    tearDown(() {
      AudioSessionMutex.instance.reset();
    });

    test('beep mode locks mutex while tone is active and unlocks after',
        () async {
      var sawLockDuringBeep = false;
      audio.onBeepActive = () {
        sawLockDuringBeep = AudioSessionMutex.instance.isTxAudioActive;
      };

      await engine.transmit(
        signals: const [(true, 40)],
        mode: TransmissionMode.beep,
        onProgress: (_) {},
      );

      expect(sawLockDuringBeep, isTrue,
          reason: 'Mutex must be held for the duration of an active beep');
      expect(AudioSessionMutex.instance.isTxAudioActive, isFalse,
          reason: 'Mutex must release after _activate completes');
      expect(audio.beepCalls, 1);
    });

    test('both mode locks mutex during concurrent torch+beep activate',
        () async {
      var sawLock = false;
      audio.onBeepActive = () {
        sawLock = AudioSessionMutex.instance.isTxAudioActive;
      };

      await engine.transmit(
        signals: const [(true, 30)],
        mode: TransmissionMode.both,
        onProgress: (_) {},
      );

      expect(sawLock, isTrue);
      expect(AudioSessionMutex.instance.isTxAudioActive, isFalse);
    });

    test('torch-only mode never locks the audio mutex', () async {
      await engine.transmit(
        signals: const [(true, 20), (false, 10)],
        mode: TransmissionMode.torch,
        onProgress: (_) {},
      );

      expect(AudioSessionMutex.instance.isTxAudioActive, isFalse);
      expect(audio.beepCalls, 0);
      expect(torch.onCalls, greaterThan(0));
    });

    test('OFF gaps sample unlocked mutex during sleep (not only mid-beep)',
        () async {
      final gapLockStates = <bool>[];
      final beepLockStates = <bool>[];

      audio.onBeepActive = () {
        beepLockStates.add(AudioSessionMutex.instance.isTxAudioActive);
      };

      // Injectable sleeper runs only for OFF-gap (and torch on-duration) sleeps.
      // For beep mode, ON uses Future.delayed for tone length; OFF uses _sleep.
      engine = TransmissionEngine(
        torch,
        audio,
        sleep: (ms) async {
          gapLockStates.add(AudioSessionMutex.instance.isTxAudioActive);
          await Future<void>.delayed(Duration(milliseconds: ms));
        },
      );

      await engine.transmit(
        // ON, OFF gap (15ms sleep), ON
        signals: const [(true, 20), (false, 15), (true, 20)],
        mode: TransmissionMode.beep,
        onProgress: (_) {},
      );

      // During beeps: locked
      expect(beepLockStates, isNotEmpty);
      expect(beepLockStates, everyElement(isTrue));

      // During OFF gap sleep: must be unlocked
      expect(gapLockStates, isNotEmpty,
          reason: 'OFF branch must invoke sleep for the gap duration');
      expect(gapLockStates, everyElement(isFalse),
          reason: 'Mutex must be unlocked for the entire OFF gap');

      expect(AudioSessionMutex.instance.isTxAudioActive, isFalse);
      expect(audio.beepCalls, 2);
    });

    test('mic start fails with mutexHeld when TX audio lock is active',
        () async {
      AudioSessionMutex.instance.lockTxAudio();

      final mic = MicrophoneService();
      final result = await mic.startDetailed();

      expect(result, isA<MicrophoneStartFailed>());
      final failed = result as MicrophoneStartFailed;
      expect(failed.error, MicrophoneStartError.mutexHeld);
      expect(failed.message.toLowerCase(), contains('transmission'));

      await mic.dispose();
    });

    test('engine refuses beep transmit while RX audio lock is active',
        () async {
      AudioSessionMutex.instance.lockRxAudio();

      await engine.transmit(
        signals: const [(true, 40)],
        mode: TransmissionMode.beep,
        onProgress: (_) {},
      );

      expect(audio.beepCalls, 0,
          reason: 'Reverse interlock must skip audio TX while mic holds RX');
    });

    test('engine allows torch transmit while RX audio lock is active',
        () async {
      AudioSessionMutex.instance.lockRxAudio();

      await engine.transmit(
        signals: const [(true, 20)],
        mode: TransmissionMode.torch,
        onProgress: (_) {},
      );

      expect(torch.onCalls, greaterThan(0));
      expect(audio.beepCalls, 0);
    });
  });

  group('TransmitterBloc reverse interlock', () {
    late FakeTransmissionController fakeEngine;
    late TransmitterBloc bloc;

    setUp(() {
      AudioSessionMutex.instance.reset();
      fakeEngine = FakeTransmissionController();
      bloc = TransmitterBloc(engine: fakeEngine);
    });

    tearDown(() async {
      await bloc.close();
      AudioSessionMutex.instance.reset();
    });

    Future<void> settle() => Future<void>.delayed(Duration.zero);

    test('blocks beep TX with banner when mic RX is active', () async {
      AudioSessionMutex.instance.lockRxAudio();

      bloc.add(const TextChanged('SOS'));
      await settle();
      bloc.add(const ModeChanged(TransmissionMode.beep));
      await settle();
      bloc.add(const TransmitStarted());
      await settle();

      expect(fakeEngine.transmitCalls, 0);
      expect(bloc.state.model.status, TransmissionStatus.idle);
      expect(bloc.state.model.bannerMessage.toLowerCase(), contains('mic'));
    });

    test('allows torch TX when mic RX is active', () async {
      AudioSessionMutex.instance.lockRxAudio();

      bloc.add(const TextChanged('E'));
      await settle();
      bloc.add(const ModeChanged(TransmissionMode.torch));
      await settle();
      bloc.add(const TransmitStarted());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(fakeEngine.transmitCalls, 1);
    });
  });
}
