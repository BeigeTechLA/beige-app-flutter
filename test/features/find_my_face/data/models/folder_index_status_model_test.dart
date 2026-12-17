import 'package:beige/features/find_my_face/data/models/folder_index_status_model.dart';
import 'package:beige/features/find_my_face/domain/entities/folder_index_status.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FolderIndexStatusModel.fromJson', () {
    test('parses documented ready response', () {
      final status = FolderIndexStatusModel.fromJson({
        'externalId': '5206',
        'state': 'ready',
        'totalCandidates': 25,
        'readyCandidates': 3,
        'failedCandidates': 0,
        'coverage': 1,
      });

      expect(status.externalId, '5206');
      expect(status.state, IndexState.ready);
      expect(status.totalCandidates, 25);
      expect(status.readyCandidates, 3);
      expect(status.coverage, 1.0);
    });

    test('handles missing numeric fields', () {
      final status = FolderIndexStatusModel.fromJson({'state': 'indexing'});
      expect(status.state, IndexState.preparing);
      expect(status.totalCandidates, 0);
      expect(status.coverage, 0);
    });
  });

  group('FolderIndexStatusModel.parseState', () {
    test('maps in-progress spellings to preparing', () {
      for (final s in ['pending', 'queued', 'indexing', 'PROCESSING']) {
        expect(FolderIndexStatusModel.parseState(s), IndexState.preparing);
      }
    });

    test('maps failure spellings to failed', () {
      expect(FolderIndexStatusModel.parseState('failed'), IndexState.failed);
      expect(FolderIndexStatusModel.parseState('error'), IndexState.failed);
    });

    test('unknown or null → unknown', () {
      expect(FolderIndexStatusModel.parseState(null), IndexState.unknown);
      expect(FolderIndexStatusModel.parseState('weird'), IndexState.unknown);
    });
  });
}
