import 'package:beige/features/find_my_face/presentation/providers/face_scan_state.dart';
import 'package:beige/features/find_my_face/presentation/utils/face_scan_copy.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../find_my_face_test_helpers.dart';

FolderScan _f(String id, FolderScanStatus s, {String? error}) => FolderScan(
  externalId: id,
  status: s,
  startedAt: DateTime(2026),
  errorMessage: error,
);

void main() {
  group('FaceScanCopy.summary', () {
    test('searching counts finished folders and photos', () {
      final s = FaceScanState(
        phase: ScanPhase.searching,
        searchedFolderIds: const ['A', 'B', 'C', 'D'],
        folders: {
          'A': _f('A', FolderScanStatus.completed),
          'B': _f('B', FolderScanStatus.failed),
          'C': _f('C', FolderScanStatus.processing),
          'D': _f('D', FolderScanStatus.queued),
        },
        matches: [for (var i = 0; i < 12; i++) match('p$i', .9, 'A')],
      );
      expect(
        FaceScanCopy.summary(s),
        'Searching 2 of 4 folders · 12 photos found',
      );
    });

    test('done lists failures and still-processing; singular forms', () {
      final s = FaceScanState(
        phase: ScanPhase.done,
        searchedFolderIds: const ['A', 'B', 'C'],
        folders: {
          'A': _f('A', FolderScanStatus.completed),
          'B': _f('B', FolderScanStatus.failed),
          'C': _f('C', FolderScanStatus.stillProcessing),
        },
        matches: [match('p', .9, 'A')],
      );
      expect(
        FaceScanCopy.summary(s),
        "1 photo found · 1 folder couldn't be searched · "
        '1 folder still processing',
      );
    });

    test('uploading, cancelled, idle', () {
      expect(
        FaceScanCopy.summary(const FaceScanState(phase: ScanPhase.uploading)),
        'Uploading photo',
      );
      expect(
        FaceScanCopy.summary(const FaceScanState(phase: ScanPhase.cancelled)),
        'Search cancelled · 0 photos found',
      );
      expect(FaceScanCopy.summary(const FaceScanState()), '');
    });
  });

  group('FaceScanCopy.detail / folderStatus', () {
    test('slow folder adds "Taking longer than usual" while searching', () {
      final s = FaceScanState(
        phase: ScanPhase.searching,
        searchedFolderIds: const ['A'],
        folders: {'A': _f('A', FolderScanStatus.slow)},
      );
      expect(FaceScanCopy.detail(s), 'Taking longer than usual');
      expect(FaceScanCopy.detail(const FaceScanState()), isNull);
    });

    test('folder status text never relies on colour alone', () {
      expect(
        FaceScanCopy.folderStatus(_f('A', FolderScanStatus.queued)),
        'Waiting',
      );
      expect(
        FaceScanCopy.folderStatus(_f('A', FolderScanStatus.stillProcessing)),
        'Still processing',
      );
      expect(
        FaceScanCopy.folderStatus(_f('A', FolderScanStatus.completed)),
        '0 photos',
      );
    });

    test('failed folder shows server message or fallback', () {
      expect(
        FaceScanCopy.folderStatus(
          _f('A', FolderScanStatus.failed, error: 'No access'),
        ),
        'No access',
      );
      expect(
        FaceScanCopy.folderStatus(_f('A', FolderScanStatus.failed)),
        "Couldn't search",
      );
    });
  });
}
