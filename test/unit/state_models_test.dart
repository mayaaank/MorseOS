import 'package:flutter_test/flutter_test.dart';
import 'package:morseos/features/receiver/models/receiver_state_model.dart';
import 'package:morseos/features/transmitter/models/transmitter_state_model.dart';

void main() {
  group('TransmitterStateModel', () {
    test('progress is 0 when totalSignals is 0', () {
      const model = TransmitterStateModel();
      expect(model.progress, 0.0);
    });

    test('progress is completed/total', () {
      const model = TransmitterStateModel(
        totalSignals: 10,
        completedSignals: 4,
      );
      expect(model.progress, closeTo(0.4, 1e-9));
    });

    test('estimatedMs scales with speed', () {
      const base = TransmitterStateModel(inputText: 'HI', speed: 1.0);
      const fast = TransmitterStateModel(inputText: 'HI', speed: 2.0);
      expect(fast.estimatedMs, base.estimatedMs ~/ 2);
    });

    test('copyWith clearActivePosition nulls activePosition', () {
      const withPos = TransmitterStateModel(
        completedSignals: 1,
      );
      final cleared = withPos.copyWith(clearActivePosition: true);
      expect(cleared.activePosition, isNull);
    });
  });

  group('ReceiverStateModel', () {
    test('fullDecodedText joins committed words and current word', () {
      const model = ReceiverStateModel(
        committedWords: ['HELLO'],
        currentWord: 'WORLD',
      );
      expect(model.fullDecodedText, 'HELLO WORLD');
    });

    test('fullDecodedText omits empty current word', () {
      const model = ReceiverStateModel(committedWords: ['SOS']);
      expect(model.fullDecodedText, 'SOS');
    });

    test('hasContent is true when currentWord present', () {
      const model = ReceiverStateModel(currentWord: 'A');
      expect(model.hasContent, isTrue);
    });

    test('hasContent is false when empty', () {
      const model = ReceiverStateModel();
      expect(model.hasContent, isFalse);
    });
  });
}
