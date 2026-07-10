// =============================================================================
// MorseOS Core Constants
// =============================================================================

class MorseTimings {
  MorseTimings._();
  static const int dot = 120;
  static const int dash = 400;
  static const int symbolGap = 120;
  static const int letterGap = 360;
  static const int wordGap = 840;

  static const double minSpeed = 0.25;
  static const double maxSpeed = 3.0;
  static const double defSpeed = 1.0;

  static int scaled(int base, double speed) =>
      (base / speed).round().clamp(20, 9999);

  // ITU Standard Ratios
  static const double dotRatio = 1.0;
  static const double dashRatio = 3.0;
  static const double symbolGapRatio = 1.0;
  static const double letterGapRatio = 3.0;
  static const double wordGapRatio = 7.0;
}

class MorseDecoderThresholds {
  MorseDecoderThresholds._();
  static const int dotDashBoundary = 260;
}

// Original Morse Maps (restored)
const Map<String, String> kMorseMap = {
  'A': '.-', 'B': '-...', 'C': '-.-.', 'D': '-..', 'E': '.',
  'F': '..-.', 'G': '--.', 'H': '....', 'I': '..', 'J': '.---',
  'K': '-.-', 'L': '.-..', 'M': '--', 'N': '-.', 'O': '---',
  'P': '.--.', 'Q': '--.-', 'R': '.-.', 'S': '...', 'T': '-',
  'U': '..-', 'V': '...-', 'W': '.--', 'X': '-..-', 'Y': '-.--',
  'Z': '--..',
  '0': '-----', '1': '.----', '2': '..---', '3': '...--',
  '4': '....-', '5': '.....', '6': '-....', '7': '--...',
  '8': '---..', '9': '----.',
};

const Map<String, String> kMorseToChar = {
  '.-': 'A', '-...': 'B', '-.-.': 'C', '-..': 'D', '.': 'E',
  '..-.': 'F', '--.': 'G', '....': 'H', '..': 'I', '.---': 'J',
  '-.-': 'K', '.-..': 'L', '--': 'M', '-.': 'N', '---': 'O',
  '.--.': 'P', '--.-': 'Q', '.-.': 'R', '...': 'S', '-': 'T',
  '..-': 'U', '...-': 'V', '.--': 'W', '-..-': 'X', '-.--': 'Y',
  '--..': 'Z',
  '-----': '0', '.----': '1', '..---': '2', '...--': '3',
  '....-': '4', '.....': '5', '-....': '6', '--...': '7',
  '---..': '8', '----.': '9',
};
