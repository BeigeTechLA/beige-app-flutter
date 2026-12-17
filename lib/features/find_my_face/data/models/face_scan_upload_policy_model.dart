import '../../domain/entities/face_scan_upload_policy.dart';
import 'face_scan_json.dart';

/// Parses `POST …/face-scan/query-upload-policy` → `data`.
abstract final class FaceScanUploadPolicyModel {
  static FaceScanUploadPolicy fromJson(Map<String, dynamic> json) {
    final fields = FaceScanJson.map(
      json['fields'],
    ).map((key, value) => MapEntry(key, FaceScanJson.string(value)));
    final url = FaceScanJson.string(json['url']);
    final scanImagePath = FaceScanJson.string(json['scanImagePath']);
    if (url.isEmpty || scanImagePath.isEmpty || fields.isEmpty) {
      throw const FormatException('Incomplete upload policy');
    }
    return FaceScanUploadPolicy(
      url: url,
      fields: fields,
      scanImagePath: scanImagePath,
    );
  }
}
