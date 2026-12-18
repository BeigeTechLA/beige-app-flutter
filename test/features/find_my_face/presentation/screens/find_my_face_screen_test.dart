import 'dart:async';

import 'package:beige/core/network/exceptions/app_exception.dart';
import 'package:beige/core/providers/core_providers.dart';
import 'package:beige/features/find_my_face/domain/entities/face_scan_job.dart';
import 'package:beige/features/find_my_face/domain/entities/face_scan_upload_policy.dart';
import 'package:beige/features/find_my_face/domain/entities/folder_index_status.dart';
import 'package:beige/features/find_my_face/domain/entities/query_photo.dart';
import 'package:beige/features/find_my_face/domain/entities/scan_folder.dart';
import 'package:beige/features/find_my_face/presentation/providers/face_match_url_provider.dart';
import 'package:beige/features/find_my_face/presentation/providers/face_scan_consent_provider.dart';
import 'package:beige/features/find_my_face/presentation/providers/find_my_face_providers.dart';
import 'package:beige/features/find_my_face/presentation/screens/find_my_face_screen.dart';
import 'package:beige/features/find_my_face/presentation/widgets/face_match_tile.dart';
import 'package:beige/features/find_my_face/presentation/widgets/folder_select_field.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../find_my_face_test_helpers.dart';

class _MockPicker extends Mock implements ImagePicker {}

void main() {
  late MockFindMyFaceRepository repo;
  late MockQueryPhotoValidator validator;
  late _MockPicker picker;
  late SharedPreferences prefs;
  late int settingsOpened;
  late List<FaceScanJob> pollResults;

  setUpAll(() {
    registerFindMyFaceFallbacks();
    registerFallbackValue(ImageSource.gallery);
    registerFallbackValue(CameraDevice.front);
  });

  void stubFolders(List<ScanFolder> folders) {
    when(
      () => repo.getFolders(cancelToken: any(named: 'cancelToken')),
    ).thenAnswer((_) async => Right(folders));
  }

  void stubPick({Object? error}) {
    when(
      () => picker.pickImage(
        source: any(named: 'source'),
        maxWidth: any(named: 'maxWidth'),
        maxHeight: any(named: 'maxHeight'),
        imageQuality: any(named: 'imageQuality'),
        preferredCameraDevice: any(named: 'preferredCameraDevice'),
        requestFullMetadata: any(named: 'requestFullMetadata'),
      ),
    ).thenAnswer((_) async {
      if (error != null) throw error;
      return XFile('selfie.jpg');
    });
  }

  setUp(() async {
    repo = MockFindMyFaceRepository();
    validator = MockQueryPhotoValidator();
    picker = _MockPicker();
    settingsOpened = 0;
    pollResults = [job('A', FaceScanJobStatus.processing)];
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();

    stubFolders([
      folder('A', project: 'Wedding – Rach'),
      folder('B', project: 'Corporate – Harsh'),
      folder('C'),
    ]);
    when(
      () => repo.getIndexStatus(any(), cancelToken: any(named: 'cancelToken')),
    ).thenAnswer(
      (inv) async => Right(
        FolderIndexStatus(
          externalId: inv.positionalArguments.first as String,
          state: IndexState.preparing,
        ),
      ),
    );
    when(
      () => validator.validate(any()),
    ).thenAnswer((_) async => Right(testPhoto));
    stubPick();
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
    ).thenAnswer((_) async => Right(pollResults.first));
  });

  Future<void> pumpScreen(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
    bool consented = true,
  }) async {
    if (consented) {
      await prefs.setBool(FaceScanConsentNotifier.prefsKey, true);
    }
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          findMyFaceRepositoryProvider.overrideWithValue(repo),
          queryPhotoValidatorProvider.overrideWithValue(validator),
          faceImagePickerProvider.overrideWithValue(picker),
          openAppSettingsProvider.overrideWithValue(() async {
            settingsOpened++;
            return true;
          }),
          // Thumbnails never resolve in tests (no network).
          faceMatchUrlProvider.overrideWith(
            (ref, key) => Completer<String>().future,
          ),
        ],
        child: MediaQuery(
          data: MediaQueryData(
            size: size,
            textScaler: TextScaler.linear(textScale),
          ),
          child: const MaterialApp(home: FindMyFaceScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Unmounts the screen so poll timers are cancelled before the test ends.
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  }

  Future<void> selectFolders(WidgetTester tester, List<String> names) async {
    await tester.tap(find.byType(FolderSelectField));
    await tester.pumpAndSettle();
    for (final n in names) {
      await tester.tap(find.text(n));
      await tester.pump();
    }
    await tester.tap(find.textContaining('Done'));
    await tester.pumpAndSettle();
  }

  Future<void> choosePhoto(WidgetTester tester) async {
    await tester.tap(find.text('Choose photo'));
    await tester.pumpAndSettle();
  }

  bool enabled(WidgetTester tester, String label) {
    final button = tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text(label),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
    );
    return button.onPressed != null;
  }

  group('start state', () {
    testWidgets('task-first copy, neutral guidance, no results section', (
      tester,
    ) async {
      await pumpScreen(tester);

      expect(find.text('Find photos of yourself'), findsOneWidget);
      expect(find.text('Choose at least one folder.'), findsOneWidget);
      expect(find.text('Results'), findsNothing);
      expect(find.textContaining('candidates'), findsNothing);
      expect(enabled(tester, 'Take selfie'), isFalse);
      expect(enabled(tester, 'Choose photo'), isFalse);
    });

    testWidgets('large text at narrow width renders without overflow', (
      tester,
    ) async {
      await pumpScreen(tester, size: const Size(320, 640), textScale: 2);
      await tester.scrollUntilVisible(
        find.text('Choose photo'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Take selfie'), findsOneWidget);
    });
  });

  group('folder picker', () {
    testWidgets('project name first, folder name below; no Project chip', (
      tester,
    ) async {
      await pumpScreen(tester);
      await tester.tap(find.text('Choose folders'));
      await tester.pumpAndSettle();

      expect(find.text('Wedding – Rach'), findsOneWidget);
      expect(find.text('folder_A'), findsOneWidget);
      expect(find.text('Project'), findsNothing);
      expect(find.text('Preparing'), findsWidgets);
    });

    testWidgets('selecting shows 2 chips + "+n more" and enables photo', (
      tester,
    ) async {
      await pumpScreen(tester);
      await selectFolders(tester, [
        'Wedding – Rach',
        'Corporate – Harsh',
        'folder_C',
      ]);

      expect(find.text('3 folders selected'), findsOneWidget);
      expect(find.text('+1 more'), findsOneWidget);
      expect(find.text('Choose at least one folder.'), findsNothing);
      expect(enabled(tester, 'Choose photo'), isTrue);
    });

    testWidgets('search with no match says so; cap blocks the 11th folder', (
      tester,
    ) async {
      stubFolders([for (var i = 0; i < 12; i++) folder('$i', project: 'P$i')]);
      await pumpScreen(tester);
      await tester.tap(find.text('Choose folders'));
      await tester.pumpAndSettle();

      expect(find.text('Select all'), findsNothing);
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pump();
      expect(find.text('No folders match "zzz"'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '');
      await tester.pump();
      for (var i = 0; i < 10; i++) {
        await tester.ensureVisible(find.text('P$i'));
        await tester.tap(find.text('P$i'));
        await tester.pump();
      }
      expect(find.text('Up to 10 folders per search.'), findsOneWidget);
      await tester.ensureVisible(find.text('P10'));
      await tester.tap(find.text('P10'));
      await tester.pump();
      expect(find.text('Done (10)'), findsOneWidget);
    });
  });

  group('photo', () {
    testWidgets('chosen photo shows preview, guidance and search button', (
      tester,
    ) async {
      await pumpScreen(tester);
      await selectFolders(tester, ['Wedding – Rach']);
      await choosePhoto(tester);

      expect(
        find.text('Use a clear photo with only your face visible.'),
        findsOneWidget,
      );
      expect(find.text('Change photo'), findsOneWidget);
      expect(find.text('Find my photos'), findsOneWidget);
      expect(find.text('Choose photo'), findsNothing);
    });

    testWidgets('invalid photo shows the reason', (tester) async {
      when(
        () => validator.validate(any()),
      ).thenAnswer((_) async => const Left(QueryPhotoIssue.tooLarge));
      await pumpScreen(tester);
      await selectFolders(tester, ['Wedding – Rach']);
      await choosePhoto(tester);

      expect(find.textContaining('over 5MB'), findsOneWidget);
      expect(find.text('Find my photos'), findsNothing);
    });

    testWidgets('camera denied offers gallery and settings', (tester) async {
      stubPick(error: PlatformException(code: 'camera_access_denied'));
      await pumpScreen(tester);
      await selectFolders(tester, ['Wedding – Rach']);
      await tester.tap(find.text('Take selfie'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Camera access is off'), findsOneWidget);
      await tester.tap(find.text('Open Settings'));
      await tester.pump();
      expect(settingsOpened, 1);
    });
  });

  group('consent', () {
    testWidgets('"Not now" does not search; agreeing searches + remembers', (
      tester,
    ) async {
      await pumpScreen(tester, consented: false);
      await selectFolders(tester, ['Wedding – Rach']);
      await choosePhoto(tester);

      await tester.tap(find.text('Find my photos'));
      await tester.pumpAndSettle();
      expect(find.text('Before we search'), findsOneWidget);
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      verifyNever(
        () => repo.requestUploadPolicy(
          externalId: any(named: 'externalId'),
          contentType: any(named: 'contentType'),
          fileSize: any(named: 'fileSize'),
          cancelToken: any(named: 'cancelToken'),
        ),
      );

      await tester.tap(find.text('Find my photos'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Agree & continue'));
      await tester.pump();
      await tester.pump();
      expect(prefs.getBool(FaceScanConsentNotifier.prefsKey), isTrue);
      expect(find.text('Results'), findsOneWidget);
      await unmount(tester);
    });
  });

  group('searching and results', () {
    Future<void> startSearch(WidgetTester tester, List<String> names) async {
      await pumpScreen(tester, size: const Size(390, 2400));
      await selectFolders(tester, names);
      await choosePhoto(tester);
      await tester.tap(find.text('Find my photos'));
      await tester.pump();
      await tester.pump();
    }

    testWidgets('searching locks inputs and summarises progress', (
      tester,
    ) async {
      await startSearch(tester, ['Wedding – Rach']);

      expect(
        find.text('Searching 0 of 1 folder · 0 photos found'),
        findsOneWidget,
      );
      expect(find.text('Cancel search'), findsOneWidget);
      await tester.tap(find.byType(FolderSelectField));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Search folders'), findsNothing);
      await unmount(tester);
    });

    testWidgets('back during search asks to stop', (tester) async {
      await startSearch(tester, ['Wedding – Rach']);
      final menu = tester.widget<IconButton>(
        find.ancestor(
          of: find.byTooltip('Open menu'),
          matching: find.byType(IconButton),
        ),
      );
      expect(menu.onPressed, isNull);
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Stop searching?'), findsOneWidget);
      await tester.tap(find.text('Keep searching'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Cancel search'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('matches render as a 2-column grid on narrow phones', (
      tester,
    ) async {
      pollResults = [
        job(
          'A',
          FaceScanJobStatus.completed,
          matches: [for (var i = 0; i < 4; i++) match('p$i', .9, 'A')],
        ),
      ];
      await startSearch(tester, ['Wedding – Rach']);
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();

      expect(find.text('4 photos found'), findsOneWidget);
      expect(find.byType(FaceMatchTile), findsNWidgets(4));
      final tileWidth = tester.getSize(find.byType(FaceMatchTile).first).width;
      expect(tileWidth, greaterThan(390 / 3));
      await unmount(tester);
    });

    testWidgets('all folders empty → "No photos found"', (tester) async {
      pollResults = [job('A', FaceScanJobStatus.completed)];
      await startSearch(tester, ['Wedding – Rach']);
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();

      expect(find.text('No photos found'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('failed folder offers retry and keeps other matches', (
      tester,
    ) async {
      when(
        () => repo.createScanJob(
          externalId: 'B',
          scanImagePath: any(named: 'scanImagePath'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer(
        (_) async => const Left(ForbiddenException(message: 'No access')),
      );
      pollResults = [
        job('A', FaceScanJobStatus.completed, matches: [match('p', .9, 'A')]),
      ];
      await startSearch(tester, ['Wedding – Rach', 'Corporate – Harsh']);
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();

      expect(find.textContaining("couldn't be searched"), findsOneWidget);
      expect(find.text('Retry failed folders'), findsOneWidget);
      expect(find.text('No photos found'), findsNothing);
      expect(find.byType(FaceMatchTile), findsOneWidget);

      await tester.tap(find.textContaining('1 photo found'));
      await tester.pump();
      expect(find.text('No access'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('no face in photo → guidance with Change photo', (
      tester,
    ) async {
      pollResults = [job('A', FaceScanJobStatus.completed, noFace: true)];
      await startSearch(tester, ['Wedding – Rach']);
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();

      expect(find.textContaining("couldn't find a face"), findsOneWidget);
      expect(find.text('No photos found'), findsNothing);
      await unmount(tester);
    });

    testWidgets('changing folders after results shows stale banner', (
      tester,
    ) async {
      pollResults = [job('A', FaceScanJobStatus.completed)];
      await startSearch(tester, ['Wedding – Rach']);
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();

      await selectFolders(tester, ['Corporate – Harsh']);
      expect(find.textContaining('Selection changed'), findsOneWidget);
      expect(find.text('Search again'), findsOneWidget);
      await unmount(tester);
    });
  });
}
