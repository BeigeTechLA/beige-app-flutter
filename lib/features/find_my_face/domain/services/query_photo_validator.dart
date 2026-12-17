import 'dart:io';

import 'package:dartz/dartz.dart';

import '../entities/face_scan_config.dart';
import '../entities/query_photo.dart';

/// Checks a picked photo is JPEG/PNG and within the size limit.
///
/// Format is detected from file signature bytes, not the extension, so a
/// renamed HEIC is still rejected. (`image_picker` with `maxWidth` /
/// `imageQuality` re-encodes HEIC to JPEG before it gets here.)
class QueryPhotoValidator {
  const QueryPhotoValidator();

  static const List<int> _jpegMagic = [0xFF, 0xD8, 0xFF];
  static const List<int> _pngMagic = [
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, //
  ];

  Future<Either<QueryPhotoIssue, QueryPhoto>> validate(File file) async {
    try {
      final size = await file.length();
      final header = await _readHeader(file);
      final contentType = _contentTypeFor(header);
      if (size == 0 || contentType == null) {
        return Left(
          size == 0
              ? QueryPhotoIssue.unreadable
              : QueryPhotoIssue.unsupportedFormat,
        );
      }
      if (size > FaceScanConfig.maxPhotoBytes) {
        return const Left(QueryPhotoIssue.tooLarge);
      }
      return Right(
        QueryPhoto(file: file, contentType: contentType, sizeBytes: size),
      );
    } on FileSystemException {
      return const Left(QueryPhotoIssue.unreadable);
    }
  }

  Future<List<int>> _readHeader(File file) async {
    final raf = await file.open();
    try {
      return await raf.read(_pngMagic.length);
    } finally {
      await raf.close();
    }
  }

  static String? _contentTypeFor(List<int> header) {
    if (_startsWith(header, _jpegMagic)) return 'image/jpeg';
    if (_startsWith(header, _pngMagic)) return 'image/png';
    return null;
  }

  static bool _startsWith(List<int> bytes, List<int> prefix) {
    if (bytes.length < prefix.length) return false;
    for (var i = 0; i < prefix.length; i++) {
      if (bytes[i] != prefix[i]) return false;
    }
    return true;
  }
}
