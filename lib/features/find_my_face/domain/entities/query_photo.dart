import 'dart:io';

import 'package:flutter/foundation.dart';

/// Why a chosen photo can't be used as a face-scan query.
enum QueryPhotoIssue { tooLarge, unsupportedFormat, unreadable }

/// A validated face photo, ready to upload.
@immutable
class QueryPhoto {
  final File file;
  final String contentType;
  final int sizeBytes;

  const QueryPhoto({
    required this.file,
    required this.contentType,
    required this.sizeBytes,
  });
}
