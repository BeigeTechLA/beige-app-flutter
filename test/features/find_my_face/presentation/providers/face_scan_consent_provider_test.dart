import 'package:beige/core/providers/core_providers.dart';
import 'package:beige/features/find_my_face/presentation/providers/face_scan_consent_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<(ProviderContainer, SharedPreferences)> make(
    Map<String, Object> initial,
  ) async {
    SharedPreferences.setMockInitialValues(initial);
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(c.dispose);
    return (c, prefs);
  }

  test('defaults to not consented', () async {
    final (c, _) = await make({});
    expect(c.read(faceScanConsentProvider), isFalse);
  });

  test('accept persists under versioned key', () async {
    final (c, prefs) = await make({});
    await c.read(faceScanConsentProvider.notifier).accept();
    expect(c.read(faceScanConsentProvider), isTrue);
    expect(prefs.getBool(FaceScanConsentNotifier.prefsKey), isTrue);
  });

  test('previous acceptance is remembered; older keys ignored', () async {
    final (c, _) = await make({FaceScanConsentNotifier.prefsKey: true});
    expect(c.read(faceScanConsentProvider), isTrue);

    final (c2, _) = await make({'find_my_face_consent_v0': true});
    expect(c2.read(faceScanConsentProvider), isFalse);
  });
}
