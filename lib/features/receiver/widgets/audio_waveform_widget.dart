import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_colors.dart';
import '../bloc/receiver_state.dart';
import '../bloc/receiver_bloc.dart';
import '../models/receiver_state_model.dart';

/// Real-time waveform display for audio receiver mode.
///
/// Subscribes directly to the waveform stream from [ReceiverState.waveformStream].
/// This stream bypasses the BLoC entirely — it is a [Stream<List<double>>]
/// passed through state only as a reference, never as decoded data.
///
/// This widget is [StatefulWidget] because it manages its own
/// [StreamSubscription] lifecycle. It never calls [setState] from the BLoC.
class AudioWaveformWidget extends StatefulWidget {
  const AudioWaveformWidget({super.key});

  @override
  State<AudioWaveformWidget> createState() => _AudioWaveformWidgetState();
}

class _AudioWaveformWidgetState extends State<AudioWaveformWidget> {
  StreamSubscription<List<double>>? _waveformSubscription;
  List<double> _samples = List.filled(100, 0.0);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resubscribe();
  }

  void _resubscribe() {
    _waveformSubscription?.cancel();
    final stream = context.read<ReceiverBloc>().state.waveformStream;
    if (stream != null) {
      _waveformSubscription = stream.listen((samples) {
        if (mounted) {
          setState(() => _samples = samples);
        }
      });
    }
  }

  @override
  void dispose() {
    _waveformSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Only resubscribe when the waveform stream reference changes
    // (e.g., user stopped and restarted scanning in audio mode).
    return BlocListener<ReceiverBloc, ReceiverState>(
      listenWhen: (prev, curr) => prev.waveformStream != curr.waveformStream,
      listener:   (context, state) => _resubscribe(),
      child: Container(
        decoration: BoxDecoration(
          color:        AppColors.surfaceDeep,
          borderRadius: BorderRadius.circular(12),
          border:       Border.all(color: AppColors.border),
        ),
        clipBehavior: Clip.hardEdge,
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // ── Waveform painter ──────────────────────────────────────────
              CustomPaint(
                painter: _WaveformPainter(samples: _samples),
              ),

              // ── Centre line ───────────────────────────────────────────────
              Center(
                child: Container(
                  height: 1,
                  color:  AppColors.borderSubtle,
                ),
              ),

              // ── Label ──────────────────────────────────────────────────────
              Positioned(
                top: 8, left: 10,
                child: Text(
                  'AUDIO · 700 Hz',
                  style: GoogleFonts.jetBrainsMono(
                    fontSize:   8,
                    color:      AppColors.textMuted,
                    letterSpacing: 0.6,
                  ),
                ),
              ),

              // ── Inactive overlay ──────────────────────────────────────────
              BlocBuilder<ReceiverBloc, ReceiverState>(
                buildWhen: (p, c) => p.model.status != c.model.status,
                builder: (context, state) {
                  if (state.model.status == ReceiverStatus.scanning) {
                    return const SizedBox.shrink();
                  }
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.mic_off_rounded,
                            size: 32, color: AppColors.textMuted),
                        const SizedBox(height: 8),
                        Text(
                          'MICROPHONE INACTIVE',
                          style: GoogleFonts.jetBrainsMono(
                            fontSize: 10, color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WaveformPainter extends CustomPainter {
  final List<double> samples;

  _WaveformPainter({required this.samples});

  @override
  void paint(Canvas canvas, Size size) {
    if (samples.isEmpty) return;

    final paint = Paint()
      ..color       = AppColors.accent.withOpacity(0.7)
      ..strokeWidth = 1.5
      ..strokeCap   = StrokeCap.round
      ..style       = PaintingStyle.stroke;

    final path = Path();
    final midY = size.height / 2;

    for (int i = 0; i < samples.length; i++) {
      final x = i / (samples.length - 1) * size.width;
      final y = midY - samples[i] * midY * 0.85;

      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_WaveformPainter oldDelegate) => true;
}
