import 'package:flutter/foundation.dart';

enum FaceMatchAction { download, share }

enum FaceMatchActionStatus { idle, running, succeeded, failed }

/// Progress/outcome of a download or share in the photo viewer.
@immutable
class FaceMatchActionsState {
  final FaceMatchAction? action;
  final FaceMatchActionStatus status;

  /// 0..1, or null when the total size is unknown.
  final double? progress;
  final String? errorMessage;

  const FaceMatchActionsState({
    this.action,
    this.status = FaceMatchActionStatus.idle,
    this.progress,
    this.errorMessage,
  });

  bool get isRunning => status == FaceMatchActionStatus.running;
}
