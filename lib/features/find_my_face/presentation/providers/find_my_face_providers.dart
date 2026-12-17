import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart' show ImagePicker;
import 'package:share_plus/share_plus.dart';

import '../../../../core/providers/core_providers.dart';
import '../../data/datasources/find_my_face_remote_datasource.dart';
import '../../data/repositories/find_my_face_repository_impl.dart';
import '../../domain/repositories/find_my_face_repository.dart';
import '../../domain/services/query_photo_validator.dart';

final _findMyFaceRemoteDataSourceProvider =
    Provider<FindMyFaceRemoteDataSource>((ref) {
      final dioClient = ref.watch(dioClientProvider);
      return FindMyFaceRemoteDataSource(dioClient);
    });

final findMyFaceRepositoryProvider = Provider<FindMyFaceRepository>((ref) {
  final dataSource = ref.watch(_findMyFaceRemoteDataSourceProvider);
  return FindMyFaceRepositoryImpl(dataSource);
});

final queryPhotoValidatorProvider = Provider<QueryPhotoValidator>(
  (ref) => const QueryPhotoValidator(),
);

final faceImagePickerProvider = Provider<ImagePicker>((ref) => ImagePicker());

/// Opens the OS app-settings page (camera permission recovery).
final openAppSettingsProvider = Provider<Future<bool> Function()>(
  (ref) => Geolocator.openAppSettings,
);

/// Opens the system share sheet for a local file.
final shareFileProvider = Provider<Future<void> Function(String filePath)>(
  (ref) =>
      (filePath) =>
          SharePlus.instance.share(ShareParams(files: [XFile(filePath)])),
);

/// Wall clock used for scan timing (slow / still-processing). Overridden in
/// tests so elapsed time follows fake timers.
final faceScanNowProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);
