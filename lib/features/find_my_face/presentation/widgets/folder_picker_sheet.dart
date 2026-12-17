import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/colors.dart';
import '../../../../app/radii.dart';
import '../../../../app/spacing.dart';
import '../../../../app/text_styles.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_search_field.dart';
import '../../domain/entities/face_scan_config.dart';
import '../providers/scan_folders_notifier.dart';
import 'folder_picker_list.dart';
import 'sheet_grabber.dart';

/// Bottom sheet to search and select shoot folders (max 10 per search).
class FolderPickerSheet extends ConsumerStatefulWidget {
  const FolderPickerSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.transparent,
      builder: (_) => const FolderPickerSheet(),
    );
  }

  @override
  ConsumerState<FolderPickerSheet> createState() => _FolderPickerSheetState();
}

class _FolderPickerSheetState extends ConsumerState<FolderPickerSheet> {
  late final TextEditingController _search;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(text: ref.read(scanFoldersProvider).query);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(scanFoldersProvider);
    final notifier = ref.read(scanFoldersProvider.notifier);
    final selectedCount = state.selectedIds.length;

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) => Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadii.topSheet,
        ),
        child: Column(
          children: [
            const SheetGrabber(),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.base,
                AppSpacing.sm,
                AppSpacing.base,
                AppSpacing.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            'Choose folders',
                            style: AppTextStyles.titleMedium.copyWith(
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                      Text(
                        '$selectedCount of ${FaceScanConfig.maxFolders}',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppSearchField(
                    controller: _search,
                    hintText: 'Search folders',
                    onChanged: notifier.setQuery,
                    onClear: () => notifier.setQuery(''),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      if (state.canSelectAll)
                        TextButton(
                          onPressed: notifier.selectAll,
                          child: const Text('Select all'),
                        ),
                      TextButton(
                        onPressed: selectedCount == 0 ? null : notifier.clear,
                        child: const Text('Clear'),
                      ),
                    ],
                  ),
                  if (state.isAtCap)
                    Text(
                      'Up to ${FaceScanConfig.maxFolders} folders per search.',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppColors.dividerDark),
            Expanded(
              child: FolderPickerList(
                state: state,
                scrollController: scrollController,
                onToggle: notifier.toggle,
                onShown: notifier.requestStatus,
                onRetry: notifier.load,
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.base),
                child: AppButton(
                  label: selectedCount == 0 ? 'Done' : 'Done ($selectedCount)',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
