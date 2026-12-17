import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/colors.dart';
import '../../../../app/text_styles.dart';
import '../../domain/entities/face_match.dart';
import '../providers/face_match_url_provider.dart';

/// Full-size matched photo (zoom is applied by the surrounding gallery).
class FaceMatchViewerPage extends ConsumerWidget {
  const FaceMatchViewerPage({
    super.key,
    required this.match,
    required this.semanticIndex,
  });

  final FaceMatch match;
  final int semanticIndex;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (path: match.path, thumbnail: false);
    final url = ref.watch(faceMatchUrlProvider(key));
    const spinner = Center(
      child: CircularProgressIndicator(color: AppColors.primary),
    );
    final retry = Center(
      child: TextButton.icon(
        onPressed: () => ref.invalidate(faceMatchUrlProvider(key)),
        icon: const Icon(Icons.refresh),
        label: Text(
          "Couldn't load photo · Retry",
          style: AppTextStyles.bodyMedium.copyWith(color: AppColors.white70),
        ),
      ),
    );

    return Semantics(
      image: true,
      label: 'Photo $semanticIndex',
      child: url.when(
        loading: () => spinner,
        error: (_, _) => retry,
        data: (value) => CachedNetworkImage(
          imageUrl: value,
          cacheKey: 'find_my_face_full:${match.path}',
          fit: BoxFit.contain,
          placeholder: (_, _) => spinner,
          errorWidget: (_, _, _) => retry,
        ),
      ),
    );
  }
}
