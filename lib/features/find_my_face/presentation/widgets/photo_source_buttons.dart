import 'package:flutter/material.dart';

import '../../../../app/spacing.dart';
import '../../../../shared/widgets/app_button.dart';

/// "Take selfie" / "Choose photo". Side by side when there is room;
/// stacked on narrow screens or with large text.
class PhotoSourceButtons extends StatelessWidget {
  const PhotoSourceButtons({
    super.key,
    required this.onTakeSelfie,
    required this.onChoosePhoto,
  });

  static const double _sideBySideMinWidth = 420;

  /// Null disables (no folder chosen yet, or search running).
  final VoidCallback? onTakeSelfie;
  final VoidCallback? onChoosePhoto;

  @override
  Widget build(BuildContext context) {
    final selfie = AppButton(
      label: 'Take selfie',
      icon: const Icon(Icons.photo_camera_outlined, size: 20),
      variant: AppButtonVariant.outline,
      onPressed: onTakeSelfie,
    );
    final choose = AppButton(
      label: 'Choose photo',
      icon: const Icon(Icons.photo_library_outlined, size: 20),
      variant: AppButtonVariant.outline,
      onPressed: onChoosePhoto,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(1);
        final sideBySide =
            constraints.maxWidth >= _sideBySideMinWidth && textScale <= 1.3;
        if (!sideBySide) {
          return Column(
            children: [
              selfie,
              const SizedBox(height: AppSpacing.sm),
              choose,
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: selfie),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: choose),
          ],
        );
      },
    );
  }
}
