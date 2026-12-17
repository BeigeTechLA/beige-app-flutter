import 'package:beige/features/find_my_face/data/models/face_scan_job_model.dart';
import 'package:beige/features/find_my_face/domain/entities/face_scan_job.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _completedJob({List<Map<String, dynamic>>? matches}) => {
  'jobId': 'job1',
  'externalId': '5206',
  'status': 'completed',
  'result': {
    'externalId': '5206',
    'noFaceDetectedInScanImage': false,
    'matches':
        matches ??
        [
          {
            'path': 'corporate_harsh_#5206/Raw/sample pic.jpg',
            'name': 'sample pic.jpg',
            'score': 0.99996,
            'queryFacesDetected': 1,
          },
        ],
  },
  'errorMessage': null,
};

void main() {
  group('FaceScanJobModel.fromJson', () {
    test('parses completed job with matches', () {
      final job = FaceScanJobModel.fromJson(_completedJob());

      expect(job.jobId, 'job1');
      expect(job.status, FaceScanJobStatus.completed);
      expect(job.isTerminal, isTrue);
      expect(job.result!.matches, hasLength(1));
      final m = job.result!.matches.first;
      expect(m.path, 'corporate_harsh_#5206/Raw/sample pic.jpg');
      expect(m.name, 'sample pic.jpg');
      expect(m.score, closeTo(0.99996, 1e-9));
      expect(m.externalId, '5206');
    });

    test('processing job has null result and is not terminal', () {
      final job = FaceScanJobModel.fromJson({
        'jobId': 'job1',
        'externalId': '5206',
        'status': 'processing',
        'result': null,
      });
      expect(job.status, FaceScanJobStatus.processing);
      expect(job.result, isNull);
      expect(job.isTerminal, isFalse);
    });

    test('failed job keeps errorMessage', () {
      final job = FaceScanJobModel.fromJson({
        'jobId': 'job1',
        'externalId': '5206',
        'status': 'failed',
        'errorMessage': 'Access denied',
      });
      expect(job.status, FaceScanJobStatus.failed);
      expect(job.isTerminal, isTrue);
      expect(job.errorMessage, 'Access denied');
    });

    test('unknown status maps to unknown', () {
      final job = FaceScanJobModel.fromJson({'jobId': 'j', 'status': 'x'});
      expect(job.status, FaceScanJobStatus.unknown);
      expect(job.isTerminal, isFalse);
    });
  });

  group('FaceScanJobModel result parsing', () {
    test('no-face flag parsed', () {
      final json = _completedJob(matches: []);
      (json['result'] as Map)['noFaceDetectedInScanImage'] = true;
      final job = FaceScanJobModel.fromJson(json);
      expect(job.result!.noFaceDetectedInScanImage, isTrue);
      expect(job.result!.matches, isEmpty);
      expect(job.result!.queryFacesDetected, 0);
    });

    test(
      'drops matches without path, derives name, falls back to confidence',
      () {
        final job = FaceScanJobModel.fromJson(
          _completedJob(
            matches: [
              {'name': 'nopath.jpg', 'score': 0.9},
              {'path': 'a/b/c.jpg', 'confidence': 0.8},
            ],
          ),
        );
        final matches = job.result!.matches;
        expect(matches, hasLength(1));
        expect(matches.first.name, 'c.jpg');
        expect(matches.first.score, 0.8);
      },
    );

    test('queryFacesDetected is the max across matches', () {
      final job = FaceScanJobModel.fromJson(
        _completedJob(
          matches: [
            {'path': 'a.jpg', 'score': 0.9, 'queryFacesDetected': 1},
            {'path': 'b.jpg', 'score': 0.9, 'queryFacesDetected': 3},
          ],
        ),
      );
      expect(job.result!.queryFacesDetected, 3);
    });

    test('result externalId falls back to job externalId', () {
      final json = _completedJob();
      (json['result'] as Map).remove('externalId');
      final job = FaceScanJobModel.fromJson(json);
      expect(job.result!.matches.first.externalId, '5206');
    });
  });
}
