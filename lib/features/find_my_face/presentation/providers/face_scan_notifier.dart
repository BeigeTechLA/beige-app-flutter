import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/firebase/analytics_events.dart';
import '../../../../core/firebase/analytics_service.dart';
import '../../domain/entities/face_match.dart';
import '../../domain/entities/face_scan_config.dart';
import '../../domain/entities/face_scan_job.dart';
import '../../domain/entities/query_photo.dart';
import '../../domain/repositories/find_my_face_repository.dart';
import '../../domain/services/query_photo_validator.dart';
import '../../domain/services/run_bounded.dart';
import 'face_scan_state.dart';
import 'find_my_face_providers.dart';

/// Orchestrates one Find My Face search:
/// validate photo → upload once → one job per folder → poll → merge matches.
///
/// Lifecycle: the screen calls [pause]/[resume] on app background/foreground.
/// Leaving the screen disposes this notifier, cancelling all requests and
/// timers (server jobs keep running harmlessly).
class FaceScanNotifier extends Notifier<FaceScanState> {
  static const String folderFailedMessage = "Couldn't search this folder";

  late FindMyFaceRepository _repo;
  late QueryPhotoValidator _validator;
  late DateTime Function() _now;

  CancelToken? _session;
  Timer? _pollTimer;
  bool _paused = false;
  String? _scanImagePath;
  String _photoSource = 'gallery';
  DateTime? _searchStartedAt;
  final Set<String> _pollInFlight = {};

  @override
  FaceScanState build() {
    _repo = ref.watch(findMyFaceRepositoryProvider);
    _validator = ref.watch(queryPhotoValidatorProvider);
    _now = ref.watch(faceScanNowProvider);
    ref.onDispose(() {
      _session?.cancel();
      _stopTimer();
    });
    return const FaceScanState();
  }

  // ── Photo ────────────────────────────────────────────────────────────

  /// [source] is `camera` or `gallery` (analytics only).
  Future<void> setPhoto(File file, {String source = 'gallery'}) async {
    if (state.isBusy) return;
    _photoSource = source;
    final result = await _validator.validate(file);
    if (!ref.mounted || state.isBusy) return;
    state = result.fold(
      (issue) => state.copyWith(clearPhoto: true, photoIssue: issue),
      (photo) => state.copyWith(
        photo: photo,
        clearPhotoIssue: true,
        photoChangedSinceSearch: state.hasSearched,
      ),
    );
  }

  void clearPhoto() {
    if (state.isBusy) return;
    state = state.copyWith(
      clearPhoto: true,
      clearPhotoIssue: true,
      photoChangedSinceSearch: state.hasSearched,
    );
  }

  // ── Search ───────────────────────────────────────────────────────────

  Future<void> startSearch(List<String> folderIds) async {
    final photo = state.photo;
    final ids = folderIds.toSet().take(FaceScanConfig.maxFolders).toList();
    if (state.isBusy || photo == null || ids.isEmpty) return;

    final token = _newSession();
    _searchStartedAt = _now();
    AnalyticsService.logEvent(
      AnalyticsEvents.faceScanStarted,
      params: {'folder_count': ids.length, 'source': _photoSource},
    );
    state = FaceScanState(
      photo: photo,
      phase: ScanPhase.uploading,
      searchedFolderIds: ids,
    );

    final uploadError = await _uploadPhoto(
      photo,
      ids.first,
      token,
      trackProgress: true,
    );
    if (!_alive(token)) return;
    if (uploadError != null) {
      state = state.copyWith(
        phase: ScanPhase.uploadError,
        uploadErrorMessage: uploadError,
      );
      return;
    }

    final startedAt = _now();
    state = state.copyWith(
      phase: ScanPhase.searching,
      uploadProgress: 1,
      folders: {
        for (final id in ids)
          id: FolderScan(
            externalId: id,
            status: FolderScanStatus.creating,
            startedAt: startedAt,
          ),
      },
    );

    await _createJobs(ids, token);
    if (!_alive(token)) return;
    _ensurePolling();
    _maybeFinish();
  }

  /// Stops the search locally. Matches found so far stay visible.
  void cancel() {
    if (!state.isBusy) return;
    _session?.cancel();
    _stopTimer();
    _pollInFlight.clear();
    state = state.copyWith(phase: ScanPhase.cancelled);
    AnalyticsService.logEvent(AnalyticsEvents.faceScanCancelled);
  }

  /// Re-creates jobs for failed folders with the same uploaded photo. If
  /// every re-create fails (e.g. the query photo expired server-side), the
  /// photo is uploaded again once and jobs are re-created.
  Future<void> retryFailed() async {
    final photo = state.photo;
    final ids = state.failedFolderIds;
    if (state.isBusy || photo == null || ids.isEmpty) return;

    final token = _newSession();
    AnalyticsService.logEvent(
      AnalyticsEvents.faceScanRetry,
      params: {'folder_count': ids.length},
    );
    _markCreating(ids);
    state = state.copyWith(phase: ScanPhase.searching);

    var failures = _scanImagePath == null
        ? ids.length
        : await _createJobs(ids, token);
    if (!_alive(token)) return;

    if (failures == ids.length) {
      final uploadError = await _uploadPhoto(photo, ids.first, token);
      if (!_alive(token)) return;
      if (uploadError == null) {
        _markCreating(ids);
        failures = await _createJobs(ids, token);
        if (!_alive(token)) return;
      } else {
        for (final id in ids) {
          _updateFolder(
            id,
            (f) => f.copyWith(
              status: FolderScanStatus.failed,
              errorMessage: uploadError,
            ),
          );
        }
      }
    }
    _ensurePolling();
    _maybeFinish();
  }

  /// Resumes polling a folder that hit the local hard stop. The backend job
  /// was never cancelled, so the same jobId is polled again.
  void checkAgain(String externalId) {
    final folder = state.folders[externalId];
    if (folder == null || folder.status != FolderScanStatus.stillProcessing) {
      return;
    }
    if (_session == null || _session!.isCancelled) _session = CancelToken();
    _updateFolder(
      externalId,
      (f) => f.copyWith(status: FolderScanStatus.processing, startedAt: _now()),
    );
    state = state.copyWith(phase: ScanPhase.searching);
    _ensurePolling();
    _tick();
  }

  // ── App lifecycle ────────────────────────────────────────────────────

  void pause() {
    _paused = true;
    _stopTimer();
  }

  /// Polls immediately on return, then resumes the normal cadence.
  void resume() {
    if (!_paused) return;
    _paused = false;
    if (state.phase != ScanPhase.searching) return;
    _tick();
    _ensurePolling();
  }

  // ── Internals ────────────────────────────────────────────────────────

  CancelToken _newSession() {
    _session?.cancel();
    _stopTimer();
    _pollInFlight.clear();
    return _session = CancelToken();
  }

  bool _alive(CancelToken token) => ref.mounted && !token.isCancelled;

  /// Returns an error message, or null on success.
  Future<String?> _uploadPhoto(
    QueryPhoto photo,
    String externalId,
    CancelToken token, {
    bool trackProgress = false,
  }) async {
    final policyResult = await _repo.requestUploadPolicy(
      externalId: externalId,
      contentType: photo.contentType,
      fileSize: photo.sizeBytes,
      cancelToken: token,
    );
    if (!_alive(token)) return null;
    final policy = policyResult.fold((_) => null, (p) => p);
    if (policy == null) {
      return policyResult.fold((e) => e.message, (_) => null);
    }

    final uploadResult = await _repo.uploadQueryPhoto(
      policy: policy,
      file: photo.file,
      contentType: photo.contentType,
      cancelToken: token,
      onProgress: trackProgress
          ? (sent, total) {
              if (total > 0 && _alive(token)) {
                state = state.copyWith(uploadProgress: sent / total);
              }
            }
          : null,
    );
    return uploadResult.fold((e) => e.message, (_) {
      _scanImagePath = policy.scanImagePath;
      return null;
    });
  }

  /// Returns how many job creations failed.
  Future<int> _createJobs(List<String> ids, CancelToken token) async {
    final scanImagePath = _scanImagePath;
    if (scanImagePath == null) return ids.length;
    var failures = 0;
    await runBounded(ids, FaceScanConfig.maxConcurrentRequests, (id) async {
      final result = await _repo.createScanJob(
        externalId: id,
        scanImagePath: scanImagePath,
        cancelToken: token,
      );
      if (!_alive(token)) return;
      result.fold(
        (error) {
          failures++;
          _updateFolder(
            id,
            (f) => f.copyWith(
              status: FolderScanStatus.failed,
              errorMessage: error.message,
            ),
          );
        },
        (job) {
          _updateFolder(
            id,
            (f) =>
                f.copyWith(jobId: job.jobId, status: FolderScanStatus.queued),
          );
          _applyJob(id, job);
        },
      );
    });
    return failures;
  }

  void _markCreating(List<String> ids) {
    final startedAt = _now();
    for (final id in ids) {
      _updateFolder(
        id,
        (f) => f.copyWith(
          status: FolderScanStatus.creating,
          startedAt: startedAt,
          clearError: true,
        ),
      );
    }
  }

  void _ensurePolling() {
    if (_paused || (_pollTimer?.isActive ?? false)) return;
    if (state.phase != ScanPhase.searching) return;
    _pollTimer = Timer.periodic(FaceScanConfig.pollInterval, (_) => _tick());
  }

  void _stopTimer() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  void _tick() {
    final token = _session;
    if (_paused || token == null || !_alive(token)) return;
    _applyElapsed();
    final targets = state.folders.values
        .where((f) => f.isPollable && !_pollInFlight.contains(f.externalId))
        .toList();
    _pollInFlight.addAll(targets.map((f) => f.externalId));
    unawaited(
      runBounded(
        targets,
        FaceScanConfig.maxConcurrentRequests,
        (f) => _poll(f, token),
      ),
    );
    _maybeFinish();
  }

  Future<void> _poll(FolderScan folder, CancelToken token) async {
    try {
      final result = await _repo.getScanJob(
        jobId: folder.jobId!,
        externalId: folder.externalId,
        cancelToken: token,
      );
      if (!_alive(token)) return;
      // Transient poll errors are ignored; the next tick retries and the
      // hard stop bounds the total wait.
      result.fold((_) {}, (job) => _applyJob(folder.externalId, job));
    } finally {
      _pollInFlight.remove(folder.externalId);
    }
    if (_alive(token)) _maybeFinish();
  }

  void _applyElapsed() {
    final now = _now();
    for (final f in state.folders.values) {
      if (!f.isPollable) continue;
      final elapsed = now.difference(f.startedAt);
      if (elapsed >= FaceScanConfig.hardStopAfter) {
        _updateFolder(
          f.externalId,
          (x) => x.copyWith(status: FolderScanStatus.stillProcessing),
        );
      } else if (elapsed >= FaceScanConfig.slowAfter &&
          f.status != FolderScanStatus.slow) {
        _updateFolder(
          f.externalId,
          (x) => x.copyWith(status: FolderScanStatus.slow),
        );
      }
    }
  }

  void _applyJob(String externalId, FaceScanJob job) {
    switch (job.status) {
      case FaceScanJobStatus.completed:
        final result = job.result;
        _updateFolder(
          externalId,
          (f) => f.copyWith(
            status: FolderScanStatus.completed,
            matches: result?.matches ?? const [],
            noFaceDetected: result?.noFaceDetectedInScanImage ?? false,
            queryFacesDetected: result?.queryFacesDetected ?? 0,
            clearError: true,
          ),
        );
        _recomputeMatches();
      case FaceScanJobStatus.failed:
        _updateFolder(
          externalId,
          (f) => f.copyWith(
            status: FolderScanStatus.failed,
            errorMessage: job.errorMessage ?? folderFailedMessage,
          ),
        );
      case FaceScanJobStatus.queued:
      case FaceScanJobStatus.processing:
      case FaceScanJobStatus.unknown:
        _updateFolder(externalId, (f) {
          // Keep timing-derived states; only upgrade queued → processing.
          if (f.status == FolderScanStatus.slow ||
              f.status == FolderScanStatus.stillProcessing) {
            return f;
          }
          return f.copyWith(
            status: job.status == FaceScanJobStatus.processing
                ? FolderScanStatus.processing
                : f.status == FolderScanStatus.creating
                ? FolderScanStatus.queued
                : f.status,
          );
        });
    }
  }

  void _updateFolder(String id, FolderScan Function(FolderScan) update) {
    final current = state.folders[id];
    if (current == null) return;
    state = state.copyWith(folders: {...state.folders, id: update(current)});
  }

  void _recomputeMatches() {
    final best = <String, FaceMatch>{};
    for (final id in state.searchedFolderIds) {
      final folder = state.folders[id];
      if (folder == null || folder.status != FolderScanStatus.completed) {
        continue;
      }
      for (final m in folder.matches) {
        final existing = best[m.path];
        if (existing == null || m.score > existing.score) best[m.path] = m;
      }
    }
    final merged = best.values.toList()
      ..sort((a, b) => b.score.compareTo(a.score));
    state = state.copyWith(matches: merged);
  }

  void _maybeFinish() {
    if (state.phase != ScanPhase.searching) return;
    if (state.folders.values.any((f) => f.isActive)) return;
    _stopTimer();
    state = state.copyWith(phase: ScanPhase.done);
    final startedAt = _searchStartedAt;
    AnalyticsService.logEvent(
      AnalyticsEvents.faceScanCompleted,
      params: {
        'match_count': state.matches.length,
        'failed_folders': state.failedFolderIds.length,
        if (startedAt != null)
          'duration_ms': _now().difference(startedAt).inMilliseconds,
      },
    );
  }
}

final faceScanProvider =
    NotifierProvider.autoDispose<FaceScanNotifier, FaceScanState>(
      FaceScanNotifier.new,
    );
