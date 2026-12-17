import '../../domain/entities/scan_folder.dart';
import 'face_scan_json.dart';

/// Parses `GET external-file-manager/workspaces` → `data.workspaces[]`.
abstract final class ScanFolderModel {
  static ScanFolder fromJson(Map<String, dynamic> json) => ScanFolder(
    externalId: FaceScanJson.string(json['externalId']),
    folderName: FaceScanJson.string(json['folderName']),
    projectName: FaceScanJson.nullableString(json['projectName']),
    fileCount: FaceScanJson.integer(json['fileCount']),
  );

  /// Reads the folder list from the full response body. Entries without an
  /// `externalId` cannot be scanned and are dropped.
  static List<ScanFolder> listFromResponse(Map<String, dynamic> body) {
    final data = FaceScanJson.map(body['data']);
    return FaceScanJson.list(data['workspaces'])
        .map((e) => fromJson(FaceScanJson.map(e)))
        .where((f) => f.externalId.isNotEmpty)
        .toList(growable: false);
  }
}
