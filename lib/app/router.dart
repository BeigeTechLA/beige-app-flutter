import '../core/providers/account_status_provider.dart';
import '../core/notifications/push_notification_service.dart';
import '../features/account_deletion/presentation/deletion_provider.dart';
import '../features/account_deletion/presentation/account_recovery_screens.dart';
import '../core/providers/account_status_provider.dart';
import '../features/account_deletion/presentation/deletion_provider.dart';
import '../features/account_deletion/presentation/account_recovery_screens.dart';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/svg.dart';
import 'package:go_router/go_router.dart';
import 'booking_navigation.dart';
import 'material_go_route.dart';

import '../features/app_drawer/screen/drawer_screen.dart';
import '../features/messages/presentation/routes/messages_args.dart';
import '../features/messages/presentation/screens/chat_details_screen.dart';
import '../features/messages/presentation/screens/chat_thread_screen.dart';
import '../features/messages/presentation/screens/messages_screen.dart';
import '../features/shoot/presentation/screens/cancel_shoot_screen.dart';
import '../features/shoot/presentation/screens/manage_shoot_screen.dart';
import '../features/shoot/presentation/screens/my_shoots_screen.dart';
import '../features/shoot/presentation/screens/shoot_edit_review_screen.dart';
import '../features/shoot/presentation/screens/shoot_summary_screen.dart';
import '../features/shoot/presentation/screens/shoot_type_selection_screen.dart';
import '../features/shoot/presentation/screens/shoot_update_success_screen.dart';
import '../features/booking/presentation/screens/commas_checkout_screen.dart';
import '../features/booking/presentation/screens/content_type_screen.dart';
import '../features/booking/presentation/screens/content_type_v2_screen.dart';
import '../features/booking/presentation/screens/shoot_type_v2_screen.dart';
import '../features/booking/presentation/screens/when_where_screen.dart';
import '../features/booking/presentation/screens/creative_brief_screen.dart';
import '../features/booking/presentation/screens/partner_preference_screen.dart';
import '../features/booking/presentation/screens/creative_team_screen.dart';
import '../features/booking/presentation/screens/editing_screen.dart';
import '../features/booking/presentation/screens/partner_selection_screen.dart';
import '../features/booking/presentation/screens/add_ons_screen.dart';
import '../features/booking/presentation/screens/review_confirm_v2_screen.dart';
import '../features/booking/domain/entities/booking_flow_enums.dart';
import '../features/file_manager/presentation/routes/file_manager_routes.dart';
import '../features/file_manager/presentation/screens/file_manager_screen.dart';
import '../features/meetings/presentation/screens/create_meeting_screen.dart';
import '../features/meetings/presentation/screens/edit_meeting_screen.dart';
import '../features/meetings/presentation/screens/meeting_scheduled_screen.dart';
import '../features/meetings/presentation/screens/meetings_screen.dart';
import '../features/booking/presentation/screens/crew_selection_screen.dart';
import '../features/booking/presentation/screens/crew_size_matching_screen.dart';
import '../features/booking/presentation/screens/payment_method_screen.dart';
import '../features/booking/presentation/screens/payment_success_screen.dart';
import '../features/booking/presentation/screens/payment_failed_screen.dart';
import '../features/booking/presentation/screens/shoot_date_time_screen.dart';
import '../features/booking/presentation/screens/shoot_details_screen.dart';
import '../features/booking/presentation/screens/shoot_review_screen.dart';
import '../features/booking/presentation/screens/shoot_type_screen.dart';
import '../features/home/presentation/screens/change_location_screen.dart';
import '../features/home/presentation/screens/creative_profile_screen.dart';
import '../features/home/presentation/screens/find_creative_screen.dart';
import '../features/home/presentation/screens/home_screen.dart';
import '../features/home/presentation/screens/recommended_creative_detail_screen.dart';
import '../features/profile/presentation/screens/delete_account_otp_screen.dart';
import '../features/profile/presentation/screens/delete_account_screen.dart';
import '../features/profile/presentation/screens/delete_account_success_screen.dart';
import '../features/profile/presentation/screens/app_preferences_screen.dart';
import '../features/profile/presentation/screens/notification_settings_screen.dart';
import '../core/notifications/presentation/routes/notification_routes.dart';
import '../features/profile/presentation/screens/change_password_screen.dart';
import '../features/profile/presentation/screens/crop_image_screen.dart';
import '../features/profile/presentation/screens/edit_profile_screen.dart';
import '../features/profile/presentation/screens/favorites_screen.dart';
import '../features/profile/presentation/screens/profile_new_password_screen.dart';
import '../features/profile/presentation/screens/profile_otp_screen.dart';
import '../features/profile/presentation/screens/profile_screen.dart';
import '../features/profile/presentation/screens/shoot_history_screen.dart';
import '../features/onboarding/presentation/screens/onboarding_screen.dart';
import '../features/splash/presentation/screens/splash_screen.dart';
import '../features/auth/presentation/screens/forgot_password_otp_screen.dart';
import '../features/auth/presentation/screens/forgot_password_screen.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../features/auth/presentation/screens/password_reset_success_screen.dart';
import '../features/auth/presentation/screens/reset_password_screen.dart';
import '../features/auth/presentation/screens/sign_up_screen.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import '../core/connectivity/connectivity_providers.dart';
import '../core/connectivity/connectivity_status.dart';
import '../core/providers/auth_state_provider.dart';
import '../core/providers/guest_mode_provider.dart';
import '../core/restoration/draft_store.dart';
import '../core/restoration/restoration_providers.dart';
import '../shared/widgets/login_dialog.dart';
import '../shared/widgets/scale_clamped_text.dart';
import 'assets.dart';
import 'colors.dart';
import 'navigator_key.dart';
import 'route_names.dart';
import 'text_styles.dart';

/// Routes that do not require authentication.
const _publicRoutes = {
  '/splash',
  '/onboarding',
  '/login',
  '/signup',
  '/crop-image',
  '/signup-crop-image',
  '/forgot-password',
  '/forgot-otp',
  '/reset-password',
  '/password-success',
};

/// Routes a guest user may visit. Anything outside this set redirects to '/'.
/// Public auth routes are included so guest can tap "Ok" in [showLoginDialog].
const _guestAllowedRoutes = {
  '/',
  '/splash',
  '/onboarding',
  '/login',
  '/signup',
  '/crop-image',
  '/signup-crop-image',
  '/forgot-password',
  '/forgot-otp',
  '/reset-password',
  '/password-success',
};

/// GoRouter provider — uses [authStateProvider] and [connectivityStatusProvider]
/// for redirect logic.
final routerProvider = Provider<GoRouter>((ref) {
  final authNotifier = ValueNotifier<bool>(ref.read(authStateProvider));
  final accountNotifier = ValueNotifier<AccountStatus>(
    ref.read(accountStatusProvider),
  );
  ref.listen(accountStatusProvider, (_, next) => accountNotifier.value = next);
  final guestNotifier = ValueNotifier<bool>(ref.read(guestModeProvider));
  final connNotifier = ValueNotifier<ConnectivityStatus>(
    ref.read(connectivityStatusProvider),
  );

  ref.listen(authStateProvider, (_, next) {
    authNotifier.value = next;
  });

  ref.listen(guestModeProvider, (_, next) {
    guestNotifier.value = next;
  });

  ref.listen(connectivityStatusProvider, (_, next) {
    connNotifier.value = next;
  });

  final refreshListenable = Listenable.merge([
    authNotifier,
    accountNotifier,
    guestNotifier,
    connNotifier,
  ]);

  // Set of routes the user has already visited while online during this
  // session. While offline, navigation is allowed only to these (plus public
  // routes) so the user can still back-pop through already-loaded screens
  // but cannot push forward into routes that would need a network fetch.
  final visitedOnlineLocations = <String>{};

  // `newBooking` tokens whose fresh draft has already been written.
  final consumedNewBookingTokens = <String>{};
  String? lastOnlineLocation;

  final restorationService = ref.read(routeRestorationServiceProvider);
  final draftStore = ref.read(draftStoreProvider);

  /// Reads route extra, falls back to [DraftStore.readBookingDraft], and
  /// captures the live extra back into the draft for future cold-start
  /// restores.
  BookingDraft bookingDraftFor(GoRouterState state, String routeName) {
    final extra = state.extra as Map<String, dynamic>?;
    final previous = draftStore.readBookingDraft() ?? const BookingDraft();
    if (extra != null) {
      final fresh = BookingDraft.fromRouteExtra(
        extra,
        currentRoute: routeName,
      ).mergeOver(previous);
      // ignore: discarded_futures
      draftStore.writeBookingDraft(fresh);
      return fresh;
    }
    final hydrated = previous;
    if (hydrated.currentRoute != routeName) {
      // copyWith preserves the v2 fields (contentType, scheduleMode,
      // matchingMethod, edits, roleCounts, …) that a manual field-by-field
      // rebuild would silently drop on cold-start route changes.
      // ignore: discarded_futures
      draftStore.writeBookingDraft(hydrated.copyWith(currentRoute: routeName));
    }
    return hydrated;
  }

  late final GoRouter router;

  void persistOnChange() {
    final matches = router.routerDelegate.currentConfiguration;
    if (matches.isEmpty) return;
    final fullPath = matches.fullPath.isNotEmpty
        ? matches.fullPath
        : matches.uri.path;
    // ignore: discarded_futures
    restorationService.persist(
      matchedLocation: fullPath,
      queryParameters: matches.uri.queryParameters,
      pathParameters: matches.pathParameters,
    );
  }

  ref.onDispose(() {
    router.routerDelegate.removeListener(persistOnChange);
    authNotifier.dispose();
    accountNotifier.dispose();
    guestNotifier.dispose();
    connNotifier.dispose();
  });

  router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/splash',
    observers: [
      FirebaseAnalyticsObserver(
        analytics: FirebaseAnalytics.instance,
        nameExtractor: (settings) => settings.name ?? 'unknown',
      ),
    ],
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final isLoggedIn = authNotifier.value;
      final isGuest = guestNotifier.value;
      final connectivity = connNotifier.value;
      final location = state.matchedLocation;

      final isPublicRoute = _publicRoutes.contains(location);

      final accountRedirect = accountStatusRedirect(
        authenticated: isLoggedIn,
        status: accountNotifier.value,
        location: location,
        cancellationComplete: ref.read(deletionProvider).cancelled,
        confirmedReceipt: ref.read(deletionReceiptProvider) != null,
      );
      if (accountRedirect != null) return accountRedirect;
      // A just-confirmed receipt is public after automatic session cleanup.
      if (location == '/delete-account-success') return null;
      if (isLoggedIn && accountNotifier.value != AccountStatus.active) {
        return null;
      }

      // Auth gate first — runs regardless of connectivity.
      if (isLoggedIn && isPublicRoute) {
        return '/';
      }
      if (!isLoggedIn && !isGuest && !isPublicRoute) {
        return '/login';
      }
      // Guest can only access the home shell + public auth routes.
      if (!isLoggedIn && isGuest && !_guestAllowedRoutes.contains(location)) {
        return '/';
      }

      // Offline gate — allow public routes + any route already visited while
      // online (so back-nav still works). Block forward pushes into routes
      // that have never loaded successfully this session. Unknown status
      // (first frame) is treated as online so cold-start does not deadlock.
      if (connectivity == ConnectivityStatus.offline &&
          !isPublicRoute &&
          !visitedOnlineLocations.contains(location)) {
        return lastOnlineLocation;
      }

      if (connectivity != ConnectivityStatus.offline) {
        visitedOnlineLocations.add(location);
        lastOnlineLocation = location;
      }

      return null;
    },
    routes: [
      // ── Auth & Onboarding (outside shell) ──────────────────────────
      MaterialGoRoute(
        path: '/splash',
        name: RouteNames.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      MaterialGoRoute(
        path: '/onboarding',
        name: RouteNames.onboarding,
        builder: (context, state) => const OnboardingScreen(),
      ),
      MaterialGoRoute(
        path: '/login',
        name: RouteNames.login,
        pageBuilder: (context, state) => CustomTransitionPage<void>(
          key: state.pageKey,
          child: const LoginScreen(),
          transitionDuration: const Duration(milliseconds: 380),
          reverseTransitionDuration: const Duration(milliseconds: 380),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return AnimatedBuilder(
              animation: animation,
              child: child,
              builder: (context, inner) {
                final status = animation.status;
                final isExiting =
                    status == AnimationStatus.reverse ||
                    status == AnimationStatus.dismissed;
                final curved = Curves.easeInOutCubic.transform(
                  animation.value.clamp(0.0, 1.0),
                );
                final dy = isExiting ? -(1 - curved) : (1 - curved);
                return FractionalTranslation(
                  translation: Offset(0, dy),
                  child: Opacity(opacity: curved, child: inner),
                );
              },
            );
          },
        ),
      ),
      MaterialGoRoute(
        path: '/signup',
        name: RouteNames.signup,
        builder: (context, state) => const SignUpScreen(),
      ),
      MaterialGoRoute(
        path: '/forgot-password',
        name: RouteNames.forgotPassword,
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      MaterialGoRoute(
        path: '/forgot-otp',
        name: RouteNames.forgotOtp,
        builder: (context, state) {
          final email = state.extra as String? ?? '';
          return ForgotPasswordOtpScreen(email: email);
        },
      ),
      MaterialGoRoute(
        path: '/reset-password',
        name: RouteNames.resetPassword,
        builder: (context, state) {
          final data = state.extra as Map<String, String>? ?? {};
          return ResetPasswordScreen(
            email: data['email'] ?? '',
            otp: data['otp'] ?? '',
          );
        },
      ),
      MaterialGoRoute(
        path: '/password-success',
        name: RouteNames.passwordSuccess,
        builder: (context, state) => const PasswordResetSuccessScreen(),
      ),

      // ── Main Shell (bottom nav with IndexedStack) ──────────────────
      StatefulShellRoute.indexedStack(
        pageBuilder: (context, state, navigationShell) {
          return CustomTransitionPage<void>(
            key: state.pageKey,
            child: _MainShell(navigationShell: navigationShell),
            transitionDuration: const Duration(milliseconds: 380),
            reverseTransitionDuration: const Duration(milliseconds: 380),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: const Offset(0.0, 1.0),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeInOutCubic,
                          ),
                        ),
                    child: child,
                  );
                },
          );
        },
        branches: [
          // Tab 0: Home
          StatefulShellBranch(
            routes: [
              MaterialGoRoute(
                path: '/',
                name: RouteNames.home,
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          // Tab 1: Book Shoot
          StatefulShellBranch(
            routes: [
              MaterialGoRoute(
                path: '/book-shoot',
                name: RouteNames.bookShoot,
                // Book tab now enters the v2 flow (Milestone C flip). Draft
                // values enable cold-start resume of an in-progress booking.
                builder: (context, state) {
                  final extra = state.extra as Map<String, dynamic>?;
                  final newBooking = extra?['newBooking'] as String?;
                  if (newBooking != null) {
                    // A new booking starts from a fresh draft holding only the
                    // optional prefill (e.g. "Book Again" from a completed
                    // shoot), so stale fields from an earlier booking never
                    // leak in. Written once per token — builders can re-run.
                    final prefill = BookingDraft(
                      currentRoute: '/book-shoot',
                      contentType: extra?['contentType'] as String?,
                      shootTypeName: extra?['shootTypeName'] as String?,
                    );
                    if (consumedNewBookingTokens.add(newBooking)) {
                      // ignore: discarded_futures
                      draftStore.writeBookingDraft(prefill);
                    }
                    return ContentTypeV2Screen(
                      key: ValueKey(newBooking),
                      contentType: prefill.contentType,
                      isTabRoot: true,
                    );
                  }
                  final draft = bookingDraftFor(state, '/book-shoot');
                  return ContentTypeV2Screen(
                    bookingId: draft.bookingId,
                    contentType: draft.contentType,
                    isTabRoot: true,
                  );
                },
              ),
            ],
          ),
          // Tab 2: My Shoots
          StatefulShellBranch(
            routes: [
              MaterialGoRoute(
                path: '/my-shoots',
                name: RouteNames.myShoots,
                builder: (context, state) => const MyShootsScreen(),
              ),
            ],
          ),
          // Tab 3: Messages
          StatefulShellBranch(
            routes: [
              MaterialGoRoute(
                path: '/messages',
                name: RouteNames.messages,
                builder: (context, state) => const MessagesScreen(),
              ),
            ],
          ),

          /*  // Tab 4: File Manager
          StatefulShellBranch(
            routes: [
              MaterialGoRoute(
                path: '/file-manager',
                name: RouteNames.fileManager,
                builder: (context, state) =>
                const FileManagerScreen(),
              ),
            ],
          ),
          // Tab 5: Meetings
          StatefulShellBranch(
            routes: [
              MaterialGoRoute(
                path: '/meetings',
                name: RouteNames.meetings,
                builder: (context, state) =>
                const MeetingsScreen(),
              ),
            ],
          ),*/
        ],
      ),

      // ── Home Sub-Screens (pushed on top, no bottom nav) ────────────
      MaterialGoRoute(
        path: '/view-profile/:id',
        name: RouteNames.viewProfile,
        builder: (context, state) {
          final id = int.parse(state.pathParameters['id']!);
          return CreativeProfileScreen(id: id);
        },
      ),
      MaterialGoRoute(
        path: '/recommended/:id',
        name: RouteNames.recommendedDetails,
        builder: (context, state) {
          final id = int.parse(state.pathParameters['id']!);
          final bookingId = int.parse(
            state.uri.queryParameters['bookingId'] ?? '0',
          );
          return RecommendedCreativeDetailScreen(id: id, bookingId: bookingId);
        },
      ),
      MaterialGoRoute(
        path: '/change-location',
        name: RouteNames.changeLocation,
        builder: (context, state) => const ChangeLocationScreen(),
      ),
      MaterialGoRoute(
        path: '/finding-perfect',
        name: RouteNames.findingPerfect,
        builder: (context, state) {
          final draft = bookingDraftFor(state, '/finding-perfect');
          return FindCreativeScreen(
            bookingId: draft.bookingId ?? 0,
            ShootTypeId: draft.shootTypeId ?? 0,
            contentTypeId: draft.contentTypeId ?? 0,
          );
        },
      ),
      MaterialGoRoute(
        path: '/payment-method/:bookingId',
        name: RouteNames.paymentMethod,
        builder: (context, state) {
          final bookingId = int.parse(state.pathParameters['bookingId']!);
          return PaymentMethodScreen(bookingId: bookingId);
        },
      ),

      // ── New Booking Flow ───────────────────────────────────────────
      MaterialGoRoute(
        path: '/content-type',
        name: RouteNames.contentType,
        builder: (context, state) {
          final draft = bookingDraftFor(state, '/content-type');
          return ContentTypeScreen(fromHome: true, value: draft.value);
        },
      ),

      // ── Book-a-Shoot v2 flow (redesign) ──────────────────────────────
      // New screens live alongside the v1 routes above; the Book tab keeps
      // pointing at v1 until the v2 flow is fully wired (Milestone C).
      MaterialGoRoute(
        path: '/content-type-v2',
        name: RouteNames.contentTypeV2,
        builder: (context, state) {
          final draft = bookingDraftFor(state, '/content-type-v2');
          return ContentTypeV2Screen(
            bookingId: draft.bookingId,
            contentType: draft.contentType,
          );
        },
      ),
      MaterialGoRoute(
        path: '/shoot-type-v2',
        name: RouteNames.shootTypeV2,
        builder: (context, state) {
          final draft = bookingDraftFor(state, '/shoot-type-v2');
          return ShootTypeV2Screen(
            bookingId: draft.bookingId ?? 0,
            contentType: draft.contentType,
            initialShootTypeName: draft.shootTypeName,
          );
        },
      ),
      MaterialGoRoute(
        path: '/when-where',
        name: RouteNames.whenWhere,
        builder: (context, state) {
          final draft = bookingDraftFor(state, '/when-where');
          return WhenWhereScreen(
            bookingId: draft.bookingId ?? 0,
            contentType: draft.contentType,
            shootTypeName: draft.shootTypeName,
          );
        },
      ),
      MaterialGoRoute(
        path: '/creative-brief',
        name: RouteNames.creativeBrief,
        builder: (context, state) {
          final draft = bookingDraftFor(state, '/creative-brief');
          return CreativeBriefScreen(
            bookingId: draft.bookingId ?? 0,
            contentType: draft.contentType,
            shootTypeName: draft.shootTypeName,
          );
        },
      ),
      MaterialGoRoute(
        path: '/partner-preference',
        name: RouteNames.partnerPreference,
        builder: (context, state) {
          final draft = bookingDraftFor(state, '/partner-preference');
          return PartnerPreferenceScreen(
            bookingId: draft.bookingId ?? 0,
            contentType: draft.contentType,
            shootTypeName: draft.shootTypeName,
            initialMethod: draft.matchingMethod == null
                ? null
                : MatchingMethod.fromName(draft.matchingMethod),
          );
        },
      ),
      MaterialGoRoute(
        path: '/creative-team',
        name: RouteNames.creativeTeam,
        builder: (context, state) {
          final draft = bookingDraftFor(state, '/creative-team');
          return CreativeTeamScreen(
            bookingId: draft.bookingId ?? 0,
            contentType: draft.contentType,
            shootTypeName: draft.shootTypeName,
            matchingMethod: MatchingMethod.fromName(draft.matchingMethod),
          );
        },
      ),
      MaterialGoRoute(
        path: '/editing',
        name: RouteNames.editing,
        builder: (context, state) {
          final draft = bookingDraftFor(state, '/editing');
          return EditingScreen(
            bookingId: draft.bookingId ?? 0,
            contentType: draft.contentType,
            shootTypeName: draft.shootTypeName,
            matchingMethod: MatchingMethod.fromName(draft.matchingMethod),
          );
        },
      ),
      MaterialGoRoute(
        path: '/partner-selection',
        name: RouteNames.partnerSelection,
        builder: (context, state) {
          final draft = bookingDraftFor(state, '/partner-selection');
          return PartnerSelectionScreen(
            bookingId: draft.bookingId ?? 0,
            contentType: draft.contentType,
            shootTypeName: draft.shootTypeName,
            roleCounts: draft.roleCounts ?? const {},
          );
        },
      ),
      MaterialGoRoute(
        path: '/add-ons',
        name: RouteNames.addOns,
        builder: (context, state) {
          final draft = bookingDraftFor(state, '/add-ons');
          final extra = state.extra as Map<String, dynamic>?;
          return AddOnsScreen(
            bookingId: draft.bookingId ?? 0,
            contentType: draft.contentType,
            shootTypeName: draft.shootTypeName,
            matchingMethod: MatchingMethod.fromName(draft.matchingMethod),
            selectedCrewIds: _intList(extra?['selectedCrewIds']),
          );
        },
      ),
      MaterialGoRoute(
        path: '/review-confirm-v2',
        name: RouteNames.reviewConfirmV2,
        builder: (context, state) {
          final draft = bookingDraftFor(state, '/review-confirm-v2');
          final extra = state.extra as Map<String, dynamic>?;
          return ReviewConfirmV2Screen(
            bookingId: draft.bookingId ?? 0,
            contentType: draft.contentType,
            shootTypeName: draft.shootTypeName,
            matchingMethod: MatchingMethod.fromName(draft.matchingMethod),
            selectedCrewIds: _intList(extra?['selectedCrewIds']),
            addOnItems: _mapList(extra?['addOnItems']),
          );
        },
      ),

      MaterialGoRoute(
        path: '/video-shoot-type',
        name: RouteNames.videoShootType,
        builder: (context, state) {
          final draft = bookingDraftFor(state, '/video-shoot-type');
          return ShootTypeScreen(
            contentTypeId: draft.contentTypeId ?? 0,
            bookingId: draft.bookingId ?? 0,
          );
        },
      ),
      MaterialGoRoute(
        path: '/shoot-date-time',
        name: RouteNames.shootDateTime,
        builder: (context, state) {
          final draft = bookingDraftFor(state, '/shoot-date-time');
          return ShootDateTimeScreen(
            ShootTypeId: draft.shootTypeId ?? 0,
            bookingId: draft.bookingId ?? 0,
            contentTypeId: draft.contentTypeId ?? 0,
          );
        },
      ),
      MaterialGoRoute(
        path: '/more-details',
        name: RouteNames.moreDetails,
        builder: (context, state) {
          final draft = bookingDraftFor(state, '/more-details');
          return ShootDetailsScreen(
            contentTypeId: draft.contentTypeId ?? 0,
            ShootTypeId: draft.shootTypeId ?? 0,
            bookingId: draft.bookingId ?? 0,
          );
        },
      ),
      MaterialGoRoute(
        path: '/crew-size-matching',
        name: RouteNames.crewSizeMatching,
        builder: (context, state) {
          final draft = bookingDraftFor(state, '/crew-size-matching');
          return CrewSizeMatchingScreen(
            ShootTypeId: draft.shootTypeId ?? 0,
            bookingId: draft.bookingId ?? 0,
            contentTypeId: draft.contentTypeId ?? 0,
          );
        },
      ),
      MaterialGoRoute(
        path: '/select-dream-team',
        name: RouteNames.selectDreamTeam,
        builder: (context, state) {
          final draft = bookingDraftFor(state, '/select-dream-team');
          return CrewSelectionScreen(
            ShootTypeId: draft.shootTypeId ?? 0,
            bookingId: draft.bookingId ?? 0,
            contentTypeId: draft.contentTypeId ?? 0,
          );
        },
      ),
      MaterialGoRoute(
        path: '/review-confirm/:bookingId',
        name: RouteNames.reviewConfirm,
        builder: (context, state) {
          final bookingId = int.parse(state.pathParameters['bookingId']!);
          return ShootReviewScreen(bookingId: bookingId);
        },
      ),
      MaterialGoRoute(
        path: '/commas-checkout/:bookingId',
        name: RouteNames.commasCheckout,
        builder: (context, state) {
          final bookingId = int.parse(state.pathParameters['bookingId']!);
          final data = state.extra as Map<String, dynamic>? ?? {};
          return CommasCheckoutScreen(
            bookingId: bookingId,
            checkoutUrl: data['checkoutUrl'] as String? ?? '',
          );
        },
      ),
      MaterialGoRoute(
        path: '/payment-failed',
        name: RouteNames.paymentFailed,
        builder: (context, state) => const PaymentFailedScreen(),
      ),
      MaterialGoRoute(
        path: '/payment-success/:bookingId',
        name: RouteNames.paymentSuccess,
        builder: (context, state) {
          final bookingId = int.parse(state.pathParameters['bookingId']!);
          final data = state.extra as Map<String, dynamic>? ?? {};
          return PaymentSuccessScreen(
            bookingId: bookingId,
            fullName: data['fullName'] as String? ?? '',
            phone: data['phone'] as String? ?? '',
            paymentMethod: data['paymentMethod'] as String? ?? '',
          );
        },
      ),

      // ── Booking Management ─────────────────────────────────────────
      MaterialGoRoute(
        path: '/booking-summary/:bookingId',
        name: RouteNames.bookingEventSummary,
        builder: (context, state) {
          final bookingId = int.parse(state.pathParameters['bookingId']!);
          final data = state.extra as Map<String, dynamic>? ?? {};
          return ShootSummaryScreen(
            bookingId: bookingId,
            contentType: data['contentType'] as String?,
            shootTypeId: data['shootTypeId'] as int? ?? 0,
          );
        },
      ),
      MaterialGoRoute(
        path: '/chat',
        name: RouteNames.chat,
        builder: (context, state) {
          final extraMap = state.extra is Map
              ? Map<String, dynamic>.from(state.extra as Map)
              : const <String, dynamic>{};
          final args = state.extra is ChatArgs
              ? state.extra as ChatArgs
              : ChatArgs.fromExtra(extraMap);
          final queryId =
              state.uri.queryParameters['conversationId'] ??
              state.uri.queryParameters['roomId'] ??
              state.uri.queryParameters['chatId'] ??
              state.uri.queryParameters['id'];
          final queryName =
              state.uri.queryParameters['contactName'] ??
              state.uri.queryParameters['name'];
          final resolvedId = args.conversationId.isNotEmpty
              ? args.conversationId
              : (queryId ?? '');
          final resolvedName =
              (args.contactName != null && args.contactName!.isNotEmpty)
              ? args.contactName
              : queryName;
          return ChatThreadScreen(
            conversationId: resolvedId,
            contactName: resolvedName,
          );
        },
        routes: [
          MaterialGoRoute(
            path: 'details',
            name: RouteNames.chatDetails,
            builder: (context, state) {
              final extraMap = state.extra is Map
                  ? Map<String, dynamic>.from(state.extra as Map)
                  : const <String, dynamic>{};
              final args = state.extra is ChatDetailsArgs
                  ? state.extra as ChatDetailsArgs
                  : ChatDetailsArgs.fromExtra(extraMap);
              return ChatDetailsScreen(conversationId: args.conversationId);
            },
          ),
        ],
      ),
      MaterialGoRoute(
        path: '/manage-booking/:bookingId',
        name: RouteNames.manageBooking,
        builder: (context, state) {
          final bookingId = int.parse(state.pathParameters['bookingId']!);
          final extra = state.extra as Map<String, dynamic>?;
          ManageBookingDraft draft;
          if (extra != null) {
            draft = ManageBookingDraft.fromRouteExtra(bookingId, extra);
            // ignore: discarded_futures
            draftStore.writeManageBookingDraft(draft);
          } else {
            final stored = draftStore.readManageBookingDraft();
            draft = (stored != null && stored.bookingId == bookingId)
                ? stored
                : ManageBookingDraft(bookingId: bookingId);
          }
          return ManageShootScreen(
            bookingId: bookingId,
            shootTypeId: draft.shootTypeId ?? 0,
            projectName: draft.projectName,
            eventDate: draft.eventDate,
            startTime: draft.startTime,
            endTime: draft.endTime,
            durationHours: draft.durationHours,
            location: draft.location,
            imageUrl: draft.imageUrl,
            contentType: draft.contentType,
            multiDays: draft.multiDays,
          );
        },
      ),
      MaterialGoRoute(
        path: '/booking-review-confirm/:bookingId',
        name: RouteNames.bookingReviewConfirm,
        builder: (context, state) {
          final bookingId = int.parse(state.pathParameters['bookingId']!);
          return ShootEditReviewScreen(bookingId: bookingId);
        },
      ),
      MaterialGoRoute(
        path: '/cancel-booking/:bookingId',
        name: RouteNames.cancelBooking,
        builder: (context, state) {
          final bookingId = int.parse(state.pathParameters['bookingId']!);
          final extra = state.extra as Map<String, dynamic>?;
          CancelBookingDraft draft;
          if (extra != null) {
            draft = CancelBookingDraft.fromRouteExtra(bookingId, extra);
            // ignore: discarded_futures
            draftStore.writeCancelBookingDraft(draft);
          } else {
            final stored = draftStore.readCancelBookingDraft();
            draft = (stored != null && stored.bookingId == bookingId)
                ? stored
                : CancelBookingDraft(bookingId: bookingId);
          }
          return CancelShootScreen(
            bookingId: bookingId,
            projectName: draft.projectName,
            eventDate: draft.eventDate,
            startTime: draft.startTime,
            endTime: draft.endTime,
            durationHours: draft.durationHours,
            location: draft.location,
            contentType: draft.contentType,
            imageUrl: draft.imageUrl,
          );
        },
      ),
      MaterialGoRoute(
        path: '/select-booking-type/:bookingId',
        name: RouteNames.selectBookingType,
        builder: (context, state) {
          final bookingId = int.parse(state.pathParameters['bookingId']!);
          return ShootTypeSelectionScreen(bookingId: bookingId);
        },
      ),
      MaterialGoRoute(
        path: '/shoot-updated',
        name: RouteNames.shootUpdated,
        builder: (context, state) => const ShootUpdateSuccessScreen(),
      ),

      // ── Profile ────────────────────────────────────────────────────
      MaterialGoRoute(
        path: '/profile',
        name: RouteNames.profile,
        builder: (context, state) => const ProfileScreen(),
      ),
      MaterialGoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/crop-image',
        name: RouteNames.cropImage,
        pageBuilder: (context, state) {
          final file = state.extra as File;
          return MaterialPage(
            key: ValueKey('crop_image_${file.path}_${state.pageKey.value}'),
            child: CropImageScreen(imageFile: file),
          );
        },
      ),
      MaterialGoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/signup-crop-image',
        name: RouteNames.cropImageSignup,
        pageBuilder: (context, state) {
          final file = state.extra as File;
          return MaterialPage(
            key: ValueKey('signup_crop_${file.path}_${state.pageKey.value}'),
            child: CropImageScreen(imageFile: file),
          );
        },
      ),
      MaterialGoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/profile-crop-image',
        name: RouteNames.cropImageProfile,
        pageBuilder: (context, state) {
          final file = state.extra as File;
          return MaterialPage(
            key: ValueKey('profile_crop_${file.path}_${state.pageKey.value}'),
            child: CropImageScreen(imageFile: file),
          );
        },
      ),
      MaterialGoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/edit-profile',
        name: RouteNames.editProfile,
        pageBuilder: (context, state) =>
            MaterialPage(key: state.pageKey, child: const EditProfileScreen()),
      ),
      MaterialGoRoute(
        path: '/change-password',
        name: RouteNames.changePassword,
        builder: (context, state) {
          final email = state.extra as String? ?? '';
          return ChangePasswordScreen(email: email);
        },
      ),
      MaterialGoRoute(
        path: '/profile-otp',
        name: RouteNames.profileOtp,
        builder: (context, state) {
          final email = state.extra as String? ?? '';
          return ProfileOtpScreen(email: email);
        },
      ),
      MaterialGoRoute(
        path: '/profile-new-password',
        name: RouteNames.profileNewPassword,
        builder: (context, state) {
          final data = state.extra as Map<String, String>? ?? {};
          return ProfileNewPasswordScreen(
            email: data['email'] ?? '',
            otp: data['otp'] ?? '',
          );
        },
      ),
      MaterialGoRoute(
        path: '/booking-history',
        name: RouteNames.bookingHistory,
        builder: (context, state) => const ShootHistoryScreen(),
      ),
      MaterialGoRoute(
        path: '/favourites',
        name: RouteNames.favourites,
        builder: (context, state) => const FavoritesScreen(),
      ),
      MaterialGoRoute(
        path: '/app-preferences',
        name: RouteNames.appPreferences,
        builder: (context, state) => const AppPreferencesScreen(),
      ),
      MaterialGoRoute(
        path: '/account-deletion-pending',
        name: RouteNames.accountDeletionPending,
        builder: (_, _) => const AccountDeletionPendingScreen(),
      ),
      MaterialGoRoute(
        path: '/cancel-account-deletion',
        name: RouteNames.cancelAccountDeletion,
        builder: (_, _) => const CancelAccountDeletionScreen(),
      ),

      MaterialGoRoute(
        path: '/notification-settings',
        name: RouteNames.notificationSettings,
        builder: (context, state) => const NotificationSettingsScreen(),
      ),
      ...notificationRoutes,
      MaterialGoRoute(
        path: '/account-deletion-pending',
        name: RouteNames.accountDeletionPending,
        builder: (_, _) => const AccountDeletionPendingScreen(),
      ),
      MaterialGoRoute(
        path: '/cancel-account-deletion',
        name: RouteNames.cancelAccountDeletion,
        builder: (_, _) => const CancelAccountDeletionScreen(),
      ),
      MaterialGoRoute(
        path: '/delete-account',
        name: RouteNames.deleteAccount,
        builder: (context, state) => const DeleteAccountScreen(),
      ),
      MaterialGoRoute(
        path: '/delete-account-otp',
        name: RouteNames.deleteAccountOtp,
        builder: (context, state) => const DeleteAccountOtpScreen(),
      ),
      MaterialGoRoute(
        path: '/delete-account-success',
        name: RouteNames.deleteAccountSuccess,
        builder: (context, state) => const DeleteAccountSuccessScreen(),
      ),

      ///
      // ── Drawer ────────────────────────────────────────────────────
      MaterialGoRoute(
        path: '/file-manager',
        name: RouteNames.fileManager,
        builder: (context, state) => const FileManagerScreen(),
      ),
      ...fileManagerRoutes,

      MaterialGoRoute(
        path: '/meetings',
        name: RouteNames.meetings,
        builder: (context, state) =>
            MeetingsScreen(meetingId: state.uri.queryParameters['meetingId']),
      ),

      MaterialGoRoute(
        path: '/meeting/create',
        name: RouteNames.meetingCreate,
        builder: (context, state) => const CreateMeetingScreen(),
      ),

      MaterialGoRoute(
        path: '/meeting/edit/:id',
        name: RouteNames.meetingEdit,
        builder: (context, state) =>
            EditMeetingScreen(meetingId: state.pathParameters['id']!),
      ),

      MaterialGoRoute(
        path: '/meeting/scheduled',
        name: RouteNames.meetingScheduled,
        builder: (context, state) => const MeetingScheduledScreen(),
      ),
    ],
  );

  final notificationRouter = PushNotificationService.instance.tapRouter;
  notificationRouter.attach(
    router,
    canNavigate: () =>
        authNotifier.value &&
        accountNotifier.value == AccountStatus.active &&
        connNotifier.value != ConnectivityStatus.offline &&
        !_publicRoutes.contains(router.state.uri.path),
    blockedReason: () => accountNotifier.value != AccountStatus.active
        ? 'waiting_for_active_account'
        : null,
  );
  refreshListenable.addListener(notificationRouter.retry);
  ref.onDispose(() {
    refreshListenable.removeListener(notificationRouter.retry);
    notificationRouter.detach();
  });

  router.routerDelegate.addListener(persistOnChange);

  return router;
});

/// Shell widget for bottom navigation with IndexedStack.
/// Replaces the destructive switch(_selectedIndex) in old MainScreen.
class _MainShell extends ConsumerStatefulWidget {
  final StatefulNavigationShell navigationShell;

  const _MainShell({required this.navigationShell});

  @override
  ConsumerState<_MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<_MainShell> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const DrawerScreen(),
      extendBody: true,

      body: widget.navigationShell,

      /* Row(
        children: [
           // _buildNavigationRail(context, ref),
          Expanded(child: navigationShell),
        ],
      ),*/
      bottomNavigationBar: ScaleClampedText(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Top gradient fade — transparent to dark
            Container(
              height: 40,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [AppColors.transparent, AppColors.background],
                ),
              ),
            ),
            ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 85, sigmaY: 75),
                child: BottomNavigationBar(
                  currentIndex: widget.navigationShell.currentIndex,
                  elevation: 0,
                  type: BottomNavigationBarType.fixed,
                  backgroundColor: AppColors.background,
                  selectedItemColor: AppColors.white,
                  unselectedItemColor: AppColors.white70,
                  iconSize: _bottomNavIconSize,
                  selectedFontSize: _bottomNavLabelFontSize,
                  unselectedFontSize: _bottomNavLabelFontSize,
                  selectedLabelStyle: AppTextStyles.labelSmall,
                  unselectedLabelStyle: AppTextStyles.labelSmall,
                  onTap: (index) {
                    final isGuest = ref.read(guestModeProvider);
                    if (isGuest && index != 0) {
                      showLoginDialog(context);
                      return;
                    }
                    if (index == 1) {
                      startNewBooking(context);
                      return;
                    }
                    widget.navigationShell.goBranch(
                      index,
                      initialLocation:
                          index == widget.navigationShell.currentIndex,
                    );
                  },
                  items: [
                    BottomNavigationBarItem(
                      icon: _buildInactiveIcon(AppAssets.inactiveHome),
                      activeIcon: _buildActiveIcon(AppAssets.activeHome),
                      label: "  Home",
                    ),
                    BottomNavigationBarItem(
                      icon: _buildInactiveIcon(AppAssets.inactiveBookShoot),
                      activeIcon: _buildActiveIcon(
                        AppAssets.activeBookShoot,
                        width: _bottomNavActiveBookShootArtWidth,
                      ),
                      label: " Book Shoot",
                    ),
                    BottomNavigationBarItem(
                      icon: _buildInactiveIcon(AppAssets.inactiveMyShoot),
                      activeIcon: _buildActiveIcon(
                        AppAssets.activeMyShoot,
                        width: _bottomNavActiveMyShootsArtWidth,
                        height: _bottomNavActiveMyShootsArtHeight,
                      ),
                      label: " My Shoots",
                    ),
                    BottomNavigationBarItem(
                      icon: _buildInactiveIcon(AppAssets.inactiveMessages),
                      activeIcon: _buildActiveIcon(AppAssets.activeMessages),
                      label: " Messages",
                    ),
                    /* const BottomNavigationBarItem(
                      icon: Padding(
                        padding: EdgeInsets.only(bottom: 4),
                        child: Icon(Icons.folder_outlined,
                            size: _bottomNavIconSize),
                      ),
                      activeIcon: Padding(
                        padding: EdgeInsets.only(bottom: 4),
                        child: Icon(Icons.folder, size: _bottomNavIconSize),
                      ),
                      label: " Files",
                    ),
                    const BottomNavigationBarItem(
                      icon: Padding(
                        padding: EdgeInsets.only(bottom: 4),
                        child: Icon(Icons.videocam_outlined,
                            size: _bottomNavIconSize),
                      ),
                      activeIcon: Padding(
                        padding: EdgeInsets.only(bottom: 4),
                        child: Icon(Icons.videocam, size: _bottomNavIconSize),
                      ),
                      label: " Meetings",
                    ),*/
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const double _bottomNavIconSize = 26;
  static const double _bottomNavActiveArtSize = 44;
  static const double _bottomNavActiveBookShootArtWidth = 46;
  static const double _bottomNavActiveMyShootsArtWidth = 50;
  static const double _bottomNavActiveMyShootsArtHeight = 48;
  static const double _bottomNavIconSlotWidth = 44;
  static const double _bottomNavLabelFontSize = 10;

  Widget _buildInactiveIcon(String path) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: SizedBox(
        width: _bottomNavIconSlotWidth,
        height: _bottomNavIconSize,
        child: Center(
          child: SvgPicture.asset(
            path,
            height: _bottomNavIconSize,
            width: _bottomNavIconSize,
            fit: BoxFit.contain,
          ),
        ),
      ),
    );
  }

  Widget _buildActiveIcon(String path, {double? width, double? height}) {
    final artWidth = width ?? _bottomNavActiveArtSize;
    final artHeight = height ?? _bottomNavActiveArtSize;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: SizedBox(
        width: artWidth,
        height: _bottomNavIconSize,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            // Soft white glow behind active icon
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.white.withValues(alpha: 0.2),
                    blurRadius: 8,
                    spreadRadius: 1,
                  ),
                ],
              ),
            ),
            SvgPicture.asset(
              path,
              width: artWidth,
              height: artHeight,
              fit: BoxFit.contain,
            ),
          ],
        ),
      ),
    );
  }
}

/// Coerces a route-extra value into a `List<int>` of crew member IDs.
List<int> _intList(dynamic value) {
  if (value is! List) return const [];
  return value
      .map((e) => e is int ? e : int.tryParse('$e') ?? 0)
      .where((e) => e != 0)
      .toList();
}

/// Coerces a route-extra value into a `List<Map<String, dynamic>>`
/// (e.g. `add_on_items: [{slug, quantity}]`).
List<Map<String, dynamic>> _mapList(dynamic value) {
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();
}
