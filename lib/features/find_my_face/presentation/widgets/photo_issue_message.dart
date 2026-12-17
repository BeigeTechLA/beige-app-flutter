import 'package:flutter/material.dart';

import '../../../../app/colors.dart';
import '../../../../app/spacing.dart';
import '../../../../app/text_styles.dart';
import '../../domain/entities/face_scan_config.dart';
import '../../domain/entities/query_photo.dart';

/// Inline error for a photo that can't be used (a real problem → error style).
class PhotoIssueMessage extends StatelessWidget {
  const PhotoIssueMessage({super.key, required this.issue});

  final QueryPhotoIssue issue;

  static String textFor(QueryPhotoIssue issue) => switch (issue) {
    QueryPhotoIssue.tooLarge =>
      'This photo is over ${FaceScanConfig.maxPhotoBytes ~/ (1024 * 1024)}MB. '
          'Choose a smaller one.',
    QueryPhotoIssue.unsupportedFormat => 'Use a JPEG or PNG photo.',
    QueryPhotoIssue.unreadable => "We couldn't read that photo. Try another.",
  };

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline,
            size: 18,
            color: AppColors.errorAccent,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              textFor(issue),
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.errorAccent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
