import 'package:flutter/material.dart';

import '../../../../app/colors.dart';
import '../../../../app/spacing.dart';
import '../../../../app/text_styles.dart';
import '../../domain/entities/folder_index_status.dart';
import '../../domain/entities/scan_folder.dart';
import 'index_status_label.dart';

/// One folder in the picker: project name first, technical name below.
///
/// [onFirstShown] fires once after the row is first laid out, so the
/// index status is fetched lazily only for rows the user actually sees.
class FolderRow extends StatefulWidget {
  const FolderRow({
    super.key,
    required this.folder,
    required this.selected,
    required this.onTap,
    required this.onFirstShown,
    this.indexState,
  });

  final ScanFolder folder;
  final bool selected;

  /// Null when the row can't be selected (folder cap reached).
  final VoidCallback? onTap;
  final VoidCallback onFirstShown;
  final IndexState? indexState;

  @override
  State<FolderRow> createState() => _FolderRowState();
}

class _FolderRowState extends State<FolderRow> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onFirstShown();
    });
  }

  @override
  Widget build(BuildContext context) {
    final folder = widget.folder;
    final enabled = widget.onTap != null;
    final showSubtitle = folder.displayName != folder.folderName;

    return Material(
      color: widget.selected ? AppColors.primary20 : AppColors.transparent,
      child: InkWell(
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.base,
            vertical: AppSpacing.md,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Checkbox(
                  value: widget.selected,
                  onChanged: enabled ? (_) => widget.onTap!() : null,
                  activeColor: AppColors.primary,
                  checkColor: AppColors.onPrimary,
                  side: BorderSide(
                    color: enabled ? AppColors.white70 : AppColors.white30,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: MergeSemantics(
                  child: Semantics(
                    checked: widget.selected,
                    enabled: enabled,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          folder.displayName,
                          style: AppTextStyles.bodyLarge.copyWith(
                            color: enabled
                                ? AppColors.textPrimary
                                : AppColors.textTertiary,
                          ),
                        ),
                        if (showSubtitle) ...[
                          const SizedBox(height: AppSpacing.xxxs),
                          Text(
                            folder.folderName,
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                        if (widget.indexState != null &&
                            widget.indexState != IndexState.unknown) ...[
                          const SizedBox(height: AppSpacing.xxs),
                          IndexStatusLabel(state: widget.indexState!),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
