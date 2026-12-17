import '../../domain/entities/face_match.dart';
import '../../domain/entities/face_scan_job.dart';
import '../../domain/entities/face_scan_result.dart';
import 'face_scan_json.dart';

/// Parses face-scan job payloads (`POST …/jobs` and `GET …/jobs/{id}` → `data`).
abstract final class FaceScanJobModel {
  static FaceScanJob fromJson(Map<String, dynamic> json) {
    final externalId = FaceScanJson.string(json['externalId']);
    final resultJson = json['result'];
    return FaceScanJob(
      jobId: FaceScanJson.string(json['jobId']),
      externalId: externalId,
      status: parseStatus(json['status']),
      result: resultJson is Map
          ? resultFromJson(FaceScanJson.map(resultJson), externalId)
          : null,
      errorMessage: FaceScanJson.nullableString(json['errorMessage']),
    );
  }

  static FaceScanJobStatus parseStatus(Object? raw) {
    switch (raw?.toString().toLowerCase()) {
      case 'queued':
        return FaceScanJobStatus.queued;
      case 'processing':
        return FaceScanJobStatus.processing;
      case 'completed':
        return FaceScanJobStatus.completed;
      case 'failed':
        return FaceScanJobStatus.failed;
      default:
        return FaceScanJobStatus.unknown;
    }
  }

  static FaceScanResult resultFromJson(
    Map<String, dynamic> json,
    String fallbackExternalId,
  ) {
    final externalId =
        FaceScanJson.nullableString(json['externalId']) ?? fallbackExternalId;
    final matches = FaceScanJson.list(json['matches'])
        .map((e) => matchFromJson(FaceScanJson.map(e), externalId))
        .where((m) => m.path.isNotEmpty)
        .toList(growable: false);
    return FaceScanResult(
      matches: matches,
      noFaceDetectedInScanImage: FaceScanJson.boolean(
        json['noFaceDetectedInScanImage'],
      ),
    );
  }

  static FaceMatch matchFromJson(Map<String, dynamic> json, String externalId) {
    final path = FaceScanJson.string(json['path']);
    final name =
        FaceScanJson.nullableString(json['name']) ??
        (path.contains('/') ? path.substring(path.lastIndexOf('/') + 1) : path);
    return FaceMatch(
      path: path,
      name: name,
      score: FaceScanJson.number(json['score'] ?? json['confidence']),
      externalId: externalId,
      queryFacesDetected: FaceScanJson.integer(json['queryFacesDetected'], 1),
    );
  }
}
