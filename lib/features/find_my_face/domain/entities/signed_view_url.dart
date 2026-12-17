import 'package:flutter/foundation.dart';

/// Temporary signed URL to display a matched photo.
@immutable
class SignedViewUrl {
  final String url;

  /// Raw `duration` from the API — unit unconfirmed, so callers apply their
  /// own conservative cache TTL (see `FaceScanConfig.viewUrlCacheTtl`).
  final int? duration;

  const SignedViewUrl({required this.url, this.duration});
}
