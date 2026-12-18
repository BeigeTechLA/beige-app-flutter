import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../../../../app/assets.dart';
import '../../../../../../app/colors.dart';
import '../../../../../../app/radii.dart';
import '../../../../../../app/route_names.dart';
import '../../../../../../app/spacing.dart';
import '../../../app/text_styles.dart';
import '../../../app/booking_navigation.dart';
import '../../../core/providers/guest_mode_provider.dart';
import '../../../core/utils/image_url_utils.dart';
import '../../../shared/widgets/login_dialog.dart';
import '../providers/drawer_notifier.dart';
import 'package:beige/shared/widgets/loading.dart';

class DrawerScreen extends ConsumerWidget {
  const DrawerScreen({super.key});

  static const List<_DrawerMenuItemData> _drawerItems = [
    _DrawerMenuItemData(
      label: 'Home',
      route: '/',
      activeIcon: AppAssets.activeHome,
      inactiveIcon: AppAssets.inactiveHome,
    ),
    _DrawerMenuItemData(
      label: 'Book Shoot',
      route: '/book-shoot',
      activeIcon: AppAssets.activeBookShoot,
      inactiveIcon: AppAssets.inactiveBookShoot,
    ),
    _DrawerMenuItemData(
      label: 'My Shoots',
      route: '/my-shoots',
      activeIcon: AppAssets.activeMyShoot,
      inactiveIcon: AppAssets.inactiveMyShoot,
    ),
    _DrawerMenuItemData(
      label: 'Messages',
      route: '/messages',
      activeIcon: AppAssets.activeMessages,
      inactiveIcon: AppAssets.inactiveMessages,
    ),
    _DrawerMenuItemData(
      label: 'Meetings',
      route: '/meetings',
      activeIcon: AppAssets.active_meetings,
      inactiveIcon: AppAssets.inactive_meetings,
    ),
    _DrawerMenuItemData(
      label: 'File Manager',
      route: '/file-manager',
      activeIcon: AppAssets.active_file_manager,
      inactiveIcon: AppAssets.inactive_filemanager,
    ),
    _DrawerMenuItemData(
      label: 'Find My Face',
      route: '/find-my-face',
      activeIcon: AppAssets.activeFindMyFace,
      inactiveIcon: AppAssets.inactiveFindMyFace,
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentRoute = GoRouterState.of(context).uri.path;
    final userAsync = ref.watch(drawerUserProvider);
    final bust = ref.watch(profileImageBustProvider);
    final isGuest = ref.watch(guestModeProvider);

    return Drawer(
      backgroundColor: AppColors.surfaceAbyss,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      SvgPicture.asset(AppAssets.logoDrawer),
                      IconButton(
                        icon: const Icon(Icons.close, color: AppColors.white),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  AppSpacing.verticalXl,
                  InkWell(
                    borderRadius: AppRadii.xxlAll,
                    onTap: () {
                      Navigator.of(context).pop();
                      if (ref.read(guestModeProvider)) {
                        showLoginDialog(context);
                      } else {
                        context.pushNamed(RouteNames.profile);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: AppRadii.xxlAll,
                      ),
                      child: Row(
                        children: [
                          if (isGuest)
                            CircleAvatar(
                              radius: 25,
                              backgroundColor: AppColors.surfaceVariant,
                              child: SvgPicture.asset(AppAssets.userCircle),
                            )
                          else
                            userAsync.when(
                              data: (user) {
                                final image = user['profile_image_url'] ?? '';
                                final avatarUrl = buildImageUrl(
                                  image,
                                  bust: bust,
                                );
                                return CircleAvatar(
                                  radius: 25,
                                  backgroundColor: AppColors.surfaceVariant,
                                  backgroundImage: avatarUrl.isNotEmpty
                                      ? CachedNetworkImageProvider(avatarUrl)
                                      : null,
                                  child: avatarUrl.isEmpty
                                      ? SvgPicture.asset(AppAssets.userCircle)
                                      : null,
                                );
                              },
                              loading: () => const CircleAvatar(
                                radius: 25,
                                backgroundColor: AppColors.surfaceVariant,
                                child: Center(
                                  child: AppCircularLoader(
                                    size: 18,
                                    strokeWidth: 2,
                                  ),
                                ),
                              ),
                              error: (_, _) => CircleAvatar(
                                radius: 25,
                                backgroundColor: AppColors.surfaceVariant,
                                child: SvgPicture.asset(AppAssets.userCircle),
                              ),
                            ),
                          AppSpacing.gapHMd,
                          Expanded(
                            child: isGuest
                                ? Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Guest',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.bodyMediumStrong
                                            .copyWith(
                                          color: AppColors.black,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      Text(
                                        'Tap to login',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.bodySmallMedium
                                            .copyWith(color: AppColors.black),
                                      ),
                                    ],
                                  )
                                : userAsync.when(
                                    data: (user) {
                                      final rawName =
                                          (user['name'] ?? '').toString().trim();
                                      final rawEmail =
                                          (user['email'] ?? '').toString().trim();
                                      final userName =
                                          rawName.isNotEmpty ? rawName : 'No Name';
                                      final userEmail =
                                          rawEmail.isNotEmpty ? rawEmail : 'No Email';
                                      return Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            userName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTextStyles.bodyMediumStrong
                                                .copyWith(
                                              color: AppColors.black,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          Text(
                                            userEmail,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTextStyles.bodySmallMedium
                                                .copyWith(color: AppColors.black),
                                          ),
                                        ],
                                      );
                                    },
                                    loading: () => const AppCircularLoader(
                                      size: 18,
                                      strokeWidth: 2,
                                    ),
                                    error: (_, _) => const SizedBox.shrink(),
                                  ),
                          ),
                          AppSpacing.gapHSm,
                          const Icon(
                            Icons.arrow_forward_ios,
                            size: 16,
                            color: AppColors.black,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(color: AppColors.neutralGrey),
            Expanded(
              child: ListView.separated(
                padding: EdgeInsets.zero,
                itemCount: _drawerItems.length,
                separatorBuilder: (_, _) => const Divider(
                  height: 1,
                  thickness: 0.8,
                  color: AppColors.dividerDark,
                ),
                itemBuilder: (context, index) {
                  final item = _drawerItems[index];
                  final isActive = currentRoute == item.route;
                  return _DrawerItem(
                    label: item.label,
                    activeIcon: item.activeIcon,
                    inactiveIcon: item.inactiveIcon,
                    icon: item.icon,
                    isActive: isActive,
                    onTap: () {
                      Navigator.pop(context);
                      if (ref.read(guestModeProvider) && item.route != '/') {
                        showLoginDialog(context);
                        return;
                      }
                      if (item.route == '/book-shoot') {
                        startNewBooking(context);
                      } else if (item.route == '/meetings') {
                        context.goNamed(RouteNames.meetings);
                      } else if (item.route == '/file-manager') {
                        context.goNamed(RouteNames.fileManager);
                      } else if (item.route == '/find-my-face') {
                        context.goNamed(RouteNames.findMyFace);
                      } else {
                        context.go(item.route);
                      }
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Menu entry: either SVG asset icons or a Material [icon].
class _DrawerMenuItemData {
  final String label;
  final String route;
  final String? activeIcon;
  final String? inactiveIcon;
  final IconData? icon;

  const _DrawerMenuItemData({
    required this.label,
    required this.route,
    this.activeIcon,
    this.inactiveIcon,
    this.icon,
  }) : assert(icon != null || (activeIcon != null && inactiveIcon != null));
}

class _DrawerItem extends StatelessWidget {
  final String label;
  final String? activeIcon;
  final String? inactiveIcon;
  final IconData? icon;
  final bool isActive;
  final VoidCallback onTap;

  const _DrawerItem({
    required this.label,
    required this.activeIcon,
    required this.inactiveIcon,
    required this.icon,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      minLeadingWidth: 32,
      minVerticalPadding: AppSpacing.base,
      leading: SizedBox(
        width: 32,
        height: 32,
        child: Center(
          child: icon != null
              ? Icon(
                  icon,
                  size: 24,
                  color: isActive ? AppColors.white : AppColors.white38,
                )
              : SvgPicture.asset(
                  (isActive ? activeIcon : inactiveIcon)!,
                  width: 24,
                  height: 24,
                  fit: BoxFit.contain,
                ),
        ),
      ),
      title: Text(
        label,
        style: AppTextStyles.bodyLargeMedium.copyWith(
          color: isActive ? AppColors.white : AppColors.white38,
        ),
      ),
      onTap: onTap,
    );
  }
}
