import 'dart:io';

import 'package:beige/features/find_my_face/domain/entities/face_scan_config.dart';
import 'package:beige/features/find_my_face/domain/entities/query_photo.dart';
import 'package:beige/features/find_my_face/domain/services/query_photo_validator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const validator = QueryPhotoValidator();
  late Directory tmp;

  setUp(() async => tmp = await Directory.systemTemp.createTemp('qpv'));
  tearDown(() => tmp.delete(recursive: true));

  File write(String name, List<int> bytes) =>
      File('${tmp.path}/$name')..writeAsBytesSync(bytes);

  QueryPhotoIssue? issueOf(result) => result.fold((l) => l, (_) => null);
  QueryPhoto? photoOf(result) => result.fold((_) => null, (r) => r);

  test('JPEG accepted with image/jpeg and size', () async {
    final r = await validator.validate(
      write('a.jpg', [0xFF, 0xD8, 0xFF, 0xE0, 1]),
    );
    expect(photoOf(r)!.contentType, 'image/jpeg');
    expect(photoOf(r)!.sizeBytes, 5);
  });

  test('PNG accepted with image/png', () async {
    final r = await validator.validate(
      write('a.png', [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0]),
    );
    expect(photoOf(r)!.contentType, 'image/png');
  });

  test('HEIC (even renamed .jpg) rejected as unsupported', () async {
    // ISO-BMFF "ftypheic" header.
    final r = await validator.validate(
      write('a.jpg', [0, 0, 0, 0x18, 0x66, 0x74, 0x79, 0x70, 0x68, 0x65]),
    );
    expect(issueOf(r), QueryPhotoIssue.unsupportedFormat);
  });

  test('over 5MB rejected as tooLarge', () async {
    final bytes = List<int>.filled(FaceScanConfig.maxPhotoBytes + 1, 0)
      ..setRange(0, 3, [0xFF, 0xD8, 0xFF]);
    final r = await validator.validate(write('big.jpg', bytes));
    expect(issueOf(r), QueryPhotoIssue.tooLarge);
  });

  test('exactly 5MB accepted', () async {
    final bytes = List<int>.filled(FaceScanConfig.maxPhotoBytes, 0)
      ..setRange(0, 3, [0xFF, 0xD8, 0xFF]);
    final r = await validator.validate(write('edge.jpg', bytes));
    expect(photoOf(r), isNotNull);
  });

  test('empty or missing file → unreadable', () async {
    expect(
      issueOf(await validator.validate(write('empty.jpg', []))),
      QueryPhotoIssue.unreadable,
    );
    expect(
      issueOf(await validator.validate(File('${tmp.path}/nope.jpg'))),
      QueryPhotoIssue.unreadable,
    );
  });
}
