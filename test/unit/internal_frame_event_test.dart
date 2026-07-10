import 'package:flutter_test/flutter_test.dart';
import 'package:morseos/features/receiver/bloc/receiver_event.dart';

void main() {
  group('InternalFrameAnalysed', () {
    test('carries brightness and confidence only (no isOn field)', () {
      const event = InternalFrameAnalysed(
        brightness: 0.42,
        confidence: 0.77,
      );

      expect(event.brightness, 0.42);
      expect(event.confidence, 0.77);
      // Compile-time: isOn removed. Runtime props exclude any pulse flag.
      expect(event.props, [0.42, 0.77]);
    });

    test('defaults confidence to 0', () {
      const event = InternalFrameAnalysed(brightness: 0.1);
      expect(event.confidence, 0.0);
    });
  });
}
