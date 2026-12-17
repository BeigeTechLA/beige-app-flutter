import 'dart:io';

import 'package:beige/core/network/api_endpoints.dart';
import 'package:beige/core/network/exceptions/app_exception.dart';
import 'package:beige/features/find_my_face/data/datasources/find_my_face_remote_datasource.dart';
import 'package:beige/features/find_my_face/domain/entities/face_scan_config.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';

Response<dynamic> _ok(Object? data, {int status = 200}) => Response<dynamic>(
  requestOptions: RequestOptions(path: '/'),
  data: data,
  statusCode: status,
);

void main() {
  late MockDioClient client;
  late MockDio apiDio;
  late MockDio storageDio;
  late FindMyFaceRemoteDataSource source;

  setUpAll(() {
    registerFallbackValue(Options());
    registerFallbackValue(CancelToken());
  });

  setUp(() {
    client = MockDioClient();
    apiDio = MockDio();
    storageDio = MockDio();
    when(() => client.dio).thenReturn(apiDio);
    source = FindMyFaceRemoteDataSource(client, storageDio);
  });

  void stubGet(Object? data) {
    when(
      () => apiDio.get<dynamic>(
        any(),
        data: any(named: 'data'),
        queryParameters: any(named: 'queryParameters'),
        options: any(named: 'options'),
        cancelToken: any(named: 'cancelToken'),
        onReceiveProgress: any(named: 'onReceiveProgress'),
      ),
    ).thenAnswer((_) async => _ok(data));
  }

  void stubPost(Object? data) {
    when(
      () => apiDio.post<dynamic>(
        any(),
        data: any(named: 'data'),
        queryParameters: any(named: 'queryParameters'),
        options: any(named: 'options'),
        cancelToken: any(named: 'cancelToken'),
        onSendProgress: any(named: 'onSendProgress'),
        onReceiveProgress: any(named: 'onReceiveProgress'),
      ),
    ).thenAnswer((_) async => _ok(data));
  }

  List<dynamic> capturePost() => verify(
    () => apiDio.post<dynamic>(
      captureAny(),
      data: captureAny(named: 'data'),
      queryParameters: any(named: 'queryParameters'),
      options: captureAny(named: 'options'),
      cancelToken: any(named: 'cancelToken'),
      onSendProgress: any(named: 'onSendProgress'),
      onReceiveProgress: any(named: 'onReceiveProgress'),
    ),
  ).captured;

  group('GET calls', () {
    test('getWorkspaces hits fmWorkspaces and returns map', () async {
      stubGet({'success': true});

      final res = await source.getWorkspaces();
      expect(res, {'success': true});
      verify(
        () => apiDio.get<dynamic>(
          ApiEndpoints.fmWorkspaces,
          cancelToken: any(named: 'cancelToken'),
        ),
      ).called(1);
    });

    test('getIndexStatus url-encodes the externalId', () async {
      stubGet({'success': true});

      await source.getIndexStatus('a#1');
      verify(
        () => apiDio.get<dynamic>(
          'external-file-manager/face-scan/index-status/a%231',
          cancelToken: any(named: 'cancelToken'),
        ),
      ).called(1);
    });

    test('getScanJob passes externalId as query param', () async {
      stubGet({'success': true});

      await source.getScanJob(jobId: 'j1', externalId: '5206');
      verify(
        () => apiDio.get<dynamic>(
          ApiEndpoints.faceScanJob('j1'),
          queryParameters: {'externalId': '5206'},
          cancelToken: any(named: 'cancelToken'),
        ),
      ).called(1);
    });

    test('non-map body → UnknownException', () async {
      stubGet('<html>oops</html>');

      expect(source.getWorkspaces(), throwsA(isA<UnknownException>()));
    });
  });

  group('POST calls', () {
    test('requestUploadPolicy sends body and skips retry', () async {
      stubPost({'success': true});

      await source.requestUploadPolicy(
        externalId: '5206',
        contentType: 'image/jpeg',
        fileSize: 278930,
      );
      final captured = capturePost();
      expect(captured[0], ApiEndpoints.faceScanUploadPolicy);
      expect(captured[1], {
        'externalId': '5206',
        'fileContentType': 'image/jpeg',
        'fileSize': 278930,
      });
      expect((captured[2] as Options).extra?['skipRetry'], isTrue);
    });

    test('createScanJob sends config values and skips retry', () async {
      stubPost({'success': true});

      await source.createScanJob(externalId: '5206', scanImagePath: 's.jpg');
      final captured = capturePost();
      final body = captured[1] as Map<String, dynamic>;
      expect(captured[0], ApiEndpoints.faceScanJobs);
      expect(body['externalId'], '5206');
      expect(body['scanImagePath'], 's.jpg');
      expect(body['candidateLimit'], FaceScanConfig.candidateLimit);
      expect(body['threshold'], FaceScanConfig.threshold);
      expect(body['maxResults'], FaceScanConfig.maxResults);
      expect((captured[2] as Options).extra?['skipRetry'], isTrue);
    });

    test('getViewUrl sends filepath + thumbnail flag', () async {
      stubPost({'success': true});

      await source.getViewUrl(path: 'a/b.jpg', thumbnail: true);
      final captured = capturePost();
      expect(captured[0], ApiEndpoints.fmFileViewUrl);
      expect(captured[1], {'filepath': 'a/b.jpg', 'thumbnail': true});
    });
  });

  group('uploadToStorage', () {
    late Directory tmp;
    late File photo;

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('fmf_test');
      photo = File('${tmp.path}/selfie.jpg')..writeAsBytesSync([1, 2, 3]);
    });

    tearDown(() => tmp.delete(recursive: true));

    void stubStorage(int status) {
      when(
        () => storageDio.post<dynamic>(
          any(),
          data: any(named: 'data'),
          options: any(named: 'options'),
          onSendProgress: any(named: 'onSendProgress'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async => _ok('', status: status));
    }

    test('201 → posts all fields then file to policy url', () async {
      stubStorage(201);

      await source.uploadToStorage(
        url: 'https://storage.googleapis.com/bucket/',
        fields: {'key': 'k', 'policy': 'p', 'x-goog-signature': 's'},
        file: photo,
        contentType: 'image/jpeg',
      );

      final captured = verify(
        () => storageDio.post<dynamic>(
          captureAny(),
          data: captureAny(named: 'data'),
          options: any(named: 'options'),
          onSendProgress: any(named: 'onSendProgress'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).captured;
      expect(captured[0], 'https://storage.googleapis.com/bucket/');
      final form = captured[1] as FormData;
      expect(form.fields.map((e) => e.key), [
        'key',
        'policy',
        'x-goog-signature',
      ]);
      expect(form.files.single.key, 'file');
      expect(form.files.single.value.filename, 'selfie.jpg');
      expect(form.files.single.value.contentType?.mimeType, 'image/jpeg');
      verifyNever(() => client.dio);
    });

    test('non-2xx status → ServerException', () async {
      stubStorage(304);

      expect(
        source.uploadToStorage(
          url: 'u',
          fields: {'key': 'k'},
          file: photo,
          contentType: 'image/png',
        ),
        throwsA(isA<ServerException>()),
      );
    });

    test('Dio error propagates (mapped later by repository)', () async {
      when(
        () => storageDio.post<dynamic>(
          any(),
          data: any(named: 'data'),
          options: any(named: 'options'),
          onSendProgress: any(named: 'onSendProgress'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenThrow(
        DioException(
          requestOptions: RequestOptions(path: '/'),
          type: DioExceptionType.badResponse,
          response: Response(requestOptions: RequestOptions(), statusCode: 403),
        ),
      );

      expect(
        source.uploadToStorage(
          url: 'u',
          fields: {'key': 'k'},
          file: photo,
          contentType: 'image/jpeg',
        ),
        throwsA(isA<DioException>()),
      );
    });
  });

  group('downloadToFile', () {
    void stubDownload() {
      when(
        () => storageDio.download(
          any(),
          any(),
          onReceiveProgress: any(named: 'onReceiveProgress'),
          cancelToken: any(named: 'cancelToken'),
          deleteOnError: any(named: 'deleteOnError'),
        ),
      ).thenAnswer((_) async => _ok(null));
    }

    test(
      'uses the storage client (no auth header), deletes on error',
      () async {
        stubDownload();
        await source.downloadToFile(
          url: 'https://signed',
          savePath: '/x/c.jpg',
        );
        verify(
          () => storageDio.download(
            'https://signed',
            '/x/c.jpg',
            onReceiveProgress: any(named: 'onReceiveProgress'),
            cancelToken: any(named: 'cancelToken'),
            deleteOnError: true,
          ),
        ).called(1);
        verifyNever(() => client.dio);
      },
    );

    test('forwards progress callback', () async {
      void onProgress(int a, int b) {}
      stubDownload();
      await source.downloadToFile(
        url: 'u',
        savePath: 'p',
        onProgress: onProgress,
      );
      verify(
        () => storageDio.download(
          any(),
          any(),
          onReceiveProgress: onProgress,
          cancelToken: any(named: 'cancelToken'),
          deleteOnError: any(named: 'deleteOnError'),
        ),
      ).called(1);
    });

    test('Dio error propagates', () async {
      when(
        () => storageDio.download(
          any(),
          any(),
          onReceiveProgress: any(named: 'onReceiveProgress'),
          cancelToken: any(named: 'cancelToken'),
          deleteOnError: any(named: 'deleteOnError'),
        ),
      ).thenThrow(DioException(requestOptions: RequestOptions(path: '/')));
      expect(
        source.downloadToFile(url: 'u', savePath: 'p'),
        throwsA(isA<DioException>()),
      );
    });
  });
}
