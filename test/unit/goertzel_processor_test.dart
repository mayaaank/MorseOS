import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:morseos/features/receiver/services/goertzel_processor.dart';

Float64List _sineWindow({
  required double frequencyHz,
  required int sampleRate,
  required int length,
  double amplitude = 0.5,
}) {
  final out = Float64List(length);
  final twoPi = 2.0 * math.pi;
  for (int i = 0; i < length; i++) {
    out[i] = amplitude * math.sin(twoPi * frequencyHz * i / sampleRate);
  }
  return out;
}

Float64List _noiseWindow({required int length, int seed = 42}) {
  final rng = math.Random(seed);
  final out = Float64List(length);
  for (int i = 0; i < length; i++) {
    out[i] = (rng.nextDouble() * 2 - 1) * 0.3;
  }
  return out;
}

void main() {
  group('GoertzelProcessor', () {
    late GoertzelProcessor processor;

    setUp(() {
      // Low magnitude gate so spectral ratio dominates classification.
      processor = GoertzelProcessor(magnitudeThreshold: 1.0);
    });

    test('detects a clean 700 Hz tone window', () {
      final samples = _sineWindow(
        frequencyHz: GoertzelProcessor.targetFrequency,
        sampleRate: GoertzelProcessor.sampleRate,
        length: GoertzelProcessor.windowSize,
      );

      final result = processor.process(samples);

      expect(result.magnitude, greaterThan(0));
      expect(result.spectralRatio, greaterThan(GoertzelProcessor.spectralRatioThreshold));
      expect(result.isTonePresent, isTrue);
      expect(result.confidence, inInclusiveRange(0.0, 1.0));
    });

    test('rejects broadband noise as non-tone', () {
      final samples = _noiseWindow(length: GoertzelProcessor.windowSize);

      final result = processor.process(samples);

      expect(result.isTonePresent, isFalse);
    });

    test('rejects an off-frequency pure tone (1 kHz)', () {
      final samples = _sineWindow(
        frequencyHz: 1000.0,
        sampleRate: GoertzelProcessor.sampleRate,
        length: GoertzelProcessor.windowSize,
      );

      final result = processor.process(samples);

      // 1 kHz energy should not concentrate on the 700 Hz bin.
      expect(result.spectralRatio, lessThan(GoertzelProcessor.spectralRatioThreshold));
      expect(result.isTonePresent, isFalse);
    });

    test('asserts window size mismatch', () {
      final wrong = Float64List(10);
      expect(() => processor.process(wrong), throwsA(isA<AssertionError>()));
    });
  });
}
