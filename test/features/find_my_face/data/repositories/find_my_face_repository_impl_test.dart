import 'dart:io';

import 'package:beige/core/network/exceptions/app_exception.dart';
import 'package:beige/features/find_my_face/data/datasources/find_my_face_remote_datasource.dart';
import 'package:beige/features/find_my_face/data/repositories/find_my_face_repository_impl.dart';
import 'package:beige/features/find_my_face/domain/entities/face_scan_job.dart';
import 'package:beige/features/find_my_face/domain/entities/face_scan_upload_policy.dart';
import 'package:beige/features/find_my_face/domain/entities/folder_index_status.dart';
import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockRemote extends Mock implements FindMyFaceRemoteDataSource {}

DioException _networkError() => DioException(
  requestOptions: RequestOptions(path: '/x'),
  type: DioExceptionType.connectionError,
);

T _right<T>(Either<AppException, T> e) =>
    e.fold((l) => fail('expected Right, got $l'), (r) => r);

AppException _left<T>(Either<AppException, T> e) =>
    e.fold((l) => l, (r) => fail('expected Left, got $r'));

void main() {
  late _MockRemote remote;
  late FindMyFaceRepositoryImpl repo;

  const policy = FaceScanUploadPolicy(
    url: 'https://storage.googleapis.com/bucket/',
    fields: {'key': 'k'},
    scanImagePath: '_face_scan_queries/x.jpg',
  );

  setUpAll(() {
    registerFallbackValue(File('x'));
  });

  setUp(() {
    remote = _MockRemote();
    repo = FindMyFaceRepositoryImpl(remote);
  });

  group('getFolders', () {
    test('maps workspaces to folders', () async {
      when(
        () => remote.getWorkspaces(cancelToken: any(named: 'cancelToken')),
      ).thenAnswer(
        (_) async => {
          'success': true,
          'data': {
            'workspaces': [
              {'externalId': '1', 'folderName': 'f1'},
              {'externalId': '2', 'folderName': 'f2'},
            ],
          },
        },
      );

      final folders = _right(await repo.getFolders());
      expect(folders.map((f) => f.externalId), ['1', '2']);
    });

    test('success:false → Left with server message', () async {
      when(
        () => remote.getWorkspaces(cancelToken: any(named: 'cancelToken')),
      ).thenAnswer((_) async => {'success': false, 'message': 'Nope'});

      final error = _left(await repo.getFolders());
      expect(error, isA<UnknownException>());
      expect(error.message, 'Nope');
    });

    test('network error → NoInternetException', () async {
      when(
        () => remote.getWorkspaces(cancelToken: any(named: 'cancelToken')),
      ).thenThrow(_networkError());

      expect(_left(await repo.getFolders()), isA<NoInternetException>());
    });
  });

  group('getIndexStatus', () {
    test('maps status', () async {
      when(
        () => remote.getIndexStatus(
          '5206',
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer(
        (_) async => {
          'success': true,
          'data': {'externalId': '5206', 'state': 'ready', 'coverage': 1},
        },
      );

      final status = _right(await repo.getIndexStatus('5206'));
      expect(status.state, IndexState.ready);
      expect(status.externalId, '5206');
    });

    test('fills missing externalId from argument', () async {
      when(
        () =>
            remote.getIndexStatus('9', cancelToken: any(named: 'cancelToken')),
      ).thenAnswer(
        (_) async => {
          'success': true,
          'data': {'state': 'indexing'},
        },
      );

      final status = _right(await repo.getIndexStatus('9'));
      expect(status.externalId, '9');
      expect(status.state, IndexState.preparing);
    });

    test('missing data → Left', () async {
      when(
        () =>
            remote.getIndexStatus('9', cancelToken: any(named: 'cancelToken')),
      ).thenAnswer((_) async => {'success': true});

      expect(_left(await repo.getIndexStatus('9')), isA<UnknownException>());
    });
  });

  group('requestUploadPolicy', () {
    void stub(Map<String, dynamic> response) {
      when(
        () => remote.requestUploadPolicy(
          externalId: any(named: 'externalId'),
          contentType: any(named: 'contentType'),
          fileSize: any(named: 'fileSize'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async => response);
    }

    test('maps policy and forwards args', () async {
      stub({
        'success': true,
        'data': {
          'url': 'https://u/',
          'fields': {'key': 'k'},
          'scanImagePath': 's.jpg',
        },
      });

      final result = _right(
        await repo.requestUploadPolicy(
          externalId: '5206',
          contentType: 'image/jpeg',
          fileSize: 1000,
        ),
      );
      expect(result.scanImagePath, 's.jpg');
      verify(
        () => remote.requestUploadPolicy(
          externalId: '5206',
          contentType: 'image/jpeg',
          fileSize: 1000,
          cancelToken: null,
        ),
      ).called(1);
    });

    test('incomplete policy → Left (not a crash)', () async {
      stub({
        'success': true,
        'data': {'url': 'https://u/'},
      });

      final error = _left(
        await repo.requestUploadPolicy(
          externalId: '1',
          contentType: 'image/jpeg',
          fileSize: 1,
        ),
      );
      expect(error, isA<UnknownException>());
      expect(error.message, 'Incomplete upload policy');
    });

    test('error:true → Left', () async {
      stub({'error': true, 'message': 'File too large'});

      final error = _left(
        await repo.requestUploadPolicy(
          externalId: '1',
          contentType: 'image/jpeg',
          fileSize: 1,
        ),
      );
      expect(error.message, 'File too large');
    });
  });

  group('uploadQueryPhoto', () {
    void stubUpload(Future<void> Function() answer) {
      when(
        () => remote.uploadToStorage(
          url: any(named: 'url'),
          fields: any(named: 'fields'),
          file: any(named: 'file'),
          contentType: any(named: 'contentType'),
          onProgress: any(named: 'onProgress'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) => answer());
    }

    test('success → Right(unit) with policy url + fields', () async {
      stubUpload(() async {});
      final file = File('selfie.jpg');

      final result = await repo.uploadQueryPhoto(
        policy: policy,
        file: file,
        contentType: 'image/jpeg',
      );
      expect(result, const Right<AppException, Unit>(unit));
      verify(
        () => remote.uploadToStorage(
          url: policy.url,
          fields: policy.fields,
          file: file,
          contentType: 'image/jpeg',
          onProgress: null,
          cancelToken: null,
        ),
      ).called(1);
    });

    test('storage rejection → Left ServerException', () async {
      stubUpload(
        () async => throw const ServerException(message: 'Photo upload failed'),
      );

      final error = _left(
        await repo.uploadQueryPhoto(
          policy: policy,
          file: File('x'),
          contentType: 'image/jpeg',
        ),
      );
      expect(error, isA<ServerException>());
    });

    test('cancelled → RequestCancelledException', () async {
      stubUpload(
        () async => throw DioException(
          requestOptions: RequestOptions(path: '/'),
          type: DioExceptionType.cancel,
        ),
      );

      final error = _left(
        await repo.uploadQueryPhoto(
          policy: policy,
          file: File('x'),
          contentType: 'image/jpeg',
        ),
      );
      expect(error, isA<RequestCancelledException>());
    });
  });

  group('createScanJob', () {
    void stub(Map<String, dynamic> response) {
      when(
        () => remote.createScanJob(
          externalId: any(named: 'externalId'),
          scanImagePath: any(named: 'scanImagePath'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async => response);
    }

    test('queued job mapped', () async {
      stub({
        'success': true,
        'data': {'jobId': 'j1', 'externalId': '5206', 'status': 'queued'},
      });

      final job = _right(
        await repo.createScanJob(externalId: '5206', scanImagePath: 's'),
      );
      expect(job.jobId, 'j1');
      expect(job.status, FaceScanJobStatus.queued);
    });

    test('missing jobId → Left', () async {
      stub({
        'success': true,
        'data': {'status': 'queued'},
      });

      final error = _left(
        await repo.createScanJob(externalId: '1', scanImagePath: 's'),
      );
      expect(error.message, 'Scan job was not created');
    });

    test('403 from backend → ForbiddenException passes through', () async {
      when(
        () => remote.createScanJob(
          externalId: any(named: 'externalId'),
          scanImagePath: any(named: 'scanImagePath'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenThrow(const ForbiddenException(message: 'No access'));

      expect(
        _left(await repo.createScanJob(externalId: '1', scanImagePath: 's')),
        isA<ForbiddenException>(),
      );
    });
  });

  group('getScanJob', () {
    void stub(Map<String, dynamic> response) {
      when(
        () => remote.getScanJob(
          jobId: any(named: 'jobId'),
          externalId: any(named: 'externalId'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async => response);
    }

    test('completed job with matches', () async {
      stub({
        'success': true,
        'data': {
          'jobId': 'j1',
          'externalId': '5206',
          'status': 'completed',
          'result': {
            'matches': [
              {'path': 'a/b.jpg', 'score': 0.9},
            ],
          },
        },
      });

      final job = _right(
        await repo.getScanJob(jobId: 'j1', externalId: '5206'),
      );
      expect(job.isTerminal, isTrue);
      expect(job.result!.matches.single.externalId, '5206');
    });

    test('processing job has no result', () async {
      stub({
        'success': true,
        'data': {'jobId': 'j1', 'status': 'processing', 'result': null},
      });

      final job = _right(await repo.getScanJob(jobId: 'j1', externalId: '1'));
      expect(job.result, isNull);
      expect(job.isTerminal, isFalse);
    });

    test('network error → Left', () async {
      when(
        () => remote.getScanJob(
          jobId: any(named: 'jobId'),
          externalId: any(named: 'externalId'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenThrow(_networkError());

      expect(
        _left(await repo.getScanJob(jobId: 'j1', externalId: '1')),
        isA<NoInternetException>(),
      );
    });
  });

  group('getViewUrl', () {
    void stub(Map<String, dynamic> response) {
      when(
        () => remote.getViewUrl(
          path: any(named: 'path'),
          thumbnail: any(named: 'thumbnail'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async => response);
    }

    test('returns signed url and forwards thumbnail flag', () async {
      stub({
        'success': true,
        'data': {'url': 'https://signed', 'duration': 7},
      });

      final v = _right(await repo.getViewUrl(path: 'a/b.jpg', thumbnail: true));
      expect(v.url, 'https://signed');
      verify(
        () => remote.getViewUrl(
          path: 'a/b.jpg',
          thumbnail: true,
          cancelToken: null,
        ),
      ).called(1);
    });

    test('missing url → Left', () async {
      stub({'success': true, 'data': <String, dynamic>{}});

      expect(
        _left(await repo.getViewUrl(path: 'a', thumbnail: false)),
        isA<UnknownException>(),
      );
    });

    test('success:false → Left', () async {
      stub({'success': false, 'message': 'Not found'});

      final error = _left(await repo.getViewUrl(path: 'a', thumbnail: false));
      expect(error.message, 'Not found');
    });
  });

  group('downloadPhoto', () {
    late List<(String, bool)> resolved;

    setUp(() {
      resolved = [];
      repo = FindMyFaceRepositoryImpl(
        remote,
        resolveSavePath: (name, {required temporary}) async {
          resolved.add((name, temporary));
          return temporary ? '/tmp/$name' : '/downloads/$name';
        },
      );
      when(
        () => remote.downloadToFile(
          url: any(named: 'url'),
          savePath: any(named: 'savePath'),
          onProgress: any(named: 'onProgress'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async {});
    });

    void stubOriginalUrl(Map<String, dynamic> response) {
      when(
        () => remote.getViewUrl(
          path: any(named: 'path'),
          thumbnail: any(named: 'thumbnail'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async => response);
    }

    test(
      'fetches original (non-thumbnail) url and saves to downloads',
      () async {
        stubOriginalUrl({
          'success': true,
          'data': {'url': 'https://signed/orig'},
        });

        final path = _right(
          await repo.downloadPhoto(
            path: 'a/c.jpg',
            fileName: 'c.jpg',
            forSharing: false,
          ),
        );
        expect(path, '/downloads/c.jpg');
        expect(resolved, [('c.jpg', false)]);
        verify(
          () => remote.getViewUrl(
            path: 'a/c.jpg',
            thumbnail: false,
            cancelToken: null,
          ),
        ).called(1);
        verify(
          () => remote.downloadToFile(
            url: 'https://signed/orig',
            savePath: '/downloads/c.jpg',
            onProgress: null,
            cancelToken: null,
          ),
        ).called(1);
      },
    );

    test('forSharing writes to a temporary file', () async {
      stubOriginalUrl({
        'success': true,
        'data': {'url': 'https://signed/orig'},
      });
      final path = _right(
        await repo.downloadPhoto(
          path: 'a/c.jpg',
          fileName: 'c.jpg',
          forSharing: true,
        ),
      );
      expect(path, '/tmp/c.jpg');
    });

    test('url failure → Left, nothing downloaded', () async {
      stubOriginalUrl({'success': false, 'message': 'Gone'});
      final error = _left(
        await repo.downloadPhoto(
          path: 'a/c.jpg',
          fileName: 'c.jpg',
          forSharing: false,
        ),
      );
      expect(error.message, 'Gone');
      verifyNever(
        () => remote.downloadToFile(
          url: any(named: 'url'),
          savePath: any(named: 'savePath'),
          onProgress: any(named: 'onProgress'),
          cancelToken: any(named: 'cancelToken'),
        ),
      );
    });

    test('download network error → Left', () async {
      stubOriginalUrl({
        'success': true,
        'data': {'url': 'https://signed/orig'},
      });
      when(
        () => remote.downloadToFile(
          url: any(named: 'url'),
          savePath: any(named: 'savePath'),
          onProgress: any(named: 'onProgress'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenThrow(_networkError());
      expect(
        _left(
          await repo.downloadPhoto(
            path: 'a/c.jpg',
            fileName: 'c.jpg',
            forSharing: false,
          ),
        ),
        isA<NoInternetException>(),
      );
    });
  });
}
