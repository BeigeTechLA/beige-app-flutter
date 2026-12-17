import 'package:flutter/material.dart';

import '../../../../app/colors.dart';
import '../../../../app/text_styles.dart';

/// Small section heading ("Folders", "Your photo", "Results").
class FindMyFaceSectionTitle extends StatelessWidget {
  const FindMyFaceSectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text(
        text,
        style: AppTextStyles.titleSmall.copyWith(color: AppColors.textPrimary),
      ),
    );
  }
}
