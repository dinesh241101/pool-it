class AppConstants {
  static const String appName = 'Pool-It';

  /// Default destination for the Quiz & Riddles tab. An admin can override it
  /// from App Settings; this value is used until a custom URL is configured.
  static const String quizUrl = 'https://play.wyntriq.com';

  static const String supabaseUrl = 'https://beiovshyiawmgprqnhrw.supabase.co';
  static const String supabaseAnonKey = 'sb_publishable_qQvfOfRy_G-J4WVEAQsIkg_8rVRNVg3';

  static const String googleServerClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
  static const String googleIosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');

  /// Google Maps SDK / Geocoding key. Pass it at build/run time with
  /// --dart-define=GOOGLE_MAPS_API_KEY=... (the same value is written into the
  /// Android manifest by android/app/build.gradle.kts). Never commit it.
  static const String googleMapsApiKey = String.fromEnvironment('GOOGLE_MAPS_API_KEY');
  static bool get hasGoogleMapsKey => googleMapsApiKey.isNotEmpty;

  static const bool dummyLoginEnabled = false;
  static const String dummyPhone = '9999999999';

  static const String storageKeyCurrentUser = 'poolit_current_user';
  static const String storageKeyUsers = 'poolit_users';
  static const String storageKeyRides = 'poolit_rides';
  static const String storageKeyBookings = 'poolit_bookings';
  static const String storageKeyVehicles = 'poolit_vehicles';
  static const String storageKeyChatMessages = 'poolit_chat_messages';
}
