import '../providers/face_scan_state.dart';

/// User-facing strings derived from scan state.
abstract final class FaceScanCopy {
  static String photos(int n) => n == 1 ? '1 photo' : '$n photos';
  static String folders(int n) => n == 1 ? '1 folder' : '$n folders';

  /// One-line summary for the results header.
  static String summary(FaceScanState s) {
    final found = '${photos(s.matches.length)} found';
    switch (s.phase) {
      case ScanPhase.idle:
      case ScanPhase.uploadError:
        return '';
      case ScanPhase.uploading:
        return 'Uploading photo';
      case ScanPhase.searching:
        final finished = s.totalFolders - s.activeFolders;
        return 'Searching $finished of ${folders(s.totalFolders)} · $found';
      case ScanPhase.cancelled:
        return 'Search cancelled · $found';
      case ScanPhase.done:
        final parts = [found];
        final failed = s.failedFolderIds.length;
        final still = s.stillProcessingFolderIds.length;
        if (failed > 0) {
          parts.add("${folders(failed)} couldn't be searched");
        }
        if (still > 0) parts.add('${folders(still)} still processing');
        return parts.join(' · ');
    }
  }

  /// Secondary line under the summary, if any.
  static String? detail(FaceScanState s) {
    if (s.phase == ScanPhase.searching && s.anySlow) {
      return 'Taking longer than usual';
    }
    return null;
  }

  static String folderStatus(FolderScan f) => switch (f.status) {
    FolderScanStatus.creating || FolderScanStatus.queued => 'Waiting',
    FolderScanStatus.processing => 'Searching',
    FolderScanStatus.slow => 'Taking longer than usual',
    FolderScanStatus.stillProcessing => 'Still processing',
    FolderScanStatus.completed => photos(f.matches.length),
    FolderScanStatus.failed => f.errorMessage ?? "Couldn't search",
  };
}
