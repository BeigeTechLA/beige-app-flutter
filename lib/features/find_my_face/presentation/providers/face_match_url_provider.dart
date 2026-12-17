import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/face_scan_config.dart';
import 'find_my_face_providers.dart';

typedef FaceMatchUrlKey = ({String path, bool thumbnail});

/// Signed view URL for a matched photo.
///
/// Kept alive for [FaceScanConfig.viewUrlCacheTtl] after it resolves, then
/// allowed to dispose; the next listener fetches a fresh URL. If a URL
/// expires while on screen, the tile's image-error handler calls
/// `ref.invalidate(faceMatchUrlProvider(key))` once to refetch.
///
/// Riverpod 3's automatic retry is disabled — the tile owns the one retry.
final faceMatchUrlProvider = FutureProvider.autoDispose
    .family<String, FaceMatchUrlKey>((ref, key) async {
      final repo = ref.watch(findMyFaceRepositoryProvider);
      final cancelToken = CancelToken();
      ref.onDispose(cancelToken.cancel);

      final result = await repo.getViewUrl(
        path: key.path,
        thumbnail: key.thumbnail,
        cancelToken: cancelToken,
      );
      final url = result.fold((error) => throw error, (v) => v.url);

      final link = ref.keepAlive();
      final timer = Timer(FaceScanConfig.viewUrlCacheTtl, link.close);
      ref.onDispose(timer.cancel);
      return url;
    }, retry: (_, _) => null);
