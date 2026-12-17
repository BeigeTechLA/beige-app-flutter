import 'package:beige/features/find_my_face/data/models/face_scan_upload_policy_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FaceScanUploadPolicyModel.fromJson', () {
    test('parses documented policy', () {
      final policy = FaceScanUploadPolicyModel.fromJson({
        'url': 'https://storage.googleapis.com/beigestorage1/',
        'fields': {
          'success_action_status': '201',
          'key': 'Website_Shoots_Flow/_face_scan_queries/x.jpg',
          'policy': 'p',
        },
        'filePath': 'Website_Shoots_Flow/_face_scan_queries/x.jpg',
        'scanImagePath': '_face_scan_queries/x.jpg',
      });

      expect(policy.url, 'https://storage.googleapis.com/beigestorage1/');
      expect(policy.fields['success_action_status'], '201');
      expect(policy.fields, hasLength(3));
      expect(policy.scanImagePath, '_face_scan_queries/x.jpg');
    });

    test('stringifies non-string field values', () {
      final policy = FaceScanUploadPolicyModel.fromJson({
        'url': 'u',
        'fields': {'success_action_status': 201},
        'scanImagePath': 's',
      });
      expect(policy.fields['success_action_status'], '201');
    });

    test('throws FormatException when url, fields or path missing', () {
      expect(
        () => FaceScanUploadPolicyModel.fromJson({
          'fields': {'a': 'b'},
          'scanImagePath': 's',
        }),
        throwsFormatException,
      );
      expect(
        () => FaceScanUploadPolicyModel.fromJson({
          'url': 'u',
          'scanImagePath': 's',
        }),
        throwsFormatException,
      );
      expect(
        () => FaceScanUploadPolicyModel.fromJson({
          'url': 'u',
          'fields': {'a': 'b'},
        }),
        throwsFormatException,
      );
    });
  });
}
