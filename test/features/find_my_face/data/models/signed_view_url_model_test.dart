import 'package:beige/features/find_my_face/data/models/signed_view_url_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SignedViewUrlModel.fromJson', () {
    test('parses url and duration', () {
      final v = SignedViewUrlModel.fromJson({
        'url': 'https://x',
        'duration': 7,
      });
      expect(v.url, 'https://x');
      expect(v.duration, 7);
    });

    test('duration optional', () {
      final v = SignedViewUrlModel.fromJson({'url': 'https://x'});
      expect(v.duration, isNull);
    });

    test('throws when url missing or empty', () {
      expect(() => SignedViewUrlModel.fromJson({}), throwsFormatException);
      expect(
        () => SignedViewUrlModel.fromJson({'url': ''}),
        throwsFormatException,
      );
    });
  });
}
