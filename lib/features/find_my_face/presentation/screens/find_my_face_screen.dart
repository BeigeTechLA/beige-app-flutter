import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../app/colors.dart';
import '../../../../app/route_names.dart';
import '../../../../app/spacing.dart';
import '../../../../app/text_styles.dart';
import '../../../../shared/layouts/app_scaffold.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_main_toolbar.dart';
import '../../../../shared/widgets/top_message.dart';
import '../models/face_match_viewer_args.dart';
import '../providers/face_scan_consent_provider.dart';
import '../providers/face_scan_notifier.dart';
import '../providers/find_my_face_providers.dart';
import '../providers/scan_folders_notifier.dart';
import '../widgets/camera_denied_notice.dart';
import '../widgets/face_match_tile.dart';
import '../widgets/face_scan_consent_sheet.dart';
import '../widgets/find_my_face_intro.dart';
import '../widgets/find_my_face_notice.dart';
import '../widgets/find_my_face_section_title.dart';
import '../widgets/folder_picker_sheet.dart';
import '../widgets/folder_select_field.dart';
import '../widgets/photo_issue_message.dart';
import '../widgets/photo_preview_card.dart';
import '../widgets/photo_source_buttons.dart';
import '../widgets/scan_results_header.dart';
import '../widgets/selected_folder_chips.dart';
import '../widgets/stop_search_dialog.dart';

/// Find My Face: choose folders → add photo → preview → "Find my photos".
class FindMyFaceScreen extends ConsumerStatefulWidget {
  const FindMyFaceScreen({super.key});

  @override
  ConsumerState<FindMyFaceScreen> createState() => _FindMyFaceScreenState();
}

class _FindMyFaceScreenState extends ConsumerState<FindMyFaceScreen> {
  static const double _twoColumnMaxWidth = 400;

  late final AppLifecycleListener _lifecycle;
  bool _cameraDenied = false;
  bool _detailsExpanded = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onPause: () => _scan.pause(),
      onResume: () => _scan.resume(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  FaceScanNotifier get _scan => ref.read(faceScanProvider.notifier);

  Future<void> _pickPhoto(ImageSource source) async {
    final picker = ref.read(faceImagePickerProvider);
    try {
      final picked = await picker.pickImage(
        source: source,
        preferredCameraDevice: CameraDevice.front,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (!mounted) return;
      setState(() => _cameraDenied = false);
      if (picked == null) return;
      await _scan.setPhoto(
        File(picked.path),
        source: source == ImageSource.camera ? 'camera' : 'gallery',
      );
    } on PlatformException catch (e) {
      if (!mounted) return;
      if (source == ImageSource.camera && e.code == 'camera_access_denied') {
        setState(() => _cameraDenied = true);
        return;
      }
      TopMessage.show(context, "Couldn't open your photos. Try again.");
    }
  }

  Future<void> _findPhotos() async {
    if (!ref.read(faceScanConsentProvider)) {
      final agreed = await FaceScanConsentSheet.show(context);
      if (!mounted) return;
      if (!agreed) {
        ref.read(faceScanConsentProvider.notifier).decline();
        return;
      }
      await ref.read(faceScanConsentProvider.notifier).accept();
      if (!mounted) return;
    }
    setState(() => _detailsExpanded = false);
    await _scan.startSearch(ref.read(scanFoldersProvider).selectedIds);
  }

  Future<void> _onPopBlocked() async {
    final stop = await StopSearchDialog.show(context);
    if (!stop || !mounted) return;
    _scan.cancel();
    final navigator = Navigator.of(context);
    if (navigator.canPop()) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final folders = ref.watch(scanFoldersProvider);
    final scan = ref.watch(faceScanProvider);

    final locked = scan.isBusy;
    final hasFolders = folders.selectedIds.isNotEmpty;
    final photo = scan.photo;
    final canPick = hasFolders && !locked;
    final openPicker = locked ? null : () => FolderPickerSheet.show(context);
    final columns = MediaQuery.sizeOf(context).width < _twoColumnMaxWidth
        ? 2
        : 3;

    return PopScope(
      canPop: !locked,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onPopBlocked();
      },
      child: AppScaffold(
        backgroundColor: AppColors.background,
        useSafeArea: false,
        body: Column(
          children: [
            SafeArea(
              bottom: false,
              child: AppMainToolbar(
                title: 'Find My Face',
                menuEnabled: !locked,
              ),
            ),
            Expanded(
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenH,
                      AppSpacing.sm,
                      AppSpacing.screenH,
                      0,
                    ),
                    sliver: SliverList.list(
                      children: [
                        const FindMyFaceIntro(),
                        const SizedBox(height: AppSpacing.xxl),
                        const FindMyFaceSectionTitle('Folders'),
                        const SizedBox(height: AppSpacing.sm),
                        FolderSelectField(
                          selectedCount: folders.selectedIds.length,
                          onTap: openPicker,
                        ),
                        if (hasFolders) ...[
                          const SizedBox(height: AppSpacing.sm),
                          SelectedFolderChips(
                            folders: folders.selectedFolders,
                            onRemove: locked
                                ? null
                                : (f) => ref
                                      .read(scanFoldersProvider.notifier)
                                      .remove(f.externalId),
                            onShowAll: openPicker,
                          ),
                        ] else ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Choose at least one folder.',
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.xxl),
                        const FindMyFaceSectionTitle('Your photo'),
                        const SizedBox(height: AppSpacing.sm),
                        if (photo == null)
                          PhotoSourceButtons(
                            onTakeSelfie: canPick
                                ? () => _pickPhoto(ImageSource.camera)
                                : null,
                            onChoosePhoto: canPick
                                ? () => _pickPhoto(ImageSource.gallery)
                                : null,
                          )
                        else
                          PhotoPreviewCard(
                            file: photo.file,
                            onChangePhoto: locked
                                ? null
                                : () => _scan.clearPhoto(),
                          ),
                        if (scan.photoIssue != null) ...[
                          const SizedBox(height: AppSpacing.sm),
                          PhotoIssueMessage(issue: scan.photoIssue!),
                        ],
                        if (_cameraDenied && photo == null) ...[
                          const SizedBox(height: AppSpacing.sm),
                          CameraDeniedNotice(
                            onChoosePhoto: () =>
                                _pickPhoto(ImageSource.gallery),
                            onOpenSettings: () =>
                                ref.read(openAppSettingsProvider)(),
                          ),
                        ],
                        if (photo != null) ...[
                          const SizedBox(height: AppSpacing.base),
                          if (locked)
                            AppButton(
                              label: 'Cancel search',
                              variant: AppButtonVariant.outline,
                              onPressed: () => _scan.cancel(),
                            )
                          else
                            AppButton(
                              label: 'Find my photos',
                              icon: const Icon(Icons.search, size: 20),
                              onPressed: hasFolders ? _findPhotos : null,
                            ),
                        ],
                        if (scan.isStaleFor(folders.selectedIds)) ...[
                          const SizedBox(height: AppSpacing.base),
                          FindMyFaceNotice(
                            icon: Icons.info_outline,
                            message:
                                'Selection changed. These results are from your '
                                'previous search.',
                            actionLabel: 'Search again',
                            onAction: hasFolders && photo != null
                                ? _findPhotos
                                : null,
                          ),
                        ],
                        if (scan.hasSearched) ...[
                          const SizedBox(height: AppSpacing.xxl),
                          ScanResultsHeader(
                            scan: scan,
                            foldersById: {
                              for (final f in folders.folders) f.externalId: f,
                            },
                            detailsExpanded: _detailsExpanded,
                            onToggleDetails: () => setState(
                              () => _detailsExpanded = !_detailsExpanded,
                            ),
                            onRetryUpload: _findPhotos,
                            onRetryFailed: () => _scan.retryFailed(),
                            onCheckAgain: (id) => _scan.checkAgain(id),
                            onChangePhoto: () => _scan.clearPhoto(),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (scan.matches.isNotEmpty)
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.screenH,
                      ),
                      sliver: SliverGrid.builder(
                        key: const PageStorageKey('find_my_face_grid'),
                        itemCount: scan.matches.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: columns,
                          mainAxisSpacing: AppSpacing.sm,
                          crossAxisSpacing: AppSpacing.sm,
                        ),
                        itemBuilder: (context, index) {
                          final match = scan.matches[index];
                          return FaceMatchTile(
                            key: ValueKey(match.path),
                            match: match,
                            semanticIndex: index + 1,
                            onTap: () => context.pushNamed(
                              RouteNames.findMyFacePhoto,
                              extra: FaceMatchViewerArgs(
                                matches: scan.matches,
                                initialIndex: index,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  const SliverToBoxAdapter(
                    child: SafeArea(
                      top: false,
                      child: SizedBox(height: AppSpacing.xxxl),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
