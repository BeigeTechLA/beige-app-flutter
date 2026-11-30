/// Centralized route name constants for GoRouter.
///
/// All route names are lowercase_snake_case per MIGRATION_RULES.md.
/// Every GoRoute must reference a name from this class.
abstract class RouteNames {
  // Auth
  static const splash = 'splash';
  static const onboarding = 'onboarding';
  static const login = 'login';
  static const signup = 'signup';
  static const forgotPassword = 'forgot_password';
  static const forgotOtp = 'forgot_otp';
  static const resetPassword = 'reset_password';
  static const passwordSuccess = 'password_success';

  // Main shell tabs
  static const home = 'home';
  static const bookShoot = 'book_shoot';
  static const myShoots = 'my_shoots';
  static const messages = 'messages';
  static const fileManager = 'file_manager';
  static const filesFolder = 'files_folder';
  static const filesSuccess = 'files_success';
  static const meetings = 'meetings';
  static const meetingCreate = 'meeting_create';
  static const meetingEdit = 'meeting_edit';
  static const meetingScheduled = 'meeting_scheduled';
  static const chat = 'chat';
  static const chatDetails = 'chat_details';

  // Home sub-screens
  static const viewProfile = 'view_profile';
  static const recommendedDetails = 'recommended_details';
  static const changeLocation = 'change_location';
  static const findingPerfect = 'finding_perfect';
  static const paymentMethod = 'payment_method';

  // New Booking Flow
  static const contentType = 'content_type';
  static const videoShootType = 'video_shoot_type';
  static const shootDateTime = 'shoot_date_time';
  static const moreDetails = 'more_details';
  static const crewSizeMatching = 'crew_size_matching';
  static const selectDreamTeam = 'select_dream_team';
  static const reviewConfirm = 'review_confirm';
  static const commasCheckout = 'commas_checkout';
  static const paymentFailed = 'payment_failed';
  static const paymentSuccess = 'payment_success';

  // Book-a-Shoot v2 flow (redesign). Shared steps 1–7, then branches by
  // matching method. See booking_flow_v2_implementation_plan.md.
  static const contentTypeV2 = 'content_type_v2';
  static const shootTypeV2 = 'shoot_type_v2';
  static const whenWhere = 'when_where';
  static const creativeBrief = 'creative_brief';
  static const partnerPreference = 'partner_preference';
  static const creativeTeam = 'creative_team';
  static const editing = 'editing';
  static const addOns = 'add_ons';
  static const partnerSelection = 'partner_selection';
  static const reviewConfirmV2 = 'review_confirm_v2';
  static const bookingSummaryDetails = 'booking_summary_details';

  // Booking Management
  static const bookingEventSummary = 'booking_event_summary';
  static const manageBooking = 'manage_booking';
  static const bookingReviewConfirm = 'booking_review_confirm';
  static const cancelBooking = 'cancel_booking';
  static const selectBookingType = 'select_booking_type';
  static const shootUpdated = 'shoot_updated';

  // Profile & Auth Image Cropping
  static const profile = 'profile';
  static const cropImage = 'crop_image';
  static const cropImageSignup = 'crop_image_signup';
  static const cropImageProfile = 'crop_image_profile';
  static const editProfile = 'edit_profile';
  static const changePassword = 'change_password';
  static const profileOtp = 'profile_otp';
  static const profileNewPassword = 'profile_new_password';
  static const bookingHistory = 'booking_history';
  static const favourites = 'favourites';
  static const appPreferences = 'app_preferences';
  static const accountDeletionPending = 'account_deletion_pending';
  static const cancelAccountDeletion = 'cancel_account_deletion';
  static const notificationSettings = 'notification_settings';
  static const notificationList = 'notification_list';
  static const notificationSectionList = 'notification_section_list';
  static const accountDeletionPending = 'account_deletion_pending';
  static const cancelAccountDeletion = 'cancel_account_deletion';
  static const deleteAccount = 'delete_account';
  static const deleteAccountOtp = 'delete_account_otp';
  static const deleteAccountSuccess = 'delete_account_success';
}
