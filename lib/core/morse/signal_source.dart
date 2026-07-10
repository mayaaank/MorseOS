import 'signal_level_sample.dart';
import 'signal_sample.dart';

abstract class SignalSource {
  Future<bool> start();
  Future<void> stop();
  Stream<SignalSample> get signalStream;
  Stream<SignalLevelSample> get signalLevelStream;
  Future<void> dispose();
}
