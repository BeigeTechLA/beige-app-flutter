import 'dart:io';

import 'package:dio/dio.dart';

import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/exceptions/app_exception.dart';
import '../../domain/entities/face_scan_config.dart';

/// Raw API calls for Find My Face. Returns raw response maps; the
/// repository maps them to entities.
///
/// Storage upload uses a separate interceptor-free [Dio] so the Beige auth
/// header is never sent to Cloud Storage.
class FindMyFaceRemoteDataSource {
  FindMyFaceRemoteDataSource(this._dioClient, [Dio? storageDio])
    : _storageDio =
          storageDio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 30),
              sendTimeout: const Duration(minutes: 2),
              receiveTimeout: const Duration(seconds: 30),
            ),
          );

  final DioClient _dioClient;
  final Dio _storageDio;

  /// Non-idempotent POSTs must not be auto-retried by `RetryInterceptor`
  /// (a retried job-create would queue a duplicate scan).
  static final Options _noRetry = Options(extra: const {'skipRetry': true});

  /// GET external-file-manager/workspaces
  Future<Map<String, dynamic>> getWorkspaces({CancelToken? cancelToken}) async {
    final response = await _dioClient.dio.get<dynamic>(
      ApiEndpoints.fmWorkspaces,
      cancelToken: cancelToken,
    );
    return _asMap(response.data);
  }

  /// GET external-file-manager/face-scan/index-status/{externalId}
  Future<Map<String, dynamic>> getIndexStatus(
    String externalId, {
    CancelToken? cancelToken,
  }) async {
    final response = await _dioClient.dio.get<dynamic>(
      ApiEndpoints.faceScanIndexStatus(Uri.encodeComponent(externalId)),
      cancelToken: cancelToken,
    );
    return _asMap(response.data);
  }

  /// POST external-file-manager/face-scan/query-upload-policy
  Future<Map<String, dynamic>> requestUploadPolicy({
    required String externalId,
    required String contentType,
    required int fileSize,
    CancelToken? cancelToken,
  }) async {
    final response = await _dioClient.dio.post<dynamic>(
      ApiEndpoints.faceScanUploadPolicy,
      data: {
        'externalId': externalId,
        'fileContentType': contentType,
        'fileSize': fileSize,
      },
      options: _noRetry,
      cancelToken: cancelToken,
    );
    return _asMap(response.data);
  }

  /// Multipart POST to Cloud Storage: every signed field first, file last.
  /// Storage answers `201` on success (`success_action_status`).
  Future<void> uploadToStorage({
    required String url,
    required Map<String, String> fields,
    required File file,
    required String contentType,
    void Function(int sent, int total)? onProgress,
    CancelToken? cancelToken,
  }) async {
    final form = FormData()
      ..fields.addAll(fields.entries)
      ..files.add(
        MapEntry(
          'file',
          await MultipartFile.fromFile(
            file.path,
            filename: file.uri.pathSegments.last,
            contentType: DioMediaType.parse(contentType),
          ),
        ),
      );

    final response = await _storageDio.post<dynamic>(
      url,
      data: form,
      options: Options(responseType: ResponseType.plain),
      onSendProgress: onProgress,
      cancelToken: cancelToken,
    );
    final status = response.statusCode ?? 0;
    if (status < 200 || status >= 300) {
      throw ServerException(message: 'Photo upload failed ($status)');
    }
  }

  /// Downloads a signed URL to [savePath] via the interceptor-free client
  /// (signed URLs must not carry the Beige auth header).
  Future<void> downloadToFile({
    required String url,
    required String savePath,
    void Function(int received, int total)? onProgress,
    CancelToken? cancelToken,
  }) async {
    await _storageDio.download(
      url,
      savePath,
      onReceiveProgress: onProgress,
      cancelToken: cancelToken,
      deleteOnError: true,
    );
  }

  /// POST external-file-manager/face-scan/jobs
  Future<Map<String, dynamic>> createScanJob({
    required String externalId,
    required String scanImagePath,
    CancelToken? cancelToken,
  }) async {
    final response = await _dioClient.dio.post<dynamic>(
      ApiEndpoints.faceScanJobs,
      data: {
        'externalId': externalId,
        'scanImagePath': scanImagePath,
        'threshold': FaceScanConfig.threshold,
        'minScore': FaceScanConfig.minScore,
        'maxResults': FaceScanConfig.maxResults,
        'candidateLimit': FaceScanConfig.candidateLimit,
        'fallbackCandidateLimit': FaceScanConfig.fallbackCandidateLimit,
        'backgroundReindex': FaceScanConfig.backgroundReindex,
        'backgroundBatchLimit': FaceScanConfig.backgroundBatchLimit,
        'backgroundConcurrency': FaceScanConfig.backgroundConcurrency,
      },
      options: _noRetry,
      cancelToken: cancelToken,
    );
    return _asMap(response.data);
  }

  /// GET external-file-manager/face-scan/jobs/{jobId}?externalId={externalId}
  Future<Map<String, dynamic>> getScanJob({
    required String jobId,
    required String externalId,
    CancelToken? cancelToken,
  }) async {
    final response = await _dioClient.dio.get<dynamic>(
      ApiEndpoints.faceScanJob(Uri.encodeComponent(jobId)),
      queryParameters: {'externalId': externalId},
      cancelToken: cancelToken,
    );
    return _asMap(response.data);
  }

  /// POST external-file-manager/file-view-url
  Future<Map<String, dynamic>> getViewUrl({
    required String path,
    required bool thumbnail,
    CancelToken? cancelToken,
  }) async {
    final response = await _dioClient.dio.post<dynamic>(
      ApiEndpoints.fmFileViewUrl,
      data: {'filepath': path, 'thumbnail': thumbnail},
      cancelToken: cancelToken,
    );
    return _asMap(response.data);
  }

  static Map<String, dynamic> _asMap(Object? data) {
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const UnknownException(message: 'Unexpected response format');
  }
}
