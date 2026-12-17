import 'package:flutter/foundation.dart';

/// One matched photo returned by a face-scan job.
///
/// [score] is used only for ordering/dedupe — never shown to users.
@immutable
class FaceMatch {
  final String path;
  final String name;
  final double score;
  final String externalId;
  final int queryFacesDetected;

  const FaceMatch({
    required this.path,
    required this.name,
    required this.score,
    required this.externalId,
    this.queryFacesDetected = 1,
  });
}
