import 'package:flutter/material.dart';

import '../../../../app/colors.dart';
import '../../../../app/spacing.dart';
import '../../../../app/text_styles.dart';
import '../providers/face_scan_state.dart';
import '../utils/face_scan_copy.dart';

/// One folder's search progress: icon + name + status text (+ Check again).
class FolderProgressRow extends StatelessWidget {
  const FolderProgressRow({
    super.key,
    required this.name,
    required this.scan,
    required this.onCheckAgain,
  });

  final String name;
  final FolderScan scan;
  final VoidCallback onCheckAgain;

  @override
  Widget build(BuildContext context) {
    final status = FaceScanCopy.folderStatus(scan);
    final (Widget icon, Color color) = switch (scan.status) {
      FolderScanStatus.completed => (
        const Icon(
          Icons.check_circle_outline,
          size: 18,
          color: AppColors.online,
        ),
        AppColors.textSecondary,
      ),
      FolderScanStatus.failed => (
        const Icon(Icons.error_outline, size: 18, color: AppColors.errorAccent),
        AppColors.errorAccent,
      ),
      FolderScanStatus.slow || FolderScanStatus.stillProcessing => (
        const Icon(Icons.schedule, size: 18, color: AppColors.primary),
        AppColors.primary,
      ),
      _ => (
        const SizedBox.square(
          dimension: 18,
          child: Padding(
            padding: EdgeInsets.all(AppSpacing.xxxs),
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.white54,
            ),
          ),
        ),
        AppColors.textSecondary,
      ),
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxxs),
            child: ExcludeSemantics(child: icon),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    status,
                    style: AppTextStyles.bodySmall.copyWith(color: color),
                  ),
                ],
              ),
            ),
          ),
          if (scan.status == FolderScanStatus.stillProcessing)
            TextButton(
              onPressed: onCheckAgain,
              child: const Text('Check again'),
            ),
        ],
      ),
    );
  }
}
