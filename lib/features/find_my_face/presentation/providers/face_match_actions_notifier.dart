import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/firebase/analytics_events.dart';
import '../../../../core/firebase/analytics_service.dart';
import '../../domain/entities/face_match.dart';
import '../../domain/repositories/find_my_face_repository.dart';
import 'face_match_actions_state.dart';
import 'find_my_face_providers.dart';

/// Download / share for the photo viewer. One action at a time; the UI
/// reacts to [FaceMatchActionsState.status] via `ref.listen`.
class FaceMatchActionsNotifier extends Notifier<FaceMatchActionsState> {
  late FindMyFaceRepository _repo;
  late Future<void> Function(String filePath) _shareFile;
  late CancelToken _cancelToken;

  @override
  FaceMatchActionsState build() {
    _repo = ref.watch(findMyFaceRepositoryProvider);
    _shareFile = ref.watch(shareFileProvider);
    _cancelToken = CancelToken();
    ref.onDispose(() => _cancelToken.cancel());
    return const FaceMatchActionsState();
  }

  Future<void> download(FaceMatch match) =>
      _run(match, FaceMatchAction.download);

  Future<void> share(FaceMatch match) => _run(match, FaceMatchAction.share);

  Future<void> _run(FaceMatch match, FaceMatchAction action) async {
    if (state.isRunning) return;
    final forSharing = action == FaceMatchAction.share;
    state = FaceMatchActionsState(
      action: action,
      status: FaceMatchActionStatus.running,
    );

    final result = await _repo.downloadPhoto(
      path: match.path,
      fileName: match.name,
      forSharing: forSharing,
      cancelToken: _cancelToken,
      onProgress: (received, total) {
        if (!ref.mounted) return;
        state = FaceMatchActionsState(
          action: action,
          status: FaceMatchActionStatus.running,
          progress: total > 0 ? received / total : null,
        );
      },
    );
    if (!ref.mounted) return;

    final savedPath = result.fold((_) => null, (path) => path);
    if (savedPath == null) {
      state = FaceMatchActionsState(
        action: action,
        status: FaceMatchActionStatus.failed,
        errorMessage: result.fold((e) => e.message, (_) => null),
      );
      return;
    }

    if (forSharing) {
      try {
        await _shareFile(savedPath);
      } catch (_) {
        if (!ref.mounted) return;
        state = const FaceMatchActionsState(
          action: FaceMatchAction.share,
          status: FaceMatchActionStatus.failed,
        );
        return;
      }
    }
    if (!ref.mounted) return;
    state = FaceMatchActionsState(
      action: action,
      status: FaceMatchActionStatus.succeeded,
      progress: 1,
    );
    AnalyticsService.logEvent(
      forSharing
          ? AnalyticsEvents.faceMatchShared
          : AnalyticsEvents.faceMatchDownloaded,
    );
  }
}

final faceMatchActionsProvider =
    NotifierProvider.autoDispose<
      FaceMatchActionsNotifier,
      FaceMatchActionsState
    >(FaceMatchActionsNotifier.new);
