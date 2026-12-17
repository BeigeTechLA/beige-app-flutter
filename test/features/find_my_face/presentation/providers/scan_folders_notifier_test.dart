import 'dart:async';

import 'package:beige/core/network/exceptions/app_exception.dart';
import 'package:beige/features/find_my_face/domain/entities/folder_index_status.dart';
import 'package:beige/features/find_my_face/domain/entities/scan_folder.dart';
import 'package:beige/features/find_my_face/presentation/providers/find_my_face_providers.dart';
import 'package:beige/features/find_my_face/presentation/providers/scan_folders_notifier.dart';
import 'package:beige/features/find_my_face/presentation/providers/scan_folders_state.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../find_my_face_test_helpers.dart';

void main() {
  late MockFindMyFaceRepository repo;
  late ProviderContainer container;

  setUpAll(registerFindMyFaceFallbacks);

  void stubFolders(List<ScanFolder> folders) {
    when(
      () => repo.getFolders(cancelToken: any(named: 'cancelToken')),
    ).thenAnswer((_) async => Right(folders));
  }

  Future<ScanFoldersNotifier> start() async {
    container = ProviderContainer(
      overrides: [findMyFaceRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    container.listen(scanFoldersProvider, (_, _) {});
    final n = container.read(scanFoldersProvider.notifier);
    await pumpEventQueue();
    return n;
  }

  ScanFoldersState read() => container.read(scanFoldersProvider);

  setUp(() {
    repo = MockFindMyFaceRepository();
  });

  group('load', () {
    test('ready with all folders', () async {
      stubFolders([folder('1'), folder('2')]);
      await start();
      expect(read().status, FoldersLoadStatus.ready);
      expect(read().folders, hasLength(2));
    });

    test('error keeps message', () async {
      when(
        () => repo.getFolders(cancelToken: any(named: 'cancelToken')),
      ).thenAnswer((_) async => const Left(NoInternetException()));
      await start();
      expect(read().status, FoldersLoadStatus.error);
      expect(read().errorMessage, isNotEmpty);
    });

    test('reload drops selections that no longer exist', () async {
      stubFolders([folder('1'), folder('2')]);
      final n = await start();
      n.toggle('1');
      n.toggle('2');

      stubFolders([folder('2')]);
      await n.load();
      expect(read().selectedIds, ['2']);
    });
  });

  group('search', () {
    test('matches project and folder name, case-insensitive', () async {
      stubFolders([
        folder('1', project: 'Wedding Rach'),
        folder('2', project: 'Corporate'),
      ]);
      final n = await start();

      n.setQuery('wedding');
      expect(read().filtered.map((f) => f.externalId), ['1']);
      n.setQuery('FOLDER_2');
      expect(read().filtered.map((f) => f.externalId), ['2']);
    });

    test('blank query returns everything', () async {
      stubFolders([folder('1'), folder('2')]);
      final n = await start();
      n.setQuery('   ');
      expect(read().filtered, hasLength(2));
    });

    test('no match returns empty (full list, so definitive)', () async {
      stubFolders([folder('1')]);
      final n = await start();
      n.setQuery('zzz');
      expect(read().filtered, isEmpty);
    });
  });

  group('selection', () {
    final many = [for (var i = 0; i < 12; i++) folder('$i')];

    test('toggle adds/removes in pick order', () async {
      stubFolders(many);
      final n = await start();
      n.toggle('3');
      n.toggle('1');
      expect(read().selectedIds, ['3', '1']);
      expect(read().selectedFolders.map((f) => f.externalId), ['3', '1']);
      n.toggle('3');
      expect(read().selectedIds, ['1']);
    });

    test('cap of 10 rejects the 11th', () async {
      stubFolders(many);
      final n = await start();
      for (var i = 0; i < 10; i++) {
        expect(n.toggle('$i'), isTrue);
      }
      expect(read().isAtCap, isTrue);
      expect(n.toggle('10'), isFalse);
      expect(read().selectedIds, hasLength(10));
    });

    test('select all only when ≤ 10 folders; clear empties', () async {
      stubFolders(many);
      final n = await start();
      expect(read().canSelectAll, isFalse);
      n.selectAll();
      expect(read().selectedIds, isEmpty);

      stubFolders([folder('a'), folder('b')]);
      await n.load();
      expect(read().canSelectAll, isTrue);
      n.selectAll();
      expect(read().selectedIds, ['a', 'b']);
      n.clear();
      expect(read().selectedIds, isEmpty);
    });

    test('remove deletes a chip', () async {
      stubFolders([folder('a'), folder('b')]);
      final n = await start();
      n.selectAll();
      n.remove('a');
      expect(read().selectedIds, ['b']);
    });
  });

  group('index status', () {
    test('fetched once per folder and cached', () async {
      stubFolders([folder('1')]);
      when(
        () => repo.getIndexStatus('1', cancelToken: any(named: 'cancelToken')),
      ).thenAnswer(
        (_) async => const Right(
          FolderIndexStatus(externalId: '1', state: IndexState.ready),
        ),
      );
      final n = await start();
      n.requestStatus('1');
      n.requestStatus('1');
      await pumpEventQueue();
      n.requestStatus('1');

      expect(read().statuses['1']!.state, IndexState.ready);
      verify(
        () => repo.getIndexStatus('1', cancelToken: any(named: 'cancelToken')),
      ).called(1);
    });

    test('at most 4 requests in flight', () async {
      stubFolders([]);
      final pending = <Completer<Either<AppException, FolderIndexStatus>>>[];
      var inFlight = 0;
      var maxInFlight = 0;
      when(
        () =>
            repo.getIndexStatus(any(), cancelToken: any(named: 'cancelToken')),
      ).thenAnswer((inv) {
        inFlight++;
        maxInFlight = inFlight > maxInFlight ? inFlight : maxInFlight;
        final c = Completer<Either<AppException, FolderIndexStatus>>();
        pending.add(c);
        return c.future.whenComplete(() => inFlight--);
      });
      final n = await start();
      for (var i = 0; i < 7; i++) {
        n.requestStatus('$i');
      }
      expect(pending, hasLength(4));

      while (pending.isNotEmpty) {
        final c = pending.removeAt(0);
        c.complete(
          const Right(
            FolderIndexStatus(externalId: 'x', state: IndexState.ready),
          ),
        );
        await pumpEventQueue();
      }
      expect(maxInFlight, 4);
      verify(
        () =>
            repo.getIndexStatus(any(), cancelToken: any(named: 'cancelToken')),
      ).called(7);
    });

    test('failure is silent (no label)', () async {
      stubFolders([folder('1')]);
      when(
        () => repo.getIndexStatus('1', cancelToken: any(named: 'cancelToken')),
      ).thenAnswer((_) async => const Left(ServerException()));
      final n = await start();
      n.requestStatus('1');
      await pumpEventQueue();
      expect(read().statuses, isEmpty);
      expect(read().status, FoldersLoadStatus.ready);
    });
  });
}
