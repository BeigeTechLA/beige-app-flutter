import 'package:flutter/foundation.dart';

import '../../domain/entities/face_scan_config.dart';
import '../../domain/entities/folder_index_status.dart';
import '../../domain/entities/scan_folder.dart';

enum FoldersLoadStatus { loading, ready, error }

@immutable
class ScanFoldersState {
  final FoldersLoadStatus status;
  final List<ScanFolder> folders;
  final String? errorMessage;
  final String query;

  /// Selected externalIds in the order the user picked them.
  final List<String> selectedIds;
  final Map<String, FolderIndexStatus> statuses;

  const ScanFoldersState({
    this.status = FoldersLoadStatus.loading,
    this.folders = const [],
    this.errorMessage,
    this.query = '',
    this.selectedIds = const [],
    this.statuses = const {},
  });

  /// Folders matching [query] (project or folder name). The backend returns
  /// the full list, so an empty result here is definitive.
  List<ScanFolder> get filtered {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return folders;
    return folders
        .where(
          (f) =>
              f.displayName.toLowerCase().contains(q) ||
              f.folderName.toLowerCase().contains(q),
        )
        .toList(growable: false);
  }

  List<ScanFolder> get selectedFolders {
    final byId = {for (final f in folders) f.externalId: f};
    return [
      for (final id in selectedIds)
        if (byId[id] != null) byId[id]!,
    ];
  }

  bool isSelected(String externalId) => selectedIds.contains(externalId);

  bool get isAtCap => selectedIds.length >= FaceScanConfig.maxFolders;

  /// "Select all" is offered only when every folder fits under the cap.
  bool get canSelectAll =>
      folders.isNotEmpty && folders.length <= FaceScanConfig.maxFolders;

  ScanFoldersState copyWith({
    FoldersLoadStatus? status,
    List<ScanFolder>? folders,
    String? errorMessage,
    bool clearError = false,
    String? query,
    List<String>? selectedIds,
    Map<String, FolderIndexStatus>? statuses,
  }) {
    return ScanFoldersState(
      status: status ?? this.status,
      folders: folders ?? this.folders,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      query: query ?? this.query,
      selectedIds: selectedIds ?? this.selectedIds,
      statuses: statuses ?? this.statuses,
    );
  }
}
