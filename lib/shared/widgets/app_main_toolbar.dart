import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';

import '../../app/assets.dart';
import '../../app/colors.dart';
import '../../app/spacing.dart';
import '../../app/text_styles.dart';

/// Shared top toolbar for primary shell screens (Meetings, Messages, etc.).
/// Drawer menu icon on the left, centered title, optional 48dp trailing slot.
class AppMainToolbar extends StatelessWidget {
  static const double _navigationTargetSize = 48;
  static const double _menuIconSize = 26;

  final String title;

  /// Optional trailing widget rendered in the right-hand 48dp slot.
  /// When null, an empty 48dp square keeps the title visually centered.
  final Widget? trailing;

  /// When false the menu button is disabled (e.g. while a blocking task runs).
  final bool menuEnabled;

  const AppMainToolbar({
    super.key,
    required this.title,
    this.trailing,
    this.menuEnabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.base,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: [
          Builder(
            builder: (ctx) => IconButton(
              tooltip: 'Open menu',
              onPressed: menuEnabled ? Scaffold.of(ctx).openDrawer : null,
              constraints: const BoxConstraints.tightFor(
                width: _navigationTargetSize,
                height: _navigationTargetSize,
              ),
              padding: EdgeInsets.zero,
              icon: SvgPicture.asset(
                AppAssets.menu,
                width: _menuIconSize,
                height: _menuIconSize,
                colorFilter: ColorFilter.mode(
                  menuEnabled ? AppColors.textPrimary : AppColors.white38,
                  BlendMode.srcIn,
                ),
              ),
            ),
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.titleSmall.copyWith(color: AppColors.white),
            ),
          ),
          SizedBox.square(
            dimension: _navigationTargetSize,
            child: trailing == null ? null : Center(child: trailing),
          ),
        ],
      ),
    );
  }
}
