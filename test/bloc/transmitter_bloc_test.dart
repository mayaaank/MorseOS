import 'package:flutter_test/flutter_test.dart';
import 'package:morseos/features/transmitter/bloc/transmitter_bloc.dart';
import 'package:morseos/features/transmitter/bloc/transmitter_event.dart';
import 'package:morseos/features/transmitter/models/transmission_mode.dart';
import 'package:morseos/features/transmitter/models/transmitter_state_model.dart';

import '../support/fake_transmission_controller.dart';

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  group('TransmitterBloc state transitions', () {
    late FakeTransmissionController fakeEngine;
    late TransmitterBloc bloc;

    setUp(() {
      fakeEngine = FakeTransmissionController();
      bloc = TransmitterBloc(engine: fakeEngine);
    });

    tearDown(() async {
      await bloc.close();
    });

    test('TextChanged uppercases input and builds morse preview', () async {
      bloc.add(const TextChanged('sos'));
      await _settle();

      expect(bloc.state.model.inputText, 'SOS');
      expect(bloc.state.model.hasInvalidChar, isFalse);
      expect(bloc.state.morseWords, isNotEmpty);
      expect(bloc.state.morseWords.first.symbols.first.code, '...');
    });

    test('TextChanged flags invalid characters', () async {
      bloc.add(const TextChanged('HI!'));
      await _settle();

      expect(bloc.state.model.hasInvalidChar, isTrue);
    });

    test('ModeChanged updates transmission mode', () async {
      bloc.add(const ModeChanged(TransmissionMode.beep));
      await _settle();

      expect(bloc.state.mode, TransmissionMode.beep);
    });

    test('SpeedChanged updates speed multiplier', () async {
      bloc.add(const SpeedChanged(2.5));
      await _settle();

      expect(bloc.state.model.speed, 2.5);
    });

    test('TransmitStarted is a no-op when text is empty', () async {
      bloc.add(const TransmitStarted());
      await _settle();

      expect(fakeEngine.transmitCalls, 0);
      expect(bloc.state.model.status, TransmissionStatus.idle);
    });

    test('TransmitStarted drives transmitting → done lifecycle', () async {
      bloc.add(const TextChanged('E'));
      await _settle();

      bloc.add(const TransmitStarted());
      // Allow async transmit().then(done) to complete.
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(fakeEngine.transmitCalls, 1);
      expect(bloc.state.model.status, TransmissionStatus.done);
      expect(bloc.state.model.completedSignals, greaterThan(0));
      expect(bloc.state.model.totalSignals, greaterThan(0));
      expect(bloc.state.model.activePosition, isNull);
      expect(bloc.state.positionMap, isEmpty);
    });

    test('pause / resume update status and delegate to engine', () async {
      bloc.add(const TextChanged('E'));
      await _settle();
      // Manually force transmitting status path without racing full transmit.
      bloc.add(const TransmitStarted());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // After done, pause still calls engine but status goes paused from current.
      // Re-start and pause quickly via direct events after synthetic start.
      final mid = TransmitterBloc(engine: fakeEngine);
      mid.add(const TextChanged('HI'));
      await _settle();
      mid.add(const TransmitStarted());
      await _settle();

      mid.add(const TransmitPaused());
      await _settle();
      expect(mid.state.model.status, TransmissionStatus.paused);
      expect(fakeEngine.pauseCalls, greaterThan(0));

      mid.add(const TransmitResumed());
      await _settle();
      expect(mid.state.model.status, TransmissionStatus.transmitting);
      expect(fakeEngine.resumeCalls, greaterThan(0));

      await mid.close();
    });

    test('TransmitCancelled resets counters and status to idle', () async {
      bloc.add(const TextChanged('SOS'));
      await _settle();
      bloc.add(const TransmitStarted());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      bloc.add(const TransmitCancelled());
      await _settle();

      expect(fakeEngine.cancelCalls, greaterThan(0));
      expect(bloc.state.model.status, TransmissionStatus.idle);
      expect(bloc.state.model.completedSignals, 0);
      expect(bloc.state.model.totalSignals, 0);
      expect(bloc.state.positionMap, isEmpty);
    });
  });
}
