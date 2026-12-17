import 'package:flutter/material.dart';

import '../../../../app/colors.dart';
import '../../../../app/text_styles.dart';

/// Confirms leaving the screen while a search is running.
class StopSearchDialog extends StatelessWidget {
  const StopSearchDialog({super.key});

  /// Resolves true when the user chooses to stop.
  static Future<bool> show(BuildContext context) async {
    final stop = await showDialog<bool>(
      context: context,
      builder: (_) => const StopSearchDialog(),
    );
    return stop ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(
        'Stop searching?',
        style: AppTextStyles.titleMedium.copyWith(color: AppColors.textPrimary),
      ),
      content: Text(
        'Photos found so far will be lost.',
        style: AppTextStyles.bodyMedium.copyWith(
          color: AppColors.textSecondary,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Keep searching'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: TextButton.styleFrom(foregroundColor: AppColors.errorAccent),
          child: const Text('Stop'),
        ),
      ],
    );
  }
}
