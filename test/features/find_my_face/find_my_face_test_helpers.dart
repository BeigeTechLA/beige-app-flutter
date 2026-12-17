import 'dart:io';

import 'package:beige/features/find_my_face/domain/entities/face_match.dart';
import 'package:beige/features/find_my_face/domain/entities/face_scan_job.dart';
import 'package:beige/features/find_my_face/domain/entities/face_scan_result.dart';
import 'package:beige/features/find_my_face/domain/entities/face_scan_upload_policy.dart';
import 'package:beige/features/find_my_face/domain/entities/query_photo.dart';
import 'package:beige/features/find_my_face/domain/entities/scan_folder.dart';
import 'package:beige/features/find_my_face/domain/repositories/find_my_face_repository.dart';
import 'package:beige/features/find_my_face/domain/services/query_photo_validator.dart';
import 'package:dio/dio.dart';
import 'package:mocktail/mocktail.dart';

class MockFindMyFaceRepository extends Mock implements FindMyFaceRepository {}

class MockQueryPhotoValidator extends Mock implements QueryPhotoValidator {}

const testPolicy = FaceScanUploadPolicy(
  url: 'https://storage.googleapis.com/bucket/',
  fields: {'key': 'k'},
  scanImagePath: '_face_scan_queries/q.jpg',
);

final testPhoto = QueryPhoto(
  file: File('selfie.jpg'),
  contentType: 'image/jpeg',
  sizeBytes: 1000,
);

void registerFindMyFaceFallbacks() {
  registerFallbackValue(File('fallback'));
  registerFallbackValue(testPolicy);
  registerFallbackValue(CancelToken());
}

ScanFolder folder(String id, {String? project}) =>
    ScanFolder(externalId: id, folderName: 'folder_$id', projectName: project);

FaceMatch match(
  String path,
  double score,
  String externalId, {
  int faces = 1,
}) => FaceMatch(
  path: path,
  name: path,
  score: score,
  externalId: externalId,
  queryFacesDetected: faces,
);

FaceScanJob job(
  String externalId,
  FaceScanJobStatus status, {
  List<FaceMatch> matches = const [],
  bool noFace = false,
  String? error,
}) => FaceScanJob(
  jobId: 'job-$externalId',
  externalId: externalId,
  status: status,
  errorMessage: error,
  result: status == FaceScanJobStatus.completed
      ? FaceScanResult(matches: matches, noFaceDetectedInScanImage: noFace)
      : null,
);
