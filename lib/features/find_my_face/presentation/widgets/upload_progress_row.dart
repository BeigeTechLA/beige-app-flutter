import 'package:flutter/material.dart';

import '../../../../app/colors.dart';
import '../../../../app/radii.dart';
import '../../../../app/spacing.dart';
import '../../../../app/text_styles.dart';

/// "Uploading photo" with determinate progress.
class UploadProgressRow extends StatelessWidget {
  const UploadProgressRow({super.key, required this.progress});

  /// 0..1
  final double progress;

  @override
  Widget build(BuildContext context) {
    final percent = (progress.clamp(0, 1) * 100).round();
    return Semantics(
      liveRegion: true,
      label: 'Uploading photo, $percent percent',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Uploading photo',
            style: AppTextStyles.bodyLargeMedium.copyWith(
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: AppRadii.pillAll,
            child: LinearProgressIndicator(
              value: progress <= 0 ? null : progress.clamp(0, 1),
              minHeight: AppSpacing.xxs,
              color: AppColors.primary,
              backgroundColor: AppColors.white10,
            ),
          ),
        ],
      ),
    );
  }
}
