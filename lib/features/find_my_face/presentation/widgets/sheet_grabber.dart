import 'package:flutter/material.dart';

import '../../../../app/colors.dart';
import '../../../../app/radii.dart';
import '../../../../app/spacing.dart';

/// Drag handle shown at the top of bottom sheets.
class SheetGrabber extends StatelessWidget {
  const SheetGrabber({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Container(
        width: AppSpacing.massive,
        height: AppSpacing.xxs,
        decoration: BoxDecoration(
          color: AppColors.white30,
          borderRadius: AppRadii.pillAll,
        ),
      ),
    );
  }
}
