import 'dart:async';

import 'package:beige/core/network/exceptions/app_exception.dart';
import 'package:beige/features/find_my_face/presentation/providers/face_match_actions_notifier.dart';
import 'package:beige/features/find_my_face/presentation/providers/face_match_actions_state.dart';
import 'package:beige/features/find_my_face/presentation/providers/find_my_face_providers.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../find_my_face_test_helpers.dart';

void main() {
  late MockFindMyFaceRepository repo;
  late List<String> shared;
  late bool shareThrows;
  late ProviderContainer container;

  setUpAll(registerFindMyFaceFallbacks);

  void stubDownload(
    Future<Either<AppException, String>> Function(
      void Function(int, int)? onProgress,
      bool forSharing,
    )
    answer,
  ) {
    when(
      () => repo.downloadPhoto(
        path: any(named: 'path'),
        fileName: any(named: 'fileName'),
        forSharing: any(named: 'forSharing'),
        onProgress: any(named: 'onProgress'),
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer(
      (inv) => answer(
        inv.namedArguments[#onProgress] as void Function(int, int)?,
        inv.namedArguments[#forSharing] as bool,
      ),
    );
  }

  setUp(() {
    repo = MockFindMyFaceRepository();
    shared = [];
    shareThrows = false;
    container = ProviderContainer(
      overrides: [
        findMyFaceRepositoryProvider.overrideWithValue(repo),
        shareFileProvider.overrideWithValue((path) async {
          if (shareThrows) throw Exception('share failed');
          shared.add(path);
        }),
      ],
    );
    addTearDown(container.dispose);
    container.listen(faceMatchActionsProvider, (_, _) {});
  });

  FaceMatchActionsNotifier notifier() =>
      container.read(faceMatchActionsProvider.notifier);
  FaceMatchActionsState read() => container.read(faceMatchActionsProvider);

  final photo = match('a/b/c.jpg', .9, 'A');

  group('download', () {
    test('reports progress then success; saves to downloads', () async {
      final progressSeen = <double?>[];
      container.listen(
        faceMatchActionsProvider,
        (_, next) => progressSeen.add(next.progress),
      );
      stubDownload((onProgress, forSharing) async {
        expect(forSharing, isFalse);
        onProgress?.call(50, 100);
        return const Right('/downloads/c.jpg');
      });

      await notifier().download(photo);
      expect(read().status, FaceMatchActionStatus.succeeded);
      expect(read().action, FaceMatchAction.download);
      expect(progressSeen, contains(0.5));
      expect(shared, isEmpty);
    });

    test('failure surfaces the message', () async {
      stubDownload(
        (_, _) async => const Left(ServerException(message: 'Offline')),
      );
      await notifier().download(photo);
      expect(read().status, FaceMatchActionStatus.failed);
      expect(read().errorMessage, 'Offline');
    });

    test('second tap while running is ignored', () async {
      final gate = Completer<Either<AppException, String>>();
      stubDownload((_, _) => gate.future);

      final first = notifier().download(photo);
      expect(read().isRunning, isTrue);
      await notifier().download(photo);
      gate.complete(const Right('/d/c.jpg'));
      await first;
      verify(
        () => repo.downloadPhoto(
          path: any(named: 'path'),
          fileName: any(named: 'fileName'),
          forSharing: any(named: 'forSharing'),
          onProgress: any(named: 'onProgress'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).called(1);
    });
  });

  group('share', () {
    test('downloads to a temp file then opens the share sheet', () async {
      stubDownload((_, forSharing) async {
        expect(forSharing, isTrue);
        return const Right('/tmp/c.jpg');
      });
      await notifier().share(photo);
      expect(shared, ['/tmp/c.jpg']);
      expect(read().status, FaceMatchActionStatus.succeeded);
    });

    test('download failure → failed, share sheet never opens', () async {
      stubDownload((_, _) async => const Left(ServerException()));
      await notifier().share(photo);
      expect(shared, isEmpty);
      expect(read().status, FaceMatchActionStatus.failed);
    });

    test('share sheet error → failed', () async {
      shareThrows = true;
      stubDownload((_, _) async => const Right('/tmp/c.jpg'));
      await notifier().share(photo);
      expect(read().status, FaceMatchActionStatus.failed);
      expect(read().action, FaceMatchAction.share);
    });
  });
}
