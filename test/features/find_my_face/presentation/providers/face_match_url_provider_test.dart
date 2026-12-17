import 'package:beige/core/network/exceptions/app_exception.dart';
import 'package:beige/features/find_my_face/domain/entities/signed_view_url.dart';
import 'package:beige/features/find_my_face/presentation/providers/face_match_url_provider.dart';
import 'package:beige/features/find_my_face/presentation/providers/find_my_face_providers.dart';
import 'package:dartz/dartz.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../find_my_face_test_helpers.dart';

void main() {
  late MockFindMyFaceRepository repo;
  const key = (path: 'a/b.jpg', thumbnail: true);

  setUpAll(registerFindMyFaceFallbacks);

  setUp(() {
    repo = MockFindMyFaceRepository();
    when(
      () => repo.getViewUrl(
        path: any(named: 'path'),
        thumbnail: any(named: 'thumbnail'),
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer(
      (_) async => const Right(SignedViewUrl(url: 'https://signed')),
    );
  });

  ProviderContainer make() => ProviderContainer(
    overrides: [findMyFaceRepositoryProvider.overrideWithValue(repo)],
  );

  int calls() => verify(
    () => repo.getViewUrl(
      path: any(named: 'path'),
      thumbnail: any(named: 'thumbnail'),
      cancelToken: any(named: 'cancelToken'),
    ),
  ).callCount;

  test('resolves signed url and forwards key', () async {
    final c = make();
    addTearDown(c.dispose);
    expect(await c.read(faceMatchUrlProvider(key).future), 'https://signed');
    verify(
      () => repo.getViewUrl(
        path: 'a/b.jpg',
        thumbnail: true,
        cancelToken: any(named: 'cancelToken'),
      ),
    ).called(1);
  });

  test('cached within TTL after listener leaves; refetched after', () {
    fakeAsync((async) {
      final c = make();
      final sub = c.listen(faceMatchUrlProvider(key), (_, _) {});
      async.flushMicrotasks();
      sub.close();
      async.elapse(const Duration(minutes: 1));

      final sub2 = c.listen(faceMatchUrlProvider(key), (_, _) {});
      async.flushMicrotasks();
      expect(sub2.read().value, 'https://signed');
      sub2.close();
      expect(calls(), 1);

      async.elapse(const Duration(minutes: 5));
      c.listen(faceMatchUrlProvider(key), (_, _) {});
      async.flushMicrotasks();
      expect(calls(), 1); // verify() resets the count → this is the refetch
      c.dispose();
    });
  });

  test('error surfaces without automatic retry', () {
    when(
      () => repo.getViewUrl(
        path: any(named: 'path'),
        thumbnail: any(named: 'thumbnail'),
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer((_) async => const Left(NotFoundException()));
    fakeAsync((async) {
      final c = make();
      final sub = c.listen(faceMatchUrlProvider(key), (_, _) {});
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 30));

      expect(sub.read().error, isA<NotFoundException>());
      expect(calls(), 1);
      c.dispose();
    });
  });
}
