import 'package:flutter_test/flutter_test.dart';
import 'package:morseos/core/constants/morse_constants.dart';
import 'package:morseos/features/transmitter/services/morse_converter.dart';

void main() {
  group('MorseConverter extended', () {
    test('toSignals position map aligns with signal list length', () {
      final result = MorseConverter.toSignals('AB', 1.0);
      expect(result.positionMap.length, result.signals.length);
      // Every ON signal belongs to a letter position
      for (int i = 0; i < result.signals.length; i++) {
        final (on, _) = result.signals[i];
        if (on) {
          expect(result.positionMap[i], isNotNull);
        }
      }
    });

    test('multi-word inserts a word gap of 840ms at 1.0x', () {
      final result = MorseConverter.toSignals('A B', 1.0);
      final wordGaps = result.signals
          .where((s) => s.$1 == false && s.$2 == MorseTimings.wordGap)
          .length;
      expect(wordGaps, 1);
    });

    test('speed 2.0x halves symbol durations', () {
      final slow = MorseConverter.toSignals('E', 1.0);
      final fast = MorseConverter.toSignals('E', 2.0);
      // E is a single ON pulse of one dot
      expect(slow.signals.first.$2, 120);
      expect(fast.signals.first.$2, 60);
    });

    test('invalid characters are skipped in toSignals', () {
      final result = MorseConverter.toSignals('A!B', 1.0);
      // Should still produce signals for A and B only
      expect(result.signals, isNotEmpty);
      final positions =
          result.positionMap.where((p) => p != null).toSet();
      expect(positions.length, greaterThanOrEqualTo(1));
    });

    test('empty text yields empty signals', () {
      final result = MorseConverter.toSignals('', 1.0);
      expect(result.signals, isEmpty);
      expect(result.positionMap, isEmpty);
    });

    test('round-trip alphabet maps are inverses for A–Z and 0–9', () {
      kMorseMap.forEach((ch, code) {
        expect(kMorseToChar[code], ch);
      });
    });
  });
}
