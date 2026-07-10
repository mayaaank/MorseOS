class SignalSample {
  final bool isHigh;
  final int durationMs;
  final int timestampMs;
  const SignalSample({
    required this.isHigh,
    required this.durationMs,
    required this.timestampMs,
  });
  @override
  String toString() => 'SignalSample(isHigh: $isHigh, durationMs: ${durationMs}ms, ts: $timestampMs)';
}
