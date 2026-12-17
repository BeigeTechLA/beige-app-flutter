import 'package:beige/features/find_my_face/data/models/scan_folder_model.dart';
import 'package:beige/features/find_my_face/domain/entities/scan_folder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ScanFolderModel.listFromResponse', () {
    test('parses workspaces from documented response', () {
      final folders = ScanFolderModel.listFromResponse({
        'success': true,
        'data': {
          'workspaces': [
            {
              'externalId': '5206',
              'folderName': 'corporate_harsh_#5206',
              'fileCount': 25,
              'projectName': 'CORPORATE Shoot - harsh',
            },
          ],
          'pagination': {'page': 1},
        },
      });

      expect(folders, hasLength(1));
      expect(folders.first.externalId, '5206');
      expect(folders.first.folderName, 'corporate_harsh_#5206');
      expect(folders.first.projectName, 'CORPORATE Shoot - harsh');
      expect(folders.first.fileCount, 25);
    });

    test('coerces numeric externalId and drops entries without one', () {
      final folders = ScanFolderModel.listFromResponse({
        'data': {
          'workspaces': [
            {'externalId': 5980, 'folderName': 'wedding_rach_#5980'},
            {'folderName': 'no_id'},
            'garbage',
          ],
        },
      });

      expect(folders.map((f) => f.externalId), ['5980']);
    });

    test('returns empty list when data or workspaces missing', () {
      expect(ScanFolderModel.listFromResponse({'success': true}), isEmpty);
      expect(
        ScanFolderModel.listFromResponse({
          'data': {'workspaces': null},
        }),
        isEmpty,
      );
    });
  });

  group('ScanFolder.displayName', () {
    test('prefers project name', () {
      const f = ScanFolder(
        externalId: '1',
        folderName: 'folder_1',
        projectName: 'Wedding',
      );
      expect(f.displayName, 'Wedding');
    });

    test('falls back to folder name when project blank', () {
      const f = ScanFolder(
        externalId: '1',
        folderName: 'folder_1',
        projectName: '  ',
      );
      expect(f.displayName, 'folder_1');
    });

    test('equality is by externalId', () {
      const a = ScanFolder(externalId: '1', folderName: 'a');
      const b = ScanFolder(externalId: '1', folderName: 'b');
      const c = ScanFolder(externalId: '2', folderName: 'a');
      expect(a, b);
      expect(a == c, isFalse);
    });
  });
}
