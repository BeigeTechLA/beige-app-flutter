import 'package:flutter/foundation.dart';

/// Face-index readiness of a folder, as shown on the folder status label.
enum IndexState { preparing, ready, failed, unknown }

@immutable
class FolderIndexStatus {
  final String externalId;
  final IndexState state;
  final int totalCandidates;
  final int readyCandidates;
  final int failedCandidates;
  final double coverage;

  const FolderIndexStatus({
    required this.externalId,
    required this.state,
    this.totalCandidates = 0,
    this.readyCandidates = 0,
    this.failedCandidates = 0,
    this.coverage = 0,
  });
}
