import 'package:flutter/material.dart';

import '../../../../app/colors.dart';
import '../../../../app/radii.dart';
import '../../../../app/spacing.dart';
import '../../../../app/text_styles.dart';

/// Dropdown-style field that opens the folder picker sheet.
class FolderSelectField extends StatelessWidget {
  const FolderSelectField({
    super.key,
    required this.selectedCount,
    required this.onTap,
  });

  final int selectedCount;

  /// Null while inputs are locked (search running).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final label = selectedCount == 0
        ? 'Choose folders'
        : '$selectedCount ${selectedCount == 1 ? 'folder' : 'folders'} selected';

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: AppColors.surface,
        borderRadius: AppRadii.lgAll,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.lgAll,
          child: Container(
            constraints: const BoxConstraints(minHeight: AppSpacing.jumbo),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.base,
              vertical: AppSpacing.md,
            ),
            decoration: BoxDecoration(
              borderRadius: AppRadii.lgAll,
              border: Border.all(color: AppColors.white15),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: AppTextStyles.bodyLarge.copyWith(
                      color: enabled
                          ? AppColors.textPrimary
                          : AppColors.textTertiary,
                    ),
                  ),
                ),
                Icon(
                  Icons.expand_more,
                  color: enabled ? AppColors.white70 : AppColors.white30,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
