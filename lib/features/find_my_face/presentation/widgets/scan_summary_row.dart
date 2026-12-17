import 'package:flutter/material.dart';

import '../../../../app/colors.dart';
import '../../../../app/spacing.dart';
import '../../../../app/text_styles.dart';

/// Results summary ("Searching 2 of 4 folders · 12 photos found") that
/// expands to per-folder details.
class ScanSummaryRow extends StatelessWidget {
  const ScanSummaryRow({
    super.key,
    required this.summary,
    required this.expanded,
    required this.onToggle,
    this.detail,
    this.busy = false,
  });

  final String summary;
  final String? detail;
  final bool expanded;
  final bool busy;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      expanded: expanded,
      liveRegion: true,
      label: [summary, ?detail].join('. '),
      hint: expanded ? 'Hide folder details' : 'Show folder details',
      excludeSemantics: true,
      child: InkWell(
        onTap: onToggle,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSpacing.jumbo),
          child: Row(
            children: [
              if (busy) ...[
                const SizedBox.square(
                  dimension: AppSpacing.base,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      summary,
                      style: AppTextStyles.bodyLargeMedium.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (detail != null)
                      Text(
                        detail!,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              Icon(
                expanded ? Icons.expand_less : Icons.expand_more,
                color: AppColors.white70,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
