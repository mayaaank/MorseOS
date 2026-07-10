import 'package:flutter_test/flutter_test.dart';
import 'package:morseos/core/constants/morse_constants.dart';
import 'package:morseos/core/morse/adaptive_morse_decoder.dart';
import 'package:morseos/features/transmitter/services/morse_converter.dart';

/// Baseline characterization suite (original smoke tests).
/// Extended coverage lives under test/unit/ and test/bloc/.
void main() {
  group('MorseTimings Tests', () {
    test('Standard timings exist', () {
      expect(MorseTimings.dot, 120);
      expect(MorseTimings.dash, 400);
      expect(MorseTimings.symbolGap, 120);
      expect(MorseTimings.letterGap, 360);
      expect(MorseTimings.wordGap, 840);
    });

    test('Timing scaling calculations', () {
      // At 1.0x speed, values should equal base
      expect(MorseTimings.scaled(MorseTimings.dot, 1.0), 120);

      // At 2.0x speed, duration is halved
      expect(MorseTimings.scaled(MorseTimings.dot, 2.0), 60);

      // Clamp floor is 20ms
      expect(MorseTimings.scaled(10, 2.0), 20);
    });

    test('ITU-style ratio constants are 1:3:1:3:7', () {
      expect(MorseTimings.dotRatio, 1.0);
      expect(MorseTimings.dashRatio, 3.0);
      expect(MorseTimings.symbolGapRatio, 1.0);
      expect(MorseTimings.letterGapRatio, 3.0);
      expect(MorseTimings.wordGapRatio, 7.0);
    });
  });

  group('MorseConverter Tests', () {
    test('isValid checks alphabet, digits, and spaces', () {
      expect(MorseConverter.isValid('HELLO WORLD 123'), true);
      expect(MorseConverter.isValid('hello world'), true); // case insensitive check
      expect(MorseConverter.isValid('HELLO!'), false); // punctuation invalid
    });

    test('toWords parses string to structure', () {
      final words = MorseConverter.toWords('SOS');
      expect(words.length, 1);
      expect(words[0].symbols.length, 3);
      expect(words[0].symbols[0].character, 'S');
      expect(words[0].symbols[0].code, '...');
      expect(words[0].symbols[1].character, 'O');
      expect(words[0].symbols[1].code, '---');
    });

    test('toSignals parses string to timing sequence', () {
      final res = MorseConverter.toSignals('S O', 1.0);
      final signals = res.signals;

      // 'S' is '...' -> on(dot), gap(symbol), on(dot), gap(symbol), on(dot)
      // then gap(word) between 'S' and 'O'
      // 'O' is '---' -> on(dash), gap(symbol), on(dash), gap(symbol), on(dash)
      expect(signals.first, (true, 120)); // first dot
      expect(signals[1], (false, 120)); // symbol gap
    });
  });

  group('AdaptiveMorseDecoder Tests', () {
    late AdaptiveMorseDecoder decoder;

    setUp(() {
      decoder = AdaptiveMorseDecoder();
    });

    test('Initial state is uncalibrated', () {
      expect(decoder.isCalibrated, false);
      expect(decoder.decoderConfidence, 0.0);
      expect(decoder.currentFragment, '');
    });

    test('Calibration from first dot pulse', () {
      // First high pulse of 150ms should calibrate dot unit to 150ms
      final output = decoder.processTransition(wasOn: true, durationMs: 150);
      expect(decoder.isCalibrated, true);
      expect(decoder.currentFragment, '.');
      expect(output, isA<SymbolAppended>());
      expect((output as SymbolAppended).fragment, '.');
    });

    test('Dash detection is based on calibrated dot timing', () {
      // Calibrate dot to 100ms
      decoder.processTransition(wasOn: true, durationMs: 100);

      // A high pulse of 300ms (3x dot) should be detected as a dash '-'
      final output = decoder.processTransition(wasOn: true, durationMs: 300);
      expect(decoder.currentFragment, '.-');
      expect((output as SymbolAppended).fragment, '.-');
    });

    test('Decoder identifies letter gap and commits letter', () {
      // Calibrate dot to 100ms
      decoder.processTransition(wasOn: true, durationMs: 100);

      // Send symbol gap (e.g. 100ms) -> should return DecoderIdle
      var output = decoder.processTransition(wasOn: false, durationMs: 100);
      expect(output, isA<DecoderIdle>());

      // Send letter gap (e.g. 350ms, which is > symbolGapMax(200) and <= letterGapMax(500))
      output = decoder.processTransition(wasOn: false, durationMs: 350);
      expect(output, isA<LetterCommitted>());
      expect((output as LetterCommitted).letter, 'E'); // '.' maps to 'E'
    });
  });
}
