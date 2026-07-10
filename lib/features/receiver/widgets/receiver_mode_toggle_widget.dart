import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_colors.dart';
import '../bloc/receiver_bloc.dart';
import '../bloc/receiver_event.dart';
import '../bloc/receiver_state.dart';
import '../models/receiver_mode.dart';
import '../models/receiver_state_model.dart';

/// Segmented toggle for switching between LIGHT and AUDIO receiver modes.
/// Disabled while scanning — the user must stop before switching.
class ReceiverModeToggleWidget extends StatelessWidget {
  const ReceiverModeToggleWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReceiverBloc, ReceiverState>(
      buildWhen: (prev, curr) =>
          prev.model.activeMode != curr.model.activeMode ||
          prev.model.status != curr.model.status,
      builder: (context, state) {
        final activeMode  = state.model.activeMode;
        final isScanning  = state.model.status == ReceiverStatus.scanning;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'INPUT MODE',
              style: GoogleFonts.jetBrainsMono(
                fontSize:      9,
                color:         AppColors.textMuted,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color:        AppColors.surfaceDeep,
                borderRadius: BorderRadius.circular(10),
                border:       Border.all(color: AppColors.borderSubtle),
              ),
              padding: const EdgeInsets.all(3),
              child: Row(
                children: ReceiverMode.values.map((mode) {
                  return _ModeTab(
                    mode:      mode,
                    selected:  activeMode == mode,
                    disabled:  isScanning,
                    onTap: isScanning ? null : () {
                      context.read<ReceiverBloc>()
                          .add(ReceiverModeChanged(mode));
                    },
                  );
                }).toList(),
              ),
            ),
            if (isScanning) ...[
              const SizedBox(height: 6),
              Text(
                'Stop scanning to switch mode',
                style: GoogleFonts.inter(
                  fontSize: 10,
                  color:    AppColors.textMuted,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _ModeTab extends StatelessWidget {
  final ReceiverMode  mode;
  final bool          selected;
  final bool          disabled;
  final VoidCallback? onTap;

  const _ModeTab({
    required this.mode,
    required this.selected,
    required this.disabled,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.accentDim
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: selected
                ? Border.all(color: AppColors.accentBorder)
                : Border.all(color: Colors.transparent),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                mode == ReceiverMode.light
                    ? Icons.flashlight_on_rounded
                    : Icons.mic_rounded,
                size:  14,
                color: selected
                    ? AppColors.accent
                    : disabled
                        ? AppColors.textDim
                        : AppColors.textMuted,
              ),
              const SizedBox(height: 4),
              Text(
                mode.label,
                style: GoogleFonts.jetBrainsMono(
                  fontSize:      9,
                  fontWeight:    FontWeight.w500,
                  color:         selected
                      ? AppColors.accent
                      : disabled
                          ? AppColors.textDim
                          : AppColors.textMuted,
                  letterSpacing: 0.6,
                ),
              ),
              Text(
                mode.description,
                style: GoogleFonts.inter(
                  fontSize: 8,
                  color:    selected
                      ? AppColors.textSecondary
                      : AppColors.textDim,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
