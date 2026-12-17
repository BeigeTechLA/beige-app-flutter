import 'package:flutter/material.dart';

import '../../../../app/colors.dart';
import '../../../../app/radii.dart';
import '../../../../app/spacing.dart';
import '../../../../app/text_styles.dart';

/// Shown when camera permission is denied: offers the gallery instead, or
/// a route to system settings.
class CameraDeniedNotice extends StatelessWidget {
  const CameraDeniedNotice({
    super.key,
    required this.onChoosePhoto,
    required this.onOpenSettings,
  });

  final VoidCallback onChoosePhoto;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadii.lgAll,
          border: Border.all(color: AppColors.white15),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.no_photography_outlined,
                  size: 20,
                  color: AppColors.white70,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Camera access is off. Choose a photo instead, or turn '
                    'on camera access in Settings.',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                TextButton(
                  onPressed: onChoosePhoto,
                  child: const Text('Choose photo'),
                ),
                TextButton(
                  onPressed: onOpenSettings,
                  child: const Text('Open Settings'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
