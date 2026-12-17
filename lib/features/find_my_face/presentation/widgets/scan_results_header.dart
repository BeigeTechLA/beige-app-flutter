import 'package:flutter/material.dart';

import '../../../../app/spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../domain/entities/scan_folder.dart';
import '../providers/face_scan_state.dart';
import '../utils/face_scan_copy.dart';
import 'find_my_face_notice.dart';
import 'find_my_face_section_title.dart';
import 'folder_progress_row.dart';
import 'scan_summary_row.dart';
import 'upload_progress_row.dart';

/// Everything above the photo grid once a search has started: progress,
/// summary + folder details, recovery actions and face guidance.
class ScanResultsHeader extends StatelessWidget {
  const ScanResultsHeader({
    super.key,
    required this.scan,
    required this.foldersById,
    required this.detailsExpanded,
    required this.onToggleDetails,
    required this.onRetryUpload,
    required this.onRetryFailed,
    required this.onCheckAgain,
    required this.onChangePhoto,
  });

  final FaceScanState scan;
  final Map<String, ScanFolder> foldersById;
  final bool detailsExpanded;
  final VoidCallback onToggleDetails;
  final VoidCallback onRetryUpload;
  final VoidCallback onRetryFailed;
  final ValueChanged<String> onCheckAgain;
  final VoidCallback onChangePhoto;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FindMyFaceSectionTitle('Results'),
        const SizedBox(height: AppSpacing.sm),
        ..._progress(),
        ..._guidance(),
      ],
    );
  }

  List<Widget> _progress() {
    switch (scan.phase) {
      case ScanPhase.idle:
        return const [];
      case ScanPhase.uploading:
        return [UploadProgressRow(progress: scan.uploadProgress)];
      case ScanPhase.uploadError:
        return [
          FindMyFaceNotice(
            icon: Icons.cloud_off_outlined,
            tone: FindMyFaceNoticeTone.warning,
            message: [
              "Couldn't upload your photo.",
              ?scan.uploadErrorMessage,
            ].join(' '),
            actionLabel: 'Try again',
            onAction: onRetryUpload,
          ),
        ];
      case ScanPhase.searching:
      case ScanPhase.done:
      case ScanPhase.cancelled:
        return [
          ScanSummaryRow(
            summary: FaceScanCopy.summary(scan),
            detail: FaceScanCopy.detail(scan),
            busy: scan.phase == ScanPhase.searching,
            expanded: detailsExpanded,
            onToggle: onToggleDetails,
          ),
          if (detailsExpanded)
            for (final id in scan.searchedFolderIds)
              if (scan.folders[id] != null)
                FolderProgressRow(
                  key: ValueKey('progress-$id'),
                  name: foldersById[id]?.displayName ?? id,
                  scan: scan.folders[id]!,
                  onCheckAgain: () => onCheckAgain(id),
                ),
          if (scan.failedFolderIds.isNotEmpty && !scan.isBusy) ...[
            const SizedBox(height: AppSpacing.sm),
            AppButton(
              label: 'Retry failed folders',
              variant: AppButtonVariant.outline,
              icon: const Icon(Icons.refresh, size: 20),
              onPressed: onRetryFailed,
            ),
          ],
        ];
    }
  }

  List<Widget> _guidance() {
    final noFace = scan.noFaceDetected && scan.matches.isEmpty;
    return [
      if (noFace) ...[
        const SizedBox(height: AppSpacing.md),
        FindMyFaceNotice(
          icon: Icons.face_outlined,
          tone: FindMyFaceNoticeTone.warning,
          message:
              "We couldn't find a face in your photo. Use a clear, "
              'front-facing photo.',
          actionLabel: scan.isBusy ? null : 'Change photo',
          onAction: onChangePhoto,
        ),
      ],
      if (scan.multipleFacesDetected) ...[
        const SizedBox(height: AppSpacing.md),
        const FindMyFaceNotice(
          icon: Icons.groups_outlined,
          tone: FindMyFaceNoticeTone.warning,
          message:
              'More than one face detected — results may include other '
              'people. Use a photo with only your face.',
        ),
      ],
      if (scan.isDefinitelyEmpty && !noFace)
        const Padding(
          padding: EdgeInsets.only(top: AppSpacing.xxl),
          child: AppEmptyState(
            icon: Icons.image_search,
            title: 'No photos found',
            description: 'Try another photo or different folders.',
          ),
        ),
      const SizedBox(height: AppSpacing.md),
    ];
  }
}
