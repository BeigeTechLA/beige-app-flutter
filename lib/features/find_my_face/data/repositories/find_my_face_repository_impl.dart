import 'dart:io';

import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../core/network/exceptions/app_exception.dart';
import '../../../../core/network/exceptions/exception_handler.dart';
import '../../../file_manager/data/util/fm_downloads_saver.dart';
import '../../domain/entities/face_scan_job.dart';
import '../../domain/entities/face_scan_upload_policy.dart';
import '../../domain/entities/folder_index_status.dart';
import '../../domain/entities/scan_folder.dart';
import '../../domain/entities/signed_view_url.dart';
import '../../domain/repositories/find_my_face_repository.dart';
import '../datasources/find_my_face_remote_datasource.dart';
import '../models/face_scan_job_model.dart';
import '../models/face_scan_upload_policy_model.dart';
import '../models/folder_index_status_model.dart';
import '../models/scan_folder_model.dart';
import '../models/signed_view_url_model.dart';

/// Resolves where a downloaded photo is written.
typedef SavePathResolver =
    Future<String> Function(String fileName, {required bool temporary});

class FindMyFaceRepositoryImpl implements FindMyFaceRepository {
  FindMyFaceRepositoryImpl(this._remote, {SavePathResolver? resolveSavePath})
    : _resolveSavePath = resolveSavePath ?? _defaultSavePath;

  final FindMyFaceRemoteDataSource _remote;
  final SavePathResolver _resolveSavePath;

  static Future<String> _defaultSavePath(
    String fileName, {
    required bool temporary,
  }) async {
    if (!temporary) {
      return FmDownloadsSaver.resolvePath(fileName, isArchive: false);
    }
    final safe = fileName
        .split('/')
        .last
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final dir = await getTemporaryDirectory();
    return '${dir.path}/${safe.isEmpty ? 'photo.jpg' : safe}';
  }

  @override
  Future<Either<AppException, List<ScanFolder>>> getFolders({
    CancelToken? cancelToken,
  }) {
    return ExceptionHandler.guardAsync(() async {
      final response = await _remote.getWorkspaces(cancelToken: cancelToken);
      _assertNoError(response);
      return ScanFolderModel.listFromResponse(response);
    });
  }

  @override
  Future<Either<AppException, FolderIndexStatus>> getIndexStatus(
    String externalId, {
    CancelToken? cancelToken,
  }) {
    return ExceptionHandler.guardAsync(() async {
      final response = await _remote.getIndexStatus(
        externalId,
        cancelToken: cancelToken,
      );
      _assertNoError(response);
      final status = FolderIndexStatusModel.fromJson(_data(response));
      // Some responses may omit externalId; the caller's id is authoritative.
      return status.externalId.isEmpty
          ? FolderIndexStatus(
              externalId: externalId,
              state: status.state,
              totalCandidates: status.totalCandidates,
              readyCandidates: status.readyCandidates,
              failedCandidates: status.failedCandidates,
              coverage: status.coverage,
            )
          : status;
    });
  }

  @override
  Future<Either<AppException, FaceScanUploadPolicy>> requestUploadPolicy({
    required String externalId,
    required String contentType,
    required int fileSize,
    CancelToken? cancelToken,
  }) {
    return ExceptionHandler.guardAsync(() async {
      final response = await _remote.requestUploadPolicy(
        externalId: externalId,
        contentType: contentType,
        fileSize: fileSize,
        cancelToken: cancelToken,
      );
      _assertNoError(response);
      return _parse(() => FaceScanUploadPolicyModel.fromJson(_data(response)));
    });
  }

  @override
  Future<Either<AppException, Unit>> uploadQueryPhoto({
    required FaceScanUploadPolicy policy,
    required File file,
    required String contentType,
    void Function(int sent, int total)? onProgress,
    CancelToken? cancelToken,
  }) {
    return ExceptionHandler.guardAsync(() async {
      await _remote.uploadToStorage(
        url: policy.url,
        fields: policy.fields,
        file: file,
        contentType: contentType,
        onProgress: onProgress,
        cancelToken: cancelToken,
      );
      return unit;
    });
  }

  @override
  Future<Either<AppException, FaceScanJob>> createScanJob({
    required String externalId,
    required String scanImagePath,
    CancelToken? cancelToken,
  }) {
    return ExceptionHandler.guardAsync(() async {
      final response = await _remote.createScanJob(
        externalId: externalId,
        scanImagePath: scanImagePath,
        cancelToken: cancelToken,
      );
      _assertNoError(response);
      final job = FaceScanJobModel.fromJson(_data(response));
      if (job.jobId.isEmpty) {
        throw const UnknownException(message: 'Scan job was not created');
      }
      return job;
    });
  }

  @override
  Future<Either<AppException, FaceScanJob>> getScanJob({
    required String jobId,
    required String externalId,
    CancelToken? cancelToken,
  }) {
    return ExceptionHandler.guardAsync(() async {
      final response = await _remote.getScanJob(
        jobId: jobId,
        externalId: externalId,
        cancelToken: cancelToken,
      );
      _assertNoError(response);
      return FaceScanJobModel.fromJson(_data(response));
    });
  }

  @override
  Future<Either<AppException, SignedViewUrl>> getViewUrl({
    required String path,
    required bool thumbnail,
    CancelToken? cancelToken,
  }) {
    return ExceptionHandler.guardAsync(() async {
      final response = await _remote.getViewUrl(
        path: path,
        thumbnail: thumbnail,
        cancelToken: cancelToken,
      );
      _assertNoError(response);
      return _parse(() => SignedViewUrlModel.fromJson(_data(response)));
    });
  }

  @override
  Future<Either<AppException, String>> downloadPhoto({
    required String path,
    required String fileName,
    required bool forSharing,
    void Function(int received, int total)? onProgress,
    CancelToken? cancelToken,
  }) {
    return ExceptionHandler.guardAsync(() async {
      final response = await _remote.getViewUrl(
        path: path,
        thumbnail: false,
        cancelToken: cancelToken,
      );
      _assertNoError(response);
      final url = _parse(() => SignedViewUrlModel.fromJson(_data(response)));
      final savePath = await _resolveSavePath(fileName, temporary: forSharing);
      await _remote.downloadToFile(
        url: url.url,
        savePath: savePath,
        onProgress: onProgress,
        cancelToken: cancelToken,
      );
      return savePath;
    });
  }

  /// Beige APIs signal failure as `{success: false}` or `{error: true}`.
  void _assertNoError(Map<String, dynamic> response) {
    if (response['success'] == false || response['error'] == true) {
      throw UnknownException(
        message: (response['message'] as String?) ?? 'Request failed',
      );
    }
  }

  Map<String, dynamic> _data(Map<String, dynamic> response) {
    final data = response['data'];
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const UnknownException(message: 'Unexpected response format');
  }

  T _parse<T>(T Function() parse) {
    try {
      return parse();
    } on FormatException catch (e) {
      throw UnknownException(message: e.message, originalError: e);
    }
  }
}
