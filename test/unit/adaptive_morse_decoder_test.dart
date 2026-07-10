import 'package:flutter_test/flutter_test.dart';
import 'package:morseos/core/morse/adaptive_morse_decoder.dart';

/// Helper: feed ON/OFF transitions for a character given its morse pattern.
/// [dotMs] is used for '.' and [dotMs * 3] for '-'.
void _feedMorse(
  AdaptiveMorseDecoder decoder, {
  required String pattern,
  required int dotMs,
  required int letterGapMs,
}) {
  for (int i = 0; i < pattern.length; i++) {
    final isDot = pattern[i] == '.';
    decoder.processTransition(
      wasOn: true,
      durationMs: isDot ? dotMs : dotMs * 3,
    );
    if (i < pattern.length - 1) {
      decoder.processTransition(wasOn: false, durationMs: dotMs);
    }
  }
  decoder.processTransition(wasOn: false, durationMs: letterGapMs);
}

void main() {
  group('AdaptiveMorseDecoder extended', () {
    late AdaptiveMorseDecoder decoder;

    setUp(() {
      decoder = AdaptiveMorseDecoder();
    });

    test('word gap commits letter via WordCommittedWithLetter', () {
      // Calibrate with a short E (single dot)
      decoder.processTransition(wasOn: true, durationMs: 100);
      // Word gap (> letterGapMax for 100ms dot → letterGapMax = 500)
      final output = decoder.processTransition(wasOn: false, durationMs: 800);
      expect(output, isA<WordCommittedWithLetter>());
      expect((output as WordCommittedWithLetter).letter, 'E');
      expect(decoder.currentFragment, isEmpty);
    });

    test('known letter raises confidence; unknown lowers it', () {
      decoder.processTransition(wasOn: true, durationMs: 100); // '.'
      decoder.processTransition(wasOn: false, durationMs: 350); // commit E
      expect(decoder.decoderConfidence, greaterThan(0.0));

      final afterKnown = decoder.decoderConfidence;

      // Unknown sequence: append garbage fragments then commit
      decoder.processTransition(wasOn: true, durationMs: 50);
      decoder.processTransition(wasOn: true, durationMs: 50);
      decoder.processTransition(wasOn: true, durationMs: 50);
      decoder.processTransition(wasOn: true, durationMs: 50);
      decoder.processTransition(wasOn: true, durationMs: 50);
      decoder.processTransition(wasOn: true, durationMs: 50); // '......' invalid
      decoder.processTransition(wasOn: false, durationMs: 350);
      expect(decoder.decoderConfidence, lessThan(afterKnown));
    });

    test('VVV calibration fires after three V characters', () {
      final progress = <int>[];
      int? completedDotMs;

      decoder.startCalibrationMode();
      decoder.onCalibrationProgress = progress.add;
      decoder.onCalibrationComplete = (dotMs) => completedDotMs = dotMs;

      // Feed three V characters (···─) with ~100ms dots
      const pattern = '...-';
      for (int v = 0; v < 3; v++) {
        _feedMorse(
          decoder,
          pattern: pattern,
          dotMs: 100,
          letterGapMs: 350,
        );
      }

      expect(progress, [1, 2, 3]);
      expect(completedDotMs, isNotNull);
      expect(completedDotMs!, closeTo(100, 20));
      expect(decoder.decoderConfidence, 0.5);
    });

    test('reset clears calibration and fragment', () {
      decoder.processTransition(wasOn: true, durationMs: 120);
      expect(decoder.isCalibrated, isTrue);
      expect(decoder.currentFragment, '.');

      decoder.reset();
      expect(decoder.isCalibrated, isFalse);
      expect(decoder.currentFragment, isEmpty);
      expect(decoder.decoderConfidence, 0.0);
    });

    test('flush commits in-progress letter', () {
      decoder.processTransition(wasOn: true, durationMs: 100);
      decoder.processTransition(wasOn: true, durationMs: 100); // '..' = I
      final out = decoder.flush();
      expect(out, isA<LetterCommitted>());
      expect((out as LetterCommitted).letter, 'I');
    });

    test('flush on empty fragment is idle', () {
      expect(decoder.flush(), isA<DecoderIdle>());
    });
  });
}
