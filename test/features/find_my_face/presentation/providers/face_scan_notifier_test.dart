import 'package:beige/core/network/exceptions/app_exception.dart';
import 'package:beige/features/find_my_face/domain/entities/face_scan_job.dart';
import 'package:beige/features/find_my_face/domain/entities/face_scan_upload_policy.dart';
import 'package:beige/features/find_my_face/domain/entities/query_photo.dart';
import 'package:beige/features/find_my_face/presentation/providers/face_scan_notifier.dart';
import 'package:beige/features/find_my_face/presentation/providers/face_scan_state.dart';
import 'package:beige/features/find_my_face/presentation/providers/find_my_face_providers.dart';
import 'package:dartz/dartz.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../find_my_face_test_helpers.dart';

void main() {
  late MockFindMyFaceRepository repo;
  late MockQueryPhotoValidator validator;
  late Map<String, List<FaceScanJob>> pollScript;
  late Map<String, int> pollCalls;

  setUpAll(registerFindMyFaceFallbacks);

  setUp(() {
    repo = MockFindMyFaceRepository();
    validator = MockQueryPhotoValidator();
    pollScript = {};
    pollCalls = {};

    when(
      () => validator.validate(any()),
    ).thenAnswer((_) async => Right(testPhoto));

    when(
      () => repo.requestUploadPolicy(
        externalId: any(named: 'externalId'),
        contentType: any(named: 'contentType'),
        fileSize: any(named: 'fileSize'),
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer(
      (_) async => const Right<AppException, FaceScanUploadPolicy>(testPolicy),
    );
    when(
      () => repo.uploadQueryPhoto(
        policy: any(named: 'policy'),
        file: any(named: 'file'),
        contentType: any(named: 'contentType'),
        onProgress: any(named: 'onProgress'),
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer((_) async => const Right<AppException, Unit>(unit));
    when(
      () => repo.createScanJob(
        externalId: any(named: 'externalId'),
        scanImagePath: any(named: 'scanImagePath'),
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer((inv) async {
      final id = inv.namedArguments[#externalId] as String;
      return Right(job(id, FaceScanJobStatus.queued));
    });
    when(
      () => repo.getScanJob(
        jobId: any(named: 'jobId'),
        externalId: any(named: 'externalId'),
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer((inv) async {
      final id = inv.namedArguments[#externalId] as String;
      pollCalls[id] = (pollCalls[id] ?? 0) + 1;
      final script = pollScript[id] ?? [job(id, FaceScanJobStatus.processing)];
      return Right(script.length > 1 ? script.removeAt(0) : script.first);
    });
  });

  void stubCreateFails(String id, {String message = 'No access'}) {
    when(
      () => repo.createScanJob(
        externalId: id,
        scanImagePath: any(named: 'scanImagePath'),
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer((_) async => Left(ForbiddenException(message: message)));
  }

  /// Runs [body] in fake time with a live notifier.
  void scenario(
    void Function(
      FakeAsync async,
      FaceScanNotifier notifier,
      FaceScanState Function() read,
      ProviderContainer container,
    )
    body,
  ) {
    fakeAsync((async) {
      final base = DateTime(2026, 12, 17);
      final container = ProviderContainer(
        overrides: [
          findMyFaceRepositoryProvider.overrideWithValue(repo),
          queryPhotoValidatorProvider.overrideWithValue(validator),
          faceScanNowProvider.overrideWithValue(() => base.add(async.elapsed)),
        ],
      );
      final sub = container.listen(faceScanProvider, (_, _) {});
      final notifier = container.read(faceScanProvider.notifier);
      body(async, notifier, () => container.read(faceScanProvider), container);
      sub.close();
      container.dispose();
      async.flushMicrotasks();
    });
  }

  void pickPhoto(FakeAsync async, FaceScanNotifier n) {
    n.setPhoto(testPhoto.file);
    async.flushMicrotasks();
  }

  group('photo', () {
    test('valid photo is stored', () {
      scenario((async, n, read, _) {
        pickPhoto(async, n);
        expect(read().photo, isNotNull);
        expect(read().photoIssue, isNull);
      });
    });

    test('invalid photo clears photo and sets issue', () {
      when(
        () => validator.validate(any()),
      ).thenAnswer((_) async => const Left(QueryPhotoIssue.tooLarge));
      scenario((async, n, read, _) {
        pickPhoto(async, n);
        expect(read().photo, isNull);
        expect(read().photoIssue, QueryPhotoIssue.tooLarge);
      });
    });

    test('photo cannot change while searching', () {
      scenario((async, n, read, _) {
        pickPhoto(async, n);
        n.startSearch(['A']);
        async.flushMicrotasks();
        expect(read().phase, ScanPhase.searching);
        n.clearPhoto();
        expect(read().photo, isNotNull);
      });
    });
  });

  group('startSearch', () {
    test('single folder: upload once → poll → done with matches', () {
      pollScript['A'] = [
        job(
          'A',
          FaceScanJobStatus.completed,
          matches: [match('a.jpg', .9, 'A'), match('b.jpg', .8, 'A')],
        ),
      ];
      scenario((async, n, read, _) {
        pickPhoto(async, n);
        n.startSearch(['A']);
        async.flushMicrotasks();
        expect(read().phase, ScanPhase.searching);
        expect(read().folders['A']!.status, FolderScanStatus.queued);

        async.elapse(const Duration(seconds: 3));
        expect(read().phase, ScanPhase.done);
        expect(read().matches.map((m) => m.path), ['a.jpg', 'b.jpg']);
        verify(
          () => repo.requestUploadPolicy(
            externalId: 'A',
            contentType: 'image/jpeg',
            fileSize: 1000,
            cancelToken: any(named: 'cancelToken'),
          ),
        ).called(1);
      });
    });

    test('multi folder: one upload, merged + deduped by best score', () {
      pollScript['A'] = [
        job(
          'A',
          FaceScanJobStatus.completed,
          matches: [match('p1', .90, 'A'), match('p2', .80, 'A')],
        ),
      ];
      pollScript['B'] = [
        job(
          'B',
          FaceScanJobStatus.completed,
          matches: [match('p1', .95, 'B'), match('p3', .70, 'B')],
        ),
      ];
      scenario((async, n, read, _) {
        pickPhoto(async, n);
        n.startSearch(['A', 'B']);
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 3));

        final s = read();
        expect(s.phase, ScanPhase.done);
        expect(s.matches.map((m) => m.path), ['p1', 'p2', 'p3']);
        expect(s.matches.first.externalId, 'B');
        verify(
          () => repo.uploadQueryPhoto(
            policy: any(named: 'policy'),
            file: any(named: 'file'),
            contentType: any(named: 'contentType'),
            onProgress: any(named: 'onProgress'),
            cancelToken: any(named: 'cancelToken'),
          ),
        ).called(1);
        verify(
          () => repo.createScanJob(
            externalId: any(named: 'externalId'),
            scanImagePath: testPolicy.scanImagePath,
            cancelToken: any(named: 'cancelToken'),
          ),
        ).called(2);
      });
    });

    test('partial failure keeps matches and lists failed folder', () {
      stubCreateFails('B');
      pollScript['A'] = [
        job(
          'A',
          FaceScanJobStatus.completed,
          matches: [match('a.jpg', .9, 'A')],
        ),
      ];
      scenario((async, n, read, _) {
        pickPhoto(async, n);
        n.startSearch(['A', 'B']);
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 3));

        final s = read();
        expect(s.phase, ScanPhase.done);
        expect(s.matches, hasLength(1));
        expect(s.failedFolderIds, ['B']);
        expect(s.folders['B']!.errorMessage, 'No access');
        expect(s.isDefinitelyEmpty, isFalse);
      });
    });

    test('job failure from server → folder failed with message', () {
      pollScript['A'] = [
        job('A', FaceScanJobStatus.failed, error: 'Index broken'),
      ];
      scenario((async, n, read, _) {
        pickPhoto(async, n);
        n.startSearch(['A']);
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 3));
        expect(read().folders['A']!.errorMessage, 'Index broken');
        expect(read().isDefinitelyEmpty, isFalse);
      });
    });

    test('every folder completed with nothing → definitely empty', () {
      pollScript['A'] = [job('A', FaceScanJobStatus.completed)];
      pollScript['B'] = [job('B', FaceScanJobStatus.completed)];
      scenario((async, n, read, _) {
        pickPhoto(async, n);
        n.startSearch(['A', 'B']);
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 3));
        expect(read().isDefinitelyEmpty, isTrue);
      });
    });

    test('no-face and multiple-face flags surface', () {
      pollScript['A'] = [job('A', FaceScanJobStatus.completed, noFace: true)];
      pollScript['B'] = [
        job(
          'B',
          FaceScanJobStatus.completed,
          matches: [match('x', .9, 'B', faces: 2)],
        ),
      ];
      scenario((async, n, read, _) {
        pickPhoto(async, n);
        n.startSearch(['A', 'B']);
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 3));
        expect(read().noFaceDetected, isTrue);
        expect(read().multipleFacesDetected, isTrue);
      });
    });

    test('upload policy failure → uploadError, no jobs created', () {
      when(
        () => repo.requestUploadPolicy(
          externalId: any(named: 'externalId'),
          contentType: any(named: 'contentType'),
          fileSize: any(named: 'fileSize'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer(
        (_) async => const Left(ServerException(message: 'Policy down')),
      );
      scenario((async, n, read, _) {
        pickPhoto(async, n);
        n.startSearch(['A']);
        async.flushMicrotasks();
        expect(read().phase, ScanPhase.uploadError);
        expect(read().uploadErrorMessage, 'Policy down');
        verifyNever(
          () => repo.createScanJob(
            externalId: any(named: 'externalId'),
            scanImagePath: any(named: 'scanImagePath'),
            cancelToken: any(named: 'cancelToken'),
          ),
        );
      });
    });

    test('ignored without photo or folders; caps folder count', () {
      scenario((async, n, read, _) {
        n.startSearch(['A']);
        async.flushMicrotasks();
        expect(read().phase, ScanPhase.idle);

        pickPhoto(async, n);
        n.startSearch([]);
        async.flushMicrotasks();
        expect(read().phase, ScanPhase.idle);

        n.startSearch([for (var i = 0; i < 12; i++) 'F$i']);
        async.flushMicrotasks();
        expect(read().totalFolders, 10);
      });
    });
  });

  group('timing', () {
    test('slow after 60s, still processing after 5 min, polling stops', () {
      scenario((async, n, read, _) {
        pickPhoto(async, n);
        n.startSearch(['A']);
        async.flushMicrotasks();

        async.elapse(const Duration(seconds: 61));
        expect(read().folders['A']!.status, FolderScanStatus.slow);
        expect(read().anySlow, isTrue);
        expect(read().phase, ScanPhase.searching);

        async.elapse(const Duration(minutes: 4));
        expect(read().folders['A']!.status, FolderScanStatus.stillProcessing);
        expect(read().phase, ScanPhase.done);
        expect(read().stillProcessingFolderIds, ['A']);

        final pollsAtStop = pollCalls['A'];
        async.elapse(const Duration(seconds: 30));
        expect(pollCalls['A'], pollsAtStop);
      });
    });

    test('checkAgain re-polls the same job until it completes', () {
      scenario((async, n, read, _) {
        pickPhoto(async, n);
        n.startSearch(['A']);
        async.flushMicrotasks();
        async.elapse(const Duration(minutes: 5, seconds: 3));
        expect(read().folders['A']!.status, FolderScanStatus.stillProcessing);

        pollScript['A'] = [
          job('A', FaceScanJobStatus.completed, matches: [match('a', .9, 'A')]),
        ];
        n.checkAgain('A');
        async.flushMicrotasks();
        expect(read().phase, ScanPhase.done);
        expect(read().folders['A']!.status, FolderScanStatus.completed);
        verify(
          () => repo.getScanJob(
            jobId: 'job-A',
            externalId: 'A',
            cancelToken: any(named: 'cancelToken'),
          ),
        ).called(greaterThan(1));
      });
    });

    test('pause stops polling; resume polls immediately', () {
      scenario((async, n, read, _) {
        pickPhoto(async, n);
        n.startSearch(['A']);
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 3));
        final before = pollCalls['A'];

        n.pause();
        async.elapse(const Duration(seconds: 30));
        expect(pollCalls['A'], before);

        pollScript['A'] = [job('A', FaceScanJobStatus.completed)];
        n.resume();
        async.flushMicrotasks();
        expect(pollCalls['A'], before! + 1);
        expect(read().phase, ScanPhase.done);
      });
    });
  });

  group('retry, cancel, dispose', () {
    test('retryFailed re-creates only failed folders', () {
      stubCreateFails('B');
      pollScript['A'] = [job('A', FaceScanJobStatus.completed)];
      scenario((async, n, read, _) {
        pickPhoto(async, n);
        n.startSearch(['A', 'B']);
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 3));
        expect(read().failedFolderIds, ['B']);

        when(
          () => repo.createScanJob(
            externalId: 'B',
            scanImagePath: any(named: 'scanImagePath'),
            cancelToken: any(named: 'cancelToken'),
          ),
        ).thenAnswer((_) async => Right(job('B', FaceScanJobStatus.queued)));
        pollScript['B'] = [
          job('B', FaceScanJobStatus.completed, matches: [match('b', .9, 'B')]),
        ];
        n.retryFailed();
        async.flushMicrotasks();
        expect(read().phase, ScanPhase.searching);
        async.elapse(const Duration(seconds: 3));

        expect(read().phase, ScanPhase.done);
        expect(read().failedFolderIds, isEmpty);
        expect(read().matches.single.path, 'b');
        verify(
          () => repo.createScanJob(
            externalId: 'A',
            scanImagePath: any(named: 'scanImagePath'),
            cancelToken: any(named: 'cancelToken'),
          ),
        ).called(1);
      });
    });

    test('retry re-uploads the photo when every re-create fails', () {
      stubCreateFails('A');
      scenario((async, n, read, _) {
        pickPhoto(async, n);
        n.startSearch(['A']);
        async.flushMicrotasks();
        expect(read().failedFolderIds, ['A']);

        var attempt = 0;
        when(
          () => repo.createScanJob(
            externalId: 'A',
            scanImagePath: any(named: 'scanImagePath'),
            cancelToken: any(named: 'cancelToken'),
          ),
        ).thenAnswer((_) async {
          attempt++;
          return attempt == 1
              ? const Left(NotFoundException(message: 'Image missing'))
              : Right(job('A', FaceScanJobStatus.queued));
        });
        n.retryFailed();
        async.flushMicrotasks();

        verify(
          () => repo.requestUploadPolicy(
            externalId: any(named: 'externalId'),
            contentType: any(named: 'contentType'),
            fileSize: any(named: 'fileSize'),
            cancelToken: any(named: 'cancelToken'),
          ),
        ).called(2);
        expect(read().folders['A']!.status, FolderScanStatus.queued);
      });
    });

    test('cancel keeps matches and stops polling', () {
      pollScript['A'] = [
        job('A', FaceScanJobStatus.completed, matches: [match('a', .9, 'A')]),
      ];
      scenario((async, n, read, _) {
        pickPhoto(async, n);
        n.startSearch(['A', 'B']);
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 3));
        expect(read().matches, hasLength(1));

        n.cancel();
        final pollsB = pollCalls['B'];
        async.elapse(const Duration(seconds: 30));
        expect(read().phase, ScanPhase.cancelled);
        expect(read().matches, hasLength(1));
        expect(pollCalls['B'], pollsB);
      });
    });

    test('dispose stops all polling', () {
      var pollsAtDispose = 0;
      fakeAsync((async) {
        final container = ProviderContainer(
          overrides: [
            findMyFaceRepositoryProvider.overrideWithValue(repo),
            queryPhotoValidatorProvider.overrideWithValue(validator),
          ],
        );
        final sub = container.listen(faceScanProvider, (_, _) {});
        final n = container.read(faceScanProvider.notifier);
        n.setPhoto(testPhoto.file);
        async.flushMicrotasks();
        n.startSearch(['A']);
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 3));
        pollsAtDispose = pollCalls['A']!;

        sub.close();
        container.dispose();
        async.elapse(const Duration(seconds: 30));
      });
      expect(pollCalls['A'], pollsAtDispose);
    });
  });

  group('isStaleFor', () {
    test('false while results match inputs; true after changes', () {
      pollScript['A'] = [job('A', FaceScanJobStatus.completed)];
      scenario((async, n, read, _) {
        pickPhoto(async, n);
        n.startSearch(['A']);
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 3));

        expect(read().isStaleFor(['A']), isFalse);
        expect(read().isStaleFor(['A', 'B']), isTrue);

        pickPhoto(async, n);
        expect(read().photoChangedSinceSearch, isTrue);
        expect(read().isStaleFor(['A']), isTrue);
      });
    });

    test('never stale while searching', () {
      scenario((async, n, read, _) {
        pickPhoto(async, n);
        n.startSearch(['A']);
        async.flushMicrotasks();
        expect(read().isStaleFor(['B']), isFalse);
      });
    });
  });
}
