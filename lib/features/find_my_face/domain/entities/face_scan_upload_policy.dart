import 'package:flutter/foundation.dart';

/// Signed, time-limited storage POST policy for the query photo.
@immutable
class FaceScanUploadPolicy {
  /// Storage endpoint to POST the multipart form to.
  final String url;

  /// Signed form fields — every one must be sent, before the file part.
  final Map<String, String> fields;

  /// Path used when creating scan jobs.
  final String scanImagePath;

  const FaceScanUploadPolicy({
    required this.url,
    required this.fields,
    required this.scanImagePath,
  });
}
