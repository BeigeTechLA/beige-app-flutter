import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/colors.dart';
import '../../../../app/radii.dart';
import '../../domain/entities/face_match.dart';
import '../providers/face_match_url_provider.dart';

/// Square thumbnail of a matched photo.
///
/// Fetches a signed thumbnail URL lazily. If the image fails to load (e.g.
/// the signed URL expired), it refetches the URL once; after that it shows
/// a tap-to-retry placeholder.
class FaceMatchTile extends ConsumerStatefulWidget {
  const FaceMatchTile({
    super.key,
    required this.match,
    required this.semanticIndex,
    this.onTap,
  });

  final FaceMatch match;

  /// 1-based position, for screen-reader labels ("Photo 3").
  final int semanticIndex;
  final VoidCallback? onTap;

  @override
  ConsumerState<FaceMatchTile> createState() => _FaceMatchTileState();
}

class _FaceMatchTileState extends ConsumerState<FaceMatchTile> {
  bool _refetched = false;

  FaceMatchUrlKey get _key => (path: widget.match.path, thumbnail: true);

  void _refresh() => ref.invalidate(faceMatchUrlProvider(_key));

  void _onImageError() {
    if (_refetched) return;
    _refetched = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final url = ref.watch(faceMatchUrlProvider(_key));
    final placeholder = Container(color: AppColors.surfaceVariant);
    final retry = InkWell(
      onTap: () {
        _refetched = false;
        _refresh();
      },
      child: Container(
        color: AppColors.surfaceVariant,
        alignment: Alignment.center,
        child: const Icon(Icons.refresh, color: AppColors.white54),
      ),
    );

    final Widget image = url.when(
      skipLoadingOnRefresh: false,
      loading: () => placeholder,
      error: (_, _) => retry,
      data: (value) => CachedNetworkImage(
        imageUrl: value,
        // Signed URLs change; key the cache on the stable path instead.
        cacheKey: 'find_my_face_thumb:${widget.match.path}',
        fit: BoxFit.cover,
        placeholder: (_, _) => placeholder,
        errorWidget: (_, _, _) {
          _onImageError();
          return retry;
        },
      ),
    );

    return Semantics(
      button: widget.onTap != null,
      label: 'Photo ${widget.semanticIndex}',
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: AppRadii.mdAll,
        child: Material(
          color: AppColors.surfaceVariant,
          child: InkWell(
            onTap: widget.onTap,
            child: Ink(child: SizedBox.expand(child: image)),
          ),
        ),
      ),
    );
  }
}
