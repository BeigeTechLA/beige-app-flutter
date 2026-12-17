import 'package:flutter/foundation.dart';

import 'face_match.dart';

/// Result payload of a completed face-scan job.
@immutable
class FaceScanResult {
  final List<FaceMatch> matches;
  final bool noFaceDetectedInScanImage;

  const FaceScanResult({
    required this.matches,
    this.noFaceDetectedInScanImage = false,
  });

  /// Faces found in the query photo. Reported per match by the API, so it
  /// is only known when there is at least one match (0 = unknown).
  int get queryFacesDetected => matches.isEmpty
      ? 0
      : matches
            .map((m) => m.queryFacesDetected)
            .reduce((a, b) => a > b ? a : b);
}
