import 'package:flutter/foundation.dart';

import 'face_scan_result.dart';

enum FaceScanJobStatus { queued, processing, completed, failed, unknown }

/// Server-side face-scan job for one folder.
@immutable
class FaceScanJob {
  final String jobId;
  final String externalId;
  final FaceScanJobStatus status;
  final FaceScanResult? result;
  final String? errorMessage;

  const FaceScanJob({
    required this.jobId,
    required this.externalId,
    required this.status,
    this.result,
    this.errorMessage,
  });

  /// Polling stops once the job is completed or failed.
  bool get isTerminal =>
      status == FaceScanJobStatus.completed ||
      status == FaceScanJobStatus.failed;
}
