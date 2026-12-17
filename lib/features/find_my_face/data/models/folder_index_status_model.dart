import '../../domain/entities/folder_index_status.dart';
import 'face_scan_json.dart';

/// Parses `GET …/face-scan/index-status/{externalId}` → `data`.
abstract final class FolderIndexStatusModel {
  static FolderIndexStatus fromJson(Map<String, dynamic> json) =>
      FolderIndexStatus(
        externalId: FaceScanJson.string(json['externalId']),
        state: parseState(json['state']),
        totalCandidates: FaceScanJson.integer(json['totalCandidates']),
        readyCandidates: FaceScanJson.integer(json['readyCandidates']),
        failedCandidates: FaceScanJson.integer(json['failedCandidates']),
        coverage: FaceScanJson.number(json['coverage']),
      );

  /// Only `ready` is documented; other in-progress / error spellings are
  /// mapped defensively so unknown values never break the UI.
  static IndexState parseState(Object? raw) {
    switch (raw?.toString().toLowerCase()) {
      case 'ready':
      case 'complete':
      case 'completed':
        return IndexState.ready;
      case 'preparing':
      case 'pending':
      case 'queued':
      case 'indexing':
      case 'processing':
      case 'partial':
        return IndexState.preparing;
      case 'failed':
      case 'error':
        return IndexState.failed;
      default:
        return IndexState.unknown;
    }
  }
}
