import 'dart:async';

import 'package:beige/core/network/exceptions/app_exception.dart';
import 'package:beige/features/find_my_face/presentation/models/face_match_viewer_args.dart';
import 'package:beige/features/find_my_face/presentation/providers/face_match_url_provider.dart';
import 'package:beige/features/find_my_face/presentation/providers/find_my_face_providers.dart';
import 'package:beige/features/find_my_face/presentation/screens/face_match_viewer_screen.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../find_my_face_test_helpers.dart';

void main() {
  late MockFindMyFaceRepository repo;
  late Completer<Either<AppException, String>> download;

  setUpAll(registerFindMyFaceFallbacks);

  setUp(() {
    repo = MockFindMyFaceRepository();
    download = Completer();
    when(
      () => repo.downloadPhoto(
        path: any(named: 'path'),
        fileName: any(named: 'fileName'),
        forSharing: any(named: 'forSharing'),
        onProgress: any(named: 'onProgress'),
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer((inv) {
      final onProgress =
          inv.namedArguments[#onProgress] as void Function(int, int)?;
      onProgress?.call(45, 100);
      return download.future;
    });
  });

  final matches = [
    match('a.jpg', .9, 'A'),
    match('b.jpg', .8, 'A'),
    match('c.jpg', .7, 'A'),
  ];

  Future<void> pumpViewer(WidgetTester tester, FaceMatchViewerArgs args) async {
    // Created inside the test's fake-async zone so pump() drives it.
    download = Completer();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          findMyFaceRepositoryProvider.overrideWithValue(repo),
          shareFileProvider.overrideWithValue((_) async {}),
          faceMatchUrlProvider.overrideWith(
            (ref, key) => Completer<String>().future,
          ),
        ],
        child: MaterialApp(home: FaceMatchViewerScreen(args: args)),
      ),
    );
    await tester.pump();
  }

  testWidgets('shows position "2 of 3" and updates on swipe', (tester) async {
    await pumpViewer(
      tester,
      FaceMatchViewerArgs(matches: matches, initialIndex: 1),
    );
    expect(find.text('2 of 3'), findsOneWidget);

    await tester.timedDrag(
      find.byType(PageView),
      const Offset(-600, 0),
      const Duration(milliseconds: 300),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('3 of 3'), findsOneWidget);
  });

  testWidgets('save shows progress, then success message', (tester) async {
    await pumpViewer(
      tester,
      FaceMatchViewerArgs(matches: matches, initialIndex: 0),
    );
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('Downloading 45%'), findsOneWidget);

    download.complete(const Right('/downloads/a.jpg'));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('Saved to'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('save failure shows a retryable error', (tester) async {
    await pumpViewer(
      tester,
      FaceMatchViewerArgs(matches: matches, initialIndex: 0),
    );
    await tester.tap(find.text('Save'));
    await tester.pump();
    download.complete(const Left(NoInternetException()));
    await tester.pump();
    await tester.pump();

    expect(find.text("Couldn't save this photo. Try again."), findsOneWidget);
    expect(find.text('Downloading 45%'), findsNothing);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('missing route args show a fallback, no actions', (tester) async {
    await pumpViewer(tester, FaceMatchViewerArgs.empty);
    expect(find.text('Photo unavailable'), findsOneWidget);
    expect(find.text('Save'), findsNothing);
  });
}
