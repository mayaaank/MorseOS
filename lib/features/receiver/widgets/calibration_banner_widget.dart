import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_colors.dart';
import '../bloc/receiver_bloc.dart';
import '../bloc/receiver_state.dart';

/// Banner displayed during VVV calibration mode.
/// Shows calibration progress, instructions, and detected speed estimate.
/// Only visible when [ReceiverStateModel.isCalibrating] is true.
class CalibrationBannerWidget extends StatelessWidget {
  const CalibrationBannerWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReceiverBloc, ReceiverState>(
      buildWhen: (prev, curr) =>
          prev.model.isCalibrating         != curr.model.isCalibrating ||
          prev.model.calibrationProgress   != curr.model.calibrationProgress ||
          prev.model.detectedSpeedLabel    != curr.model.detectedSpeedLabel,
      builder: (context, state) {
        if (!state.model.isCalibrating) return const SizedBox.shrink();

        final progress = state.model.calibrationProgress;
        final speedLabel = state.model.detectedSpeedLabel;

        return Container(
          width:   double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color:        AppColors.accentDim,
            borderRadius: BorderRadius.circular(10),
            border:       Border.all(color: AppColors.accentBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header ───────────────────────────────────────────────────
              Row(
                children: [
                  Container(
                    width:  6, height: 6,
                    decoration: const BoxDecoration(
                      color: AppColors.accent, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'CALIBRATION MODE',
                    style: GoogleFonts.jetBrainsMono(
                      fontSize:      9,
                      fontWeight:    FontWeight.w500,
                      color:         AppColors.accent,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '$progress / 3',
                    style: GoogleFonts.jetBrainsMono(
                      fontSize:   11,
                      fontWeight: FontWeight.w500,
                      color:      AppColors.accent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // ── Progress bar ─────────────────────────────────────────────
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  value:           progress / 3.0,
                  minHeight:       3,
                  backgroundColor: AppColors.border,
                  valueColor: const AlwaysStoppedAnimation(AppColors.accent),
                ),
              ),
              const SizedBox(height: 8),

              // ── Instruction ──────────────────────────────────────────────
              Text(
                progress < 3
                    ? 'Have the sender transmit VVV (···─ ···─ ···─) repeatedly'
                    : 'Calibration complete — decoder locked to sender speed',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color:    AppColors.textSecondary,
                ),
              ),

              // ── Speed label (after calibration) ──────────────────────────
              if (speedLabel.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  speedLabel,
                  style: GoogleFonts.jetBrainsMono(
                    fontSize:   10,
                    color:      AppColors.accent,
                    letterSpacing: 0.4,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
