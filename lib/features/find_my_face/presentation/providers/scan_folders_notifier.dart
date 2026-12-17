import 'dart:collection';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/face_scan_config.dart';
import '../../domain/repositories/find_my_face_repository.dart';
import 'find_my_face_providers.dart';
import 'scan_folders_state.dart';

/// Folder list, search, selection (capped) and lazily-fetched index status.
class ScanFoldersNotifier extends Notifier<ScanFoldersState> {
  late FindMyFaceRepository _repo;
  late CancelToken _cancelToken;

  final Queue<String> _statusQueue = Queue<String>();
  final Set<String> _statusRequested = {};
  int _statusActive = 0;

  @override
  ScanFoldersState build() {
    _repo = ref.watch(findMyFaceRepositoryProvider);
    _cancelToken = CancelToken();
    ref.onDispose(() => _cancelToken.cancel());
    Future.microtask(load);
    return const ScanFoldersState();
  }

  Future<void> load() async {
    state = state.copyWith(status: FoldersLoadStatus.loading, clearError: true);
    final result = await _repo.getFolders(cancelToken: _cancelToken);
    if (!ref.mounted) return;
    result.fold(
      (error) => state = state.copyWith(
        status: FoldersLoadStatus.error,
        errorMessage: error.message,
      ),
      (folders) {
        final ids = folders.map((f) => f.externalId).toSet();
        state = state.copyWith(
          status: FoldersLoadStatus.ready,
          folders: folders,
          // Drop selections that no longer exist after a reload.
          selectedIds: state.selectedIds.where(ids.contains).toList(),
        );
      },
    );
  }

  void setQuery(String query) => state = state.copyWith(query: query);

  /// Returns false when selecting would exceed [FaceScanConfig.maxFolders].
  bool toggle(String externalId) {
    if (state.isSelected(externalId)) {
      remove(externalId);
      return true;
    }
    if (state.isAtCap) return false;
    state = state.copyWith(selectedIds: [...state.selectedIds, externalId]);
    return true;
  }

  void remove(String externalId) {
    state = state.copyWith(
      selectedIds: state.selectedIds.where((id) => id != externalId).toList(),
    );
  }

  void selectAll() {
    if (!state.canSelectAll) return;
    state = state.copyWith(
      selectedIds: state.folders.map((f) => f.externalId).toList(),
    );
  }

  void clear() => state = state.copyWith(selectedIds: const []);

  /// Lazily fetches a folder's index status (once; failures stay silent).
  void requestStatus(String externalId) {
    if (!_statusRequested.add(externalId)) return;
    _statusQueue.add(externalId);
    _pumpStatusQueue();
  }

  void _pumpStatusQueue() {
    while (_statusActive < FaceScanConfig.maxConcurrentRequests &&
        _statusQueue.isNotEmpty) {
      final id = _statusQueue.removeFirst();
      _statusActive++;
      _fetchStatus(id).whenComplete(() {
        _statusActive--;
        if (ref.mounted) _pumpStatusQueue();
      });
    }
  }

  Future<void> _fetchStatus(String externalId) async {
    final result = await _repo.getIndexStatus(
      externalId,
      cancelToken: _cancelToken,
    );
    if (!ref.mounted) return;
    result.fold(
      (_) {},
      (status) => state = state.copyWith(
        statuses: {...state.statuses, externalId: status},
      ),
    );
  }
}

final scanFoldersProvider =
    NotifierProvider.autoDispose<ScanFoldersNotifier, ScanFoldersState>(
      ScanFoldersNotifier.new,
    );
