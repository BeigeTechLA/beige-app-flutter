import 'package:flutter/material.dart';

import '../../../../app/colors.dart';
import '../../../../app/radii.dart';
import '../../../../app/spacing.dart';
import '../../../../app/text_styles.dart';

enum FindMyFaceNoticeTone { neutral, warning }

/// Inline notice with optional action (selection changed, face guidance).
class FindMyFaceNotice extends StatelessWidget {
  const FindMyFaceNotice({
    super.key,
    required this.icon,
    required this.message,
    this.tone = FindMyFaceNoticeTone.neutral,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final FindMyFaceNoticeTone tone;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final accent = tone == FindMyFaceNoticeTone.warning
        ? AppColors.primary
        : AppColors.white70;

    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadii.lgAll,
          border: Border.all(
            color: tone == FindMyFaceNoticeTone.warning
                ? AppColors.primary50
                : AppColors.white15,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 20, color: accent),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    message,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            if (actionLabel != null)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: onAction,
                  child: Text(actionLabel!),
                ),
              )
            else
              const SizedBox(height: AppSpacing.sm),
          ],
        ),
      ),
    );
  }
}
