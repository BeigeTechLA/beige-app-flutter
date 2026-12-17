import 'package:flutter/foundation.dart';

import '../../domain/entities/face_match.dart';
import '../../domain/entities/query_photo.dart';

/// Overall search stage.
enum ScanPhase { idle, uploading, searching, done, cancelled, uploadError }

/// Per-folder progress within one search.
enum FolderScanStatus {
  creating,
  queued,
  processing,

  /// Past `slowAfter`; still polling ("Taking longer than usual").
  slow,

  /// Past `hardStopAfter`; polling stopped locally — the backend may still be
  /// working, so the UI offers "Check again".
  stillProcessing,
  completed,
  failed,
}

@immutable
class FolderScan {
  final String externalId;
  final String? jobId;
  final FolderScanStatus status;
  final DateTime startedAt;
  final List<FaceMatch> matches;
  final String? errorMessage;
  final bool noFaceDetected;
  final int queryFacesDetected;

  const FolderScan({
    required this.externalId,
    required this.status,
    required this.startedAt,
    this.jobId,
    this.matches = const [],
    this.errorMessage,
    this.noFaceDetected = false,
    this.queryFacesDetected = 0,
  });

  /// Still being worked on (counts as "searching").
  bool get isActive =>
      status == FolderScanStatus.creating ||
      status == FolderScanStatus.queued ||
      status == FolderScanStatus.processing ||
      status == FolderScanStatus.slow;

  bool get isPollable =>
      jobId != null &&
      (status == FolderScanStatus.queued ||
          status == FolderScanStatus.processing ||
          status == FolderScanStatus.slow);

  FolderScan copyWith({
    String? jobId,
    FolderScanStatus? status,
    DateTime? startedAt,
    List<FaceMatch>? matches,
    String? errorMessage,
    bool clearError = false,
    bool? noFaceDetected,
    int? queryFacesDetected,
  }) {
    return FolderScan(
      externalId: externalId,
      jobId: jobId ?? this.jobId,
      status: status ?? this.status,
      startedAt: startedAt ?? this.startedAt,
      matches: matches ?? this.matches,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      noFaceDetected: noFaceDetected ?? this.noFaceDetected,
      queryFacesDetected: queryFacesDetected ?? this.queryFacesDetected,
    );
  }
}

@immutable
class FaceScanState {
  final QueryPhoto? photo;
  final QueryPhotoIssue? photoIssue;
  final ScanPhase phase;

  /// 0..1 while uploading the query photo.
  final double uploadProgress;
  final String? uploadErrorMessage;

  /// Folders included in the current/last search, in selection order.
  final List<String> searchedFolderIds;
  final Map<String, FolderScan> folders;

  /// Merged matches: deduped by path (best score kept), best first.
  final List<FaceMatch> matches;

  /// True when the photo was replaced after the last search started.
  final bool photoChangedSinceSearch;

  const FaceScanState({
    this.photo,
    this.photoIssue,
    this.phase = ScanPhase.idle,
    this.uploadProgress = 0,
    this.uploadErrorMessage,
    this.searchedFolderIds = const [],
    this.folders = const {},
    this.matches = const [],
    this.photoChangedSinceSearch = false,
  });

  /// Inputs are locked while uploading or searching.
  bool get isBusy =>
      phase == ScanPhase.uploading || phase == ScanPhase.searching;

  bool get hasSearched => phase != ScanPhase.idle;

  int get totalFolders => searchedFolderIds.length;

  int get completedFolders => folders.values
      .where((f) => f.status == FolderScanStatus.completed)
      .length;

  int get activeFolders => folders.values.where((f) => f.isActive).length;

  List<String> get failedFolderIds => [
    for (final id in searchedFolderIds)
      if (folders[id]?.status == FolderScanStatus.failed) id,
  ];

  List<String> get stillProcessingFolderIds => [
    for (final id in searchedFolderIds)
      if (folders[id]?.status == FolderScanStatus.stillProcessing) id,
  ];

  bool get anySlow =>
      folders.values.any((f) => f.status == FolderScanStatus.slow);

  /// "No photos found" only when *every* folder completed with no matches.
  bool get isDefinitelyEmpty =>
      phase == ScanPhase.done &&
      totalFolders > 0 &&
      completedFolders == totalFolders &&
      matches.isEmpty;

  /// Query photo had no detectable face (reported by any completed folder).
  bool get noFaceDetected => folders.values.any(
    (f) => f.status == FolderScanStatus.completed && f.noFaceDetected,
  );

  bool get multipleFacesDetected =>
      folders.values.any((f) => f.queryFacesDetected > 1);

  /// Results no longer reflect the current inputs (selection or photo).
  bool isStaleFor(Iterable<String> selectedIds) {
    if (phase != ScanPhase.done && phase != ScanPhase.cancelled) return false;
    return photoChangedSinceSearch ||
        !setEquals(selectedIds.toSet(), searchedFolderIds.toSet());
  }

  FaceScanState copyWith({
    QueryPhoto? photo,
    bool clearPhoto = false,
    QueryPhotoIssue? photoIssue,
    bool clearPhotoIssue = false,
    ScanPhase? phase,
    double? uploadProgress,
    String? uploadErrorMessage,
    bool clearUploadError = false,
    List<String>? searchedFolderIds,
    Map<String, FolderScan>? folders,
    List<FaceMatch>? matches,
    bool? photoChangedSinceSearch,
  }) {
    return FaceScanState(
      photo: clearPhoto ? null : (photo ?? this.photo),
      photoIssue: clearPhotoIssue ? null : (photoIssue ?? this.photoIssue),
      phase: phase ?? this.phase,
      uploadProgress: uploadProgress ?? this.uploadProgress,
      uploadErrorMessage: clearUploadError
          ? null
          : (uploadErrorMessage ?? this.uploadErrorMessage),
      searchedFolderIds: searchedFolderIds ?? this.searchedFolderIds,
      folders: folders ?? this.folders,
      matches: matches ?? this.matches,
      photoChangedSinceSearch:
          photoChangedSinceSearch ?? this.photoChangedSinceSearch,
    );
  }
}
