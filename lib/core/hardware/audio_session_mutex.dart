/// Shared audio-session interlock between transmitter tones and mic RX.
///
/// Directional rules:
/// - TX locks while a beep/both tone is actively sounding.
/// - RX locks while the microphone stream is open.
/// - Mic open is refused while [isTxAudioActive].
/// - Beep/both transmit is refused while [isRxAudioActive].
class AudioSessionMutex {
  AudioSessionMutex._();
  static final AudioSessionMutex instance = AudioSessionMutex._();

  bool _txAudioActive = false;
  bool _rxAudioActive = false;

  bool get isTxAudioActive => _txAudioActive;
  bool get isRxAudioActive => _rxAudioActive;

  void lockTxAudio() => _txAudioActive = true;
  void unlockTxAudio() => _txAudioActive = false;

  void lockRxAudio() => _rxAudioActive = true;
  void unlockRxAudio() => _rxAudioActive = false;

  /// Test helper — clears both directions.
  void reset() {
    _txAudioActive = false;
    _rxAudioActive = false;
  }
}
