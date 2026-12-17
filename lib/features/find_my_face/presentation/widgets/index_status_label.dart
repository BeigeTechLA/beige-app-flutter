import 'package:flutter/material.dart';

import '../../../../app/colors.dart';
import '../../../../app/spacing.dart';
import '../../../../app/text_styles.dart';
import '../../domain/entities/folder_index_status.dart';

/// Folder face-index status as icon + text (readable without colour).
class IndexStatusLabel extends StatelessWidget {
  const IndexStatusLabel({super.key, required this.state});

  final IndexState state;

  @override
  Widget build(BuildContext context) {
    final (IconData? icon, String text, Color? color) = switch (state) {
      IndexState.preparing => (
        Icons.hourglass_top,
        'Preparing',
        AppColors.primary,
      ),
      IndexState.ready => (
        Icons.check_circle_outline,
        'Ready',
        AppColors.online,
      ),
      IndexState.failed => (
        Icons.error_outline,
        'Indexing failed',
        AppColors.errorAccent,
      ),
      IndexState.unknown => (null, '', null),
    };
    if (icon == null || color == null) return const SizedBox.shrink();

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: AppSpacing.xxs),
        Flexible(
          child: Text(
            text,
            style: AppTextStyles.labelSmall.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
