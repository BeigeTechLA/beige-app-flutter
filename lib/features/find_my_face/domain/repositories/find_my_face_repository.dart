import 'dart:io';

import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';

import '../../../../core/network/exceptions/app_exception.dart';
import '../entities/face_scan_job.dart';
import '../entities/face_scan_upload_policy.dart';
import '../entities/folder_index_status.dart';
import '../entities/scan_folder.dart';
import '../entities/signed_view_url.dart';

/// Find My Face: folder listing, query-photo upload, scan jobs, view URLs.
abstract class FindMyFaceRepository {
  /// All folders the user can scan (backend returns the full list at once).
  Future<Either<AppException, List<ScanFolder>>> getFolders({
    CancelToken? cancelToken,
  });

  Future<Either<AppException, FolderIndexStatus>> getIndexStatus(
    String externalId, {
    CancelToken? cancelToken,
  });

  /// One policy per query photo, regardless of how many folders are scanned.
  Future<Either<AppException, FaceScanUploadPolicy>> requestUploadPolicy({
    required String externalId,
    required String contentType,
    required int fileSize,
    CancelToken? cancelToken,
  });

  /// Multipart POST of [file] straight to storage using [policy].
  Future<Either<AppException, Unit>> uploadQueryPhoto({
    required FaceScanUploadPolicy policy,
    required File file,
    required String contentType,
    void Function(int sent, int total)? onProgress,
    CancelToken? cancelToken,
  });

  /// Queues a scan job for one folder. Returned job has no result yet.
  Future<Either<AppException, FaceScanJob>> createScanJob({
    required String externalId,
    required String scanImagePath,
    CancelToken? cancelToken,
  });

  Future<Either<AppException, FaceScanJob>> getScanJob({
    required String jobId,
    required String externalId,
    CancelToken? cancelToken,
  });

  Future<Either<AppException, SignedViewUrl>> getViewUrl({
    required String path,
    required bool thumbnail,
    CancelToken? cancelToken,
  });

  /// Downloads the original photo at [path]. Saved to the user-visible
  /// downloads location, or to a temporary file when [forSharing].
  /// Returns the saved file path.
  Future<Either<AppException, String>> downloadPhoto({
    required String path,
    required String fileName,
    required bool forSharing,
    void Function(int received, int total)? onProgress,
    CancelToken? cancelToken,
  });
}
