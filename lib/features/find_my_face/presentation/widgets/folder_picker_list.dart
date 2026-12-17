import 'package:flutter/material.dart';

import '../../../../app/colors.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../providers/scan_folders_state.dart';
import 'folder_row.dart';

/// Folder list body of the picker: loading, error, empty, no-match, rows.
class FolderPickerList extends StatelessWidget {
  const FolderPickerList({
    super.key,
    required this.state,
    required this.scrollController,
    required this.onToggle,
    required this.onShown,
    required this.onRetry,
  });

  final ScanFoldersState state;
  final ScrollController scrollController;
  final bool Function(String externalId) onToggle;
  final void Function(String externalId) onShown;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    switch (state.status) {
      case FoldersLoadStatus.loading:
        return const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        );
      case FoldersLoadStatus.error:
        return AppErrorState(
          title: "Couldn't load your folders",
          description: state.errorMessage,
          onRetry: onRetry,
        );
      case FoldersLoadStatus.ready:
        break;
    }
    if (state.folders.isEmpty) {
      return const AppEmptyState(
        icon: Icons.folder_off_outlined,
        title: 'No shoot folders yet',
        description: 'Folders from your shoots will appear here.',
      );
    }
    final folders = state.filtered;
    if (folders.isEmpty) {
      return AppEmptyState(
        icon: Icons.search_off,
        title: 'No folders match "${state.query.trim()}"',
      );
    }
    return ListView.separated(
      controller: scrollController,
      itemCount: folders.length,
      separatorBuilder: (_, _) =>
          const Divider(height: 1, color: AppColors.dividerDark),
      itemBuilder: (context, index) {
        final folder = folders[index];
        final selected = state.isSelected(folder.externalId);
        return FolderRow(
          key: ValueKey(folder.externalId),
          folder: folder,
          selected: selected,
          indexState: state.statuses[folder.externalId]?.state,
          onTap: selected || !state.isAtCap
              ? () => onToggle(folder.externalId)
              : null,
          onFirstShown: () => onShown(folder.externalId),
        );
      },
    );
  }
}
