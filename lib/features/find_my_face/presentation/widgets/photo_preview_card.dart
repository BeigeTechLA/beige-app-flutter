import 'dart:io';

import 'package:flutter/material.dart';

import '../../../../app/colors.dart';
import '../../../../app/radii.dart';
import '../../../../app/spacing.dart';
import '../../../../app/text_styles.dart';

/// Chosen photo with guidance and "Change photo".
class PhotoPreviewCard extends StatelessWidget {
  const PhotoPreviewCard({
    super.key,
    required this.file,
    required this.onChangePhoto,
  });

  static const double _previewSize = 96;

  final File file;

  /// Null while inputs are locked.
  final VoidCallback? onChangePhoto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.lgAll,
        border: Border.all(color: AppColors.white10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: AppRadii.mdAll,
            child: Image.file(
              file,
              width: _previewSize,
              height: _previewSize,
              fit: BoxFit.cover,
              cacheWidth: (_previewSize * 3).round(),
              semanticLabel: 'Your chosen photo',
              errorBuilder: (_, _, _) => Container(
                width: _previewSize,
                height: _previewSize,
                color: AppColors.surfaceVariant,
                child: const Icon(
                  Icons.broken_image_outlined,
                  color: AppColors.white54,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Use a clear photo with only your face visible.',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextButton.icon(
                  onPressed: onChangePhoto,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Change photo'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, AppSpacing.jumbo),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
