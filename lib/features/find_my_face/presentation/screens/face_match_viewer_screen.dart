import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';

import '../../../../app/assets.dart';
import '../../../../app/colors.dart';
import '../../../../app/text_styles.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/top_message.dart';
import '../models/face_match_viewer_args.dart';
import '../providers/face_match_actions_notifier.dart';
import '../providers/face_match_actions_state.dart';
import '../widgets/face_match_viewer_action_bar.dart';
import '../widgets/face_match_viewer_page.dart';

/// Full-screen, swipeable, zoomable viewer for matched photos.
class FaceMatchViewerScreen extends ConsumerStatefulWidget {
  const FaceMatchViewerScreen({super.key, required this.args});

  final FaceMatchViewerArgs args;

  @override
  ConsumerState<FaceMatchViewerScreen> createState() =>
      _FaceMatchViewerScreenState();
}

class _FaceMatchViewerScreenState extends ConsumerState<FaceMatchViewerScreen> {
  late final PageController _controller;
  late int _index;

  @override
  void initState() {
    super.initState();
    final count = widget.args.matches.length;
    _index = count == 0 ? 0 : widget.args.initialIndex.clamp(0, count - 1);
    _controller = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onActionChanged(
    FaceMatchActionsState? previous,
    FaceMatchActionsState next,
  ) {
    if (previous?.status == next.status) return;
    final isDownload = next.action == FaceMatchAction.download;
    if (next.status == FaceMatchActionStatus.succeeded && isDownload) {
      TopMessage.show(
        context,
        'Saved to ${Platform.isIOS ? 'Files' : 'Downloads'}',
        type: TopMessageType.success,
      );
    } else if (next.status == FaceMatchActionStatus.failed) {
      TopMessage.show(
        context,
        isDownload
            ? "Couldn't save this photo. Try again."
            : "Couldn't share this photo. Try again.",
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(faceMatchActionsProvider, _onActionChanged);
    final actions = ref.watch(faceMatchActionsProvider);
    final matches = widget.args.matches;

    return Scaffold(
      backgroundColor: AppColors.black,
      appBar: AppBar(
        backgroundColor: AppColors.black,
        surfaceTintColor: AppColors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () => Navigator.of(context).maybePop(),
          icon: SvgPicture.asset(
            AppAssets.back,
            height: 24,
            colorFilter: const ColorFilter.mode(
              AppColors.white,
              BlendMode.srcIn,
            ),
          ),
        ),
        title: matches.isEmpty
            ? null
            : Semantics(
                liveRegion: true,
                child: Text(
                  '${_index + 1} of ${matches.length}',
                  style: AppTextStyles.titleSmall.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
      ),
      body: matches.isEmpty
          ? const AppEmptyState(
              icon: Icons.image_not_supported_outlined,
              title: 'Photo unavailable',
              description: 'Go back and open it from your results.',
            )
          : PhotoViewGallery.builder(
              pageController: _controller,
              itemCount: matches.length,
              backgroundDecoration: const BoxDecoration(color: AppColors.black),
              onPageChanged: (i) => setState(() => _index = i),
              builder: (context, i) => PhotoViewGalleryPageOptions.customChild(
                child: FaceMatchViewerPage(
                  match: matches[i],
                  semanticIndex: i + 1,
                ),
                minScale: PhotoViewComputedScale.contained,
                maxScale: PhotoViewComputedScale.contained * 4,
                initialScale: PhotoViewComputedScale.contained,
              ),
            ),
      bottomNavigationBar: matches.isEmpty
          ? null
          : FaceMatchViewerActionBar(
              state: actions,
              onShare: () => ref
                  .read(faceMatchActionsProvider.notifier)
                  .share(matches[_index]),
              onDownload: () => ref
                  .read(faceMatchActionsProvider.notifier)
                  .download(matches[_index]),
            ),
    );
  }
}
