import 'package:flutter/material.dart';

import '../../../../app/colors.dart';
import '../../../../app/radii.dart';
import '../../../../app/spacing.dart';
import '../../../../app/text_styles.dart';
import '../../../../shared/widgets/app_button.dart';
import 'sheet_grabber.dart';

/// One-time consent before the first face search.
///
/// Copy is provisional pending product/legal review (retention statement
/// intentionally omitted until confirmed with backend).
class FaceScanConsentSheet extends StatelessWidget {
  const FaceScanConsentSheet({super.key});

  /// Resolves true only when the user taps "Agree & continue".
  static Future<bool> show(BuildContext context) async {
    final agreed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.transparent,
      builder: (_) => const FaceScanConsentSheet(),
    );
    return agreed ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final bodyStyle = AppTextStyles.bodyMedium.copyWith(
      color: AppColors.textSecondary,
    );

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.topSheet,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.base,
            0,
            AppSpacing.base,
            AppSpacing.base,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(child: SheetGrabber()),
              const SizedBox(height: AppSpacing.base),
              const Icon(
                Icons.face_retouching_natural,
                color: AppColors.primary,
              ),
              const SizedBox(height: AppSpacing.md),
              Semantics(
                header: true,
                child: Text(
                  'Before we search',
                  style: AppTextStyles.titleMedium.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'We upload one photo of your face and compare it with the '
                'photos in the folders you choose.',
                style: bodyStyle,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Your photo is used only to find you in those folders.',
                style: bodyStyle,
              ),
              const SizedBox(height: AppSpacing.xxl),
              AppButton(
                label: 'Agree & continue',
                onPressed: () => Navigator.of(context).pop(true),
              ),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: 'Not now',
                variant: AppButtonVariant.text,
                onPressed: () => Navigator.of(context).pop(false),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
