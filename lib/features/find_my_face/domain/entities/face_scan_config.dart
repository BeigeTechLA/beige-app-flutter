/// Tuning constants for Find My Face scans (values agreed with backend doc).
abstract final class FaceScanConfig {
  // Scan-job request body.
  static const double threshold = 0.78;
  static const double minScore = 0.78;
  static const int maxResults = 60;
  static const int candidateLimit = 50;
  static const int fallbackCandidateLimit = 70;
  static const bool backgroundReindex = true;
  static const int backgroundBatchLimit = 120;
  static const int backgroundConcurrency = 2;

  // Client-side limits.
  static const int maxFolders = 10;
  static const int maxPhotoBytes = 5 * 1024 * 1024;
  static const Set<String> allowedContentTypes = {'image/jpeg', 'image/png'};

  // Polling.
  static const Duration pollInterval = Duration(seconds: 3);
  static const Duration slowAfter = Duration(seconds: 60);
  static const Duration hardStopAfter = Duration(minutes: 5);
  static const int maxConcurrentRequests = 4;

  // Signed view URL cache (API `duration` unit unconfirmed).
  static const Duration viewUrlCacheTtl = Duration(minutes: 5);
}
