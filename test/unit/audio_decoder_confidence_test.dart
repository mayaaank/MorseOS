import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:morseos/core/morse/signal_level_sample.dart';
import 'package:morseos/features/receiver/services/audio_decoder_service.dart';
import 'package:morseos/features/receiver/services/goertzel_processor.dart';

List<int> _sinePcmWindow({
  required double frequencyHz,
  double amplitude = 0.6,
}) {
  final n = GoertzelProcessor.windowSize;
  final rate = GoertzelProcessor.sampleRate;
  final out = <int>[];
  final twoPi = 2.0 * math.pi;
  for (int i = 0; i < n; i++) {
    final s = amplitude * math.sin(twoPi * frequencyHz * i / rate);
    out.add((s * 32767).round().clamp(-32768, 32767));
  }
  return out;
}

List<int> _silenceWindow() =>
    List<int>.filled(GoertzelProcessor.windowSize, 0);

void main() {
  group('AudioDecoderService confidence plumbing', () {
    late AudioDecoderService decoder;

    setUp(() {
      decoder = AudioDecoderService();
      // Pass spectral gate easily for pure-tone fixtures.
      decoder.setSensitivity(0.0);
    });

    tearDown(() async {
      await decoder.dispose();
    });

    test('emits SignalLevelSample with non-zero confidence for 700 Hz tone',
        () async {
      final samples = <SignalLevelSample>[];
      final sub = decoder.signalLevelStream.listen(samples.add);

      // Feed several windows so activity + Goertzel both run.
      for (int w = 0; w < 4; w++) {
        decoder.processPcmChunk(_sinePcmWindow(
          frequencyHz: GoertzelProcessor.targetFrequency,
        ));
      }

      await Future<void>.delayed(Duration.zero);
      await sub.cancel();

      expect(samples, isNotEmpty);
      expect(
        samples.any((s) => s.confidence > 0.05),
        isTrue,
        reason: 'Goertzel confidence must reach the BLoC via signalLevelStream',
      );
      expect(samples.every((s) => s.level >= 0 && s.level <= 1.0), isTrue);
    });

    test('silence emits low confidence', () async {
      final samples = <SignalLevelSample>[];
      final sub = decoder.signalLevelStream.listen(samples.add);

      for (int w = 0; w < 3; w++) {
        decoder.processPcmChunk(_silenceWindow());
      }

      await Future<void>.delayed(Duration.zero);
      await sub.cancel();

      expect(samples, isNotEmpty);
      expect(samples.every((s) => s.confidence == 0.0), isTrue);
    });
  });
}
