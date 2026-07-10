/// The active input mode for the Morse code receiver.
///
/// [light] — detects signal via rear camera brightness (CameraSignalSource).
/// [audio] — detects signal via microphone 700Hz tone (MicrophoneService).
enum ReceiverMode {
  light,
  audio,
}

extension ReceiverModeLabel on ReceiverMode {
  String get label {
    switch (this) {
      case ReceiverMode.light: return 'LIGHT';
      case ReceiverMode.audio: return 'AUDIO';
    }
  }

  String get description {
    switch (this) {
      case ReceiverMode.light: return 'Camera · Flashlight';
      case ReceiverMode.audio: return 'Mic · 700 Hz Tone';
    }
  }
}
