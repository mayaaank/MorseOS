import 'package:flutter_test/flutter_test.dart';
import 'package:morseos/core/hardware/audio_session_mutex.dart';

void main() {
  group('AudioSessionMutex', () {
    setUp(() {
      AudioSessionMutex.instance.reset();
    });

    test('starts unlocked in both directions', () {
      expect(AudioSessionMutex.instance.isTxAudioActive, isFalse);
      expect(AudioSessionMutex.instance.isRxAudioActive, isFalse);
    });

    test('lockTxAudio / unlockTxAudio', () {
      AudioSessionMutex.instance.lockTxAudio();
      expect(AudioSessionMutex.instance.isTxAudioActive, isTrue);
      AudioSessionMutex.instance.unlockTxAudio();
      expect(AudioSessionMutex.instance.isTxAudioActive, isFalse);
    });

    test('lockRxAudio / unlockRxAudio', () {
      AudioSessionMutex.instance.lockRxAudio();
      expect(AudioSessionMutex.instance.isRxAudioActive, isTrue);
      AudioSessionMutex.instance.unlockRxAudio();
      expect(AudioSessionMutex.instance.isRxAudioActive, isFalse);
    });

    test('TX and RX locks are independent', () {
      AudioSessionMutex.instance.lockTxAudio();
      AudioSessionMutex.instance.lockRxAudio();
      expect(AudioSessionMutex.instance.isTxAudioActive, isTrue);
      expect(AudioSessionMutex.instance.isRxAudioActive, isTrue);
      AudioSessionMutex.instance.unlockTxAudio();
      expect(AudioSessionMutex.instance.isTxAudioActive, isFalse);
      expect(AudioSessionMutex.instance.isRxAudioActive, isTrue);
    });

    test('instance is a true singleton', () {
      expect(
        identical(AudioSessionMutex.instance, AudioSessionMutex.instance),
        isTrue,
      );
    });
  });
}
