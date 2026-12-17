import 'package:flutter/material.dart';

import '../../../../app/colors.dart';
import '../../../../app/radii.dart';
import '../../../../app/spacing.dart';
import '../../../../app/text_styles.dart';
import '../../domain/entities/scan_folder.dart';

/// First two selected folders as removable chips, then "+n more".
class SelectedFolderChips extends StatelessWidget {
  const SelectedFolderChips({
    super.key,
    required this.folders,
    required this.onRemove,
    required this.onShowAll,
  });

  static const int visibleCount = 2;

  final List<ScanFolder> folders;

  /// Null while inputs are locked.
  final ValueChanged<ScanFolder>? onRemove;
  final VoidCallback? onShowAll;

  @override
  Widget build(BuildContext context) {
    if (folders.isEmpty) return const SizedBox.shrink();
    final hidden = folders.length - visibleCount;
    final shape = RoundedRectangleBorder(
      borderRadius: AppRadii.pillAll,
      side: const BorderSide(color: AppColors.white15),
    );
    final labelStyle = AppTextStyles.bodySmall.copyWith(
      color: AppColors.textPrimary,
    );

    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final folder in folders.take(visibleCount))
          InputChip(
            label: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 200),
              child: Text(folder.displayName, overflow: TextOverflow.ellipsis),
            ),
            labelStyle: labelStyle,
            backgroundColor: AppColors.surfaceVariant,
            shape: shape,
            deleteIcon: const Icon(Icons.close, size: 18),
            deleteIconColor: AppColors.white70,
            deleteButtonTooltipMessage: 'Remove ${folder.displayName}',
            onDeleted: onRemove == null ? null : () => onRemove!(folder),
            isEnabled: onRemove != null,
          ),
        if (hidden > 0)
          ActionChip(
            label: Text('+$hidden more'),
            labelStyle: labelStyle,
            backgroundColor: AppColors.surfaceVariant,
            shape: shape,
            tooltip: 'Show all selected folders',
            onPressed: onShowAll,
          ),
      ],
    );
  }
}
