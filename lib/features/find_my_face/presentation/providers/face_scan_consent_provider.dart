import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/firebase/analytics_events.dart';
import '../../../../core/firebase/analytics_service.dart';
import '../../../../core/providers/core_providers.dart';

/// One-time biometric consent for Find My Face. The key is versioned so a
/// change to the consent copy can re-prompt everyone.
class FaceScanConsentNotifier extends Notifier<bool> {
  static const String prefsKey = 'find_my_face_consent_v1';

  @override
  bool build() =>
      ref.watch(sharedPreferencesProvider).getBool(prefsKey) ?? false;

  Future<void> accept() async {
    await ref.read(sharedPreferencesProvider).setBool(prefsKey, true);
    AnalyticsService.logEvent(
      AnalyticsEvents.faceScanConsent,
      params: {'accepted': 1},
    );
    if (ref.mounted) state = true;
  }

  /// Not persisted — the sheet is shown again next time.
  void decline() => AnalyticsService.logEvent(
    AnalyticsEvents.faceScanConsent,
    params: {'accepted': 0},
  );
}

final faceScanConsentProvider = NotifierProvider<FaceScanConsentNotifier, bool>(
  FaceScanConsentNotifier.new,
);
