import 'package:flutter/foundation.dart';

/// A shoot folder (external file-manager workspace) the user can scan.
@immutable
class ScanFolder {
  final String externalId;
  final String folderName;
  final String? projectName;
  final int fileCount;

  const ScanFolder({
    required this.externalId,
    required this.folderName,
    this.projectName,
    this.fileCount = 0,
  });

  /// Human-friendly name: project name when present, else folder name.
  String get displayName {
    final project = projectName?.trim();
    return (project == null || project.isEmpty) ? folderName : project;
  }

  @override
  bool operator ==(Object other) =>
      other is ScanFolder && other.externalId == externalId;

  @override
  int get hashCode => externalId.hashCode;
}
