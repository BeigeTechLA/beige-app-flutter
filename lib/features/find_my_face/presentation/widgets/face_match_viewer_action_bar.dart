import 'package:flutter/material.dart';

import '../../../../app/colors.dart';
import '../../../../app/radii.dart';
import '../../../../app/spacing.dart';
import '../../../../app/text_styles.dart';
import '../../../../shared/widgets/app_button.dart';
import '../providers/face_match_actions_state.dart';

/// Share / Download for the current photo, with visible progress.
class FaceMatchViewerActionBar extends StatelessWidget {
  const FaceMatchViewerActionBar({
    super.key,
    required this.state,
    required this.onShare,
    required this.onDownload,
  });

  final FaceMatchActionsState state;
  final VoidCallback onShare;
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) {
    final running = state.isRunning;
    final percent = state.progress == null
        ? null
        : (state.progress!.clamp(0, 1) * 100).round();
    final progressText = switch (state.action) {
      FaceMatchAction.download =>
        percent == null ? 'Downloading' : 'Downloading $percent%',
      FaceMatchAction.share => 'Preparing to share',
      null => '',
    };

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenH,
          AppSpacing.sm,
          AppSpacing.screenH,
          AppSpacing.base,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (running) ...[
              Semantics(
                liveRegion: true,
                child: Text(
                  progressText,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              ClipRRect(
                borderRadius: AppRadii.pillAll,
                child: LinearProgressIndicator(
                  value: state.progress,
                  minHeight: AppSpacing.xxs,
                  color: AppColors.primary,
                  backgroundColor: AppColors.white10,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Share',
                    variant: AppButtonVariant.outline,
                    icon: const Icon(Icons.ios_share, size: 20),
                    onPressed: running ? null : onShare,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: AppButton(
                    label: 'Save',
                    icon: const Icon(Icons.download, size: 20),
                    onPressed: running ? null : onDownload,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
