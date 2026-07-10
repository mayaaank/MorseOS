import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_colors.dart';
import '../bloc/receiver_bloc.dart';
import '../bloc/receiver_event.dart';
import '../bloc/receiver_state.dart';
import '../models/receiver_mode.dart';
import '../widgets/camera_viewfinder_widget.dart';
import '../widgets/audio_waveform_widget.dart';
import '../widgets/tone_confidence_widget.dart';
import '../widgets/detected_morse_widget.dart';
import '../widgets/decoded_text_widget.dart';
import '../widgets/receiver_controls_widget.dart';
import '../widgets/receiver_mode_toggle_widget.dart';
import '../widgets/calibration_banner_widget.dart';

/// RX tab body. Expects a [ReceiverBloc] from an ancestor (see [AppShell]).
class ReceiverScreen extends StatelessWidget {
  const ReceiverScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _ReceiverView();
  }
}

class _ReceiverView extends StatelessWidget {
  const _ReceiverView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _ReceiverHeader()),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _divider(),
                    const SizedBox(height: 14),
                    const ReceiverModeToggleWidget(),
                    const SizedBox(height: 16),

                    // Calibration banner (visible during VVV calibration)
                    const CalibrationBannerWidget(),
                    const _CalibrationBannerSpacer(),

                    _divider(),
                    const SizedBox(height: 14),
                    const _VisualizerSection(),
                    const SizedBox(height: 16),

                    // Noise sensitivity slider (audio mode only)
                    const _NoiseSensitivitySection(),

                    _divider(),
                    const SizedBox(height: 14),
                    const DetectedMorseWidget(),
                    const SizedBox(height: 16),
                    _divider(),
                    const SizedBox(height: 14),
                    const DecodedTextWidget(),
                    const SizedBox(height: 16),
                    _divider(),
                    const SizedBox(height: 14),
                    const ReceiverControlsWidget(),
                    const SizedBox(height: 28),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _divider() => const Divider(
      height: 1, thickness: 1, color: AppColors.borderSubtle);
}

/// Adds spacing below CalibrationBannerWidget only when it is visible.
class _CalibrationBannerSpacer extends StatelessWidget {
  const _CalibrationBannerSpacer();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReceiverBloc, ReceiverState>(
      buildWhen: (p, c) => p.model.isCalibrating != c.model.isCalibrating,
      builder:   (_, state) => state.model.isCalibrating
          ? const SizedBox(height: 16)
          : const SizedBox.shrink(),
    );
  }
}

/// Camera viewfinder in light mode; waveform + confidence in audio mode.
class _VisualizerSection extends StatelessWidget {
  const _VisualizerSection();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReceiverBloc, ReceiverState>(
      buildWhen: (prev, curr) =>
          prev.model.activeMode != curr.model.activeMode,
      builder: (context, state) {
        if (state.model.activeMode == ReceiverMode.light) {
          return const CameraViewfinderWidget();
        } else {
          return const Column(
            children: [
              AudioWaveformWidget(),
              SizedBox(height: 10),
              ToneConfidenceWidget(),
            ],
          );
        }
      },
    );
  }
}

/// Noise sensitivity slider — only visible in audio mode.
class _NoiseSensitivitySection extends StatelessWidget {
  const _NoiseSensitivitySection();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReceiverBloc, ReceiverState>(
      buildWhen: (prev, curr) =>
          prev.model.activeMode    != curr.model.activeMode ||
          prev.model.noiseThreshold != curr.model.noiseThreshold,
      builder: (context, state) {
        if (state.model.activeMode != ReceiverMode.audio) {
          return const SizedBox.shrink();
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 16),
            Row(
              children: [
                Text(
                  'NOISE SENSITIVITY',
                  style: GoogleFonts.jetBrainsMono(
                    fontSize:      9,
                    color:         AppColors.textMuted,
                    letterSpacing: 0.8,
                  ),
                ),
                const Spacer(),
                Text(
                  state.model.noiseThreshold < 0.33
                      ? 'HIGH'
                      : state.model.noiseThreshold < 0.67
                          ? 'MEDIUM'
                          : 'STRICT',
                  style: GoogleFonts.jetBrainsMono(
                    fontSize: 9,
                    color:    AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor:   AppColors.accent,
                inactiveTrackColor: AppColors.border,
                thumbColor:         AppColors.accent,
                overlayColor:       AppColors.accentDim,
                trackHeight:        2.0,
                thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 6),
              ),
              child: Slider(
                value:    state.model.noiseThreshold,
                min:      0.0,
                max:      1.0,
                divisions: 20,
                onChanged: (value) {
                  context.read<ReceiverBloc>()
                      .add(AudioSensitivityChanged(value));
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Sensitive',
                    style: GoogleFonts.inter(
                        fontSize: 9, color: AppColors.textMuted)),
                Text('Strict',
                    style: GoogleFonts.inter(
                        fontSize: 9, color: AppColors.textMuted)),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(height: 1, thickness: 1, color: AppColors.borderSubtle),
          ],
        );
      },
    );
  }
}

class _ReceiverHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text:  'Morse',
                  style: GoogleFonts.inter(
                    fontSize:      24,
                    fontWeight:    FontWeight.w600,
                    color:         AppColors.textPrimary,
                    letterSpacing: -1,
                  ),
                ),
                TextSpan(
                  text:  'OS',
                  style: GoogleFonts.inter(
                    fontSize:      24,
                    fontWeight:    FontWeight.w600,
                    color:         AppColors.accent,
                    letterSpacing: -1,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(
              'Signal reception system',
              style: GoogleFonts.inter(
                  fontSize: 11, color: AppColors.textMuted),
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color:        AppColors.accentDim,
              borderRadius: BorderRadius.circular(6),
              border:       Border.all(color: AppColors.accentBorder),
            ),
            child: Text(
              'v3.0',
              style: GoogleFonts.jetBrainsMono(
                fontSize:   10,
                fontWeight: FontWeight.w500,
                color:      AppColors.accent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
