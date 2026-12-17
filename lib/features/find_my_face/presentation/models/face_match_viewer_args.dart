import 'package:flutter/foundation.dart';

import '../../domain/entities/face_match.dart';

/// Route `extra` for the Find My Face photo viewer.
@immutable
class FaceMatchViewerArgs {
  final List<FaceMatch> matches;
  final int initialIndex;

  const FaceMatchViewerArgs({
    required this.matches,
    required this.initialIndex,
  });

  static const empty = FaceMatchViewerArgs(matches: [], initialIndex: 0);
}
