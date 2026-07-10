import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_colors.dart';
import '../bloc/receiver_bloc.dart';
import '../bloc/receiver_state.dart';

/// Displays the 700Hz tone detection confidence (0–100%) as a bar indicator.
/// Shown only in audio mode, below the waveform display.
/// Helps the user aim their device and calibrate detection distance.
class ToneConfidenceWidget extends StatelessWidget {
  const ToneConfidenceWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReceiverBloc, ReceiverState>(
      buildWhen: (prev, curr) =>
          prev.model.toneConfidence != curr.model.toneConfidence ||
          prev.model.signalIsOn     != curr.model.signalIsOn,
      builder: (context, state) {
        final confidence = state.model.toneConfidence;
        final isOn       = state.model.signalIsOn;
        final pct        = (confidence * 100).round();

        return Container(
          width:   double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color:        AppColors.surfaceDeep,
            borderRadius: BorderRadius.circular(10),
            border:       Border.all(color: AppColors.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    '700 Hz CONFIDENCE',
                    style: GoogleFonts.jetBrainsMono(
                      fontSize:      9,
                      color:         AppColors.textMuted,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '$pct%',
                    style: GoogleFonts.jetBrainsMono(
                      fontSize:   11,
                      fontWeight: FontWeight.w500,
                      color: isOn ? AppColors.accent : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 80),
                  height: 6,
                  child: LinearProgressIndicator(
                    value:           confidence.clamp(0.0, 1.0),
                    minHeight:       6,
                    backgroundColor: AppColors.border,
                    valueColor: AlwaysStoppedAnimation(
                      isOn
                          ? AppColors.accent
                          : Color.lerp(
                              AppColors.textMuted,
                              AppColors.accent,
                              confidence,
                            )!,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _hint(pct),
                style: GoogleFonts.inter(
                  fontSize: 10,
                  color:    AppColors.textMuted,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _hint(int pct) {
    if (pct >= 70) return 'Strong signal — good decoding conditions';
    if (pct >= 40) return 'Moderate signal — move devices closer';
    if (pct >= 15) return 'Weak signal — reduce ambient noise';
    return 'No tone detected — ensure sender is transmitting audio';
  }
}
