import 'package:flutter_test/flutter_test.dart';
import 'package:morseos/core/hardware/audio_session_mutex.dart';
import 'package:morseos/features/receiver/services/microphone_service.dart';
import 'package:morseos/features/receiver/services/microphone_start_result.dart';

void main() {
  group('MicrophoneStartResult', () {
    setUp(() => AudioSessionMutex.instance.reset());
    tearDown(() => AudioSessionMutex.instance.reset());

    test('mutexHeld when TX audio session is locked', () async {
      AudioSessionMutex.instance.lockTxAudio();
      final mic = MicrophoneService();

      final result = await mic.startDetailed();

      expect(result, isA<MicrophoneStartFailed>());
      expect(
        (result as MicrophoneStartFailed).error,
        MicrophoneStartError.mutexHeld,
      );
      // SignalSource contract still returns false.
      expect(result.isSuccess, isFalse);

      await mic.dispose();
    });

    test('MicrophoneStartOk.isSuccess is true', () {
      expect(const MicrophoneStartOk().isSuccess, isTrue);
      expect(
        const MicrophoneStartFailed(
          MicrophoneStartError.permissionDenied,
          'denied',
        ).isSuccess,
        isFalse,
      );
    });
  });
}
