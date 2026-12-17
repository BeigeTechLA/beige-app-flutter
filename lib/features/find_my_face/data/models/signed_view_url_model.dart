import '../../domain/entities/signed_view_url.dart';
import 'face_scan_json.dart';

/// Parses `POST …/file-view-url` → `data`.
abstract final class SignedViewUrlModel {
  static SignedViewUrl fromJson(Map<String, dynamic> json) {
    final url = FaceScanJson.string(json['url']);
    if (url.isEmpty) throw const FormatException('Missing view URL');
    return SignedViewUrl(
      url: url,
      duration: json['duration'] == null
          ? null
          : FaceScanJson.integer(json['duration']),
    );
  }
}
