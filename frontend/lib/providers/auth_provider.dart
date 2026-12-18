import 'package:firebase_auth/firebase_auth.dart' hide User;
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user_model.dart';
import '../core/constants/app_constants.dart';
import '../core/services/api_service.dart';
import '../core/services/firebase_auth_service.dart';
import '../core/services/supabase_service.dart';
import '../core/services/cache_service.dart';

class AuthProvider extends ChangeNotifier {
  UserModel? _currentUser;
  bool _isLoading = false;
  bool _isInitialized = false;
  String? _error;
  // Local onboarding state (persisted per-user in cache).
  String _role = ''; // passenger | rider | both
  String _activeMode = 'passenger'; // passenger | rider (current UI mode)
  bool _riderVerified = false;
  bool _onboardingLoaded = false;

  UserModel? get currentUser => _currentUser;
  bool get isLoggedIn => _currentUser != null;
  bool get isLoading => _isLoading;
  /// True once we've determined whether a persisted session exists and
  /// restored the local user. AuthGate should show a loading screen until this
  /// is true to avoid flashing login / blank states on app restart.
  bool get isInitialized => _isInitialized;
  String? get error => _error;
  bool get isAdmin => _currentUser?.isAdmin ?? false;

  String get role => _role;
  String get activeMode => _activeMode;
  bool get isDriverMode => _activeMode == 'rider';
  bool get hasSelectedRole => _role.isNotEmpty;
  bool get isRiderVerified => _riderVerified;
  bool get canOfferRides => _role == 'rider' || _role == 'both';
  bool get canBookRides => _role == 'passenger' || _role == 'both' || _role.isEmpty;
  bool get onboardingLoaded => _onboardingLoaded;

  AuthProvider() {
    _init();
  }

  Future<void> _init() async {
    try {
      final session = Supabase.instance.client.auth.currentSession;
      if (session != null) {
        await _syncUser(session.user);
      }
    } catch (e) {
      debugPrint('AuthProvider._init restore error: $e');
      // Fall back to any locally cached user so a transient network/profile
      // error doesn't strand a logged-in user on a white/login screen.
      await _restoreCachedUser();
    } finally {
      _isInitialized = true;
      notifyListeners();
    }

    Supabase.instance.client.auth.onAuthStateChange.listen((data) async {
      try {
        if (data.session != null) {
          await _syncUser(data.session!.user);
        } else {
          _currentUser = null;
          notifyListeners();
        }
      } catch (e) {
        debugPrint('AuthProvider.onAuthStateChange error: $e');
        if (data.session != null && _currentUser == null) {
          await _restoreCachedUser();
        }
      }
    });
  }

  Future<void> _restoreCachedUser() async {
    try {
      final cache = await CacheService.getInstance();
      final cached = cache.readStale(AppConstants.storageKeyCurrentUser);
      if (cached is Map) {
        _currentUser = UserModel.fromJson(Map<String, dynamic>.from(cached));
        await _loadOnboardingState(_currentUser!.id);
        notifyListeners();
      }
    } catch (e) {
      debugPrint('AuthProvider._restoreCachedUser error: $e');
    }
  }

  Future<void> _loadOnboardingState(String userId) async {
    try {
      final cache = await CacheService.getInstance();
      final cached = cache.readStale('onboarding:$userId');
      if (cached is Map) {
        _role = (cached['role'] as String?) ?? _role;
        _activeMode = (cached['activeMode'] as String?) ?? _activeMode;
        _riderVerified = (cached['riderVerified'] as bool?) ?? _riderVerified;
      }
      _onboardingLoaded = true;
    } catch (e) {
      debugPrint('_loadOnboardingState error: $e');
      _onboardingLoaded = true;
    }
  }

  Future<void> _saveOnboardingState() async {
    final user = _currentUser;
    if (user == null) return;
    try {
      final cache = await CacheService.getInstance();
      await cache.put('onboarding:${user.id}', {
        'role': _role,
        'activeMode': _activeMode,
        'riderVerified': _riderVerified,
      }, ttl: const Duration(days: 365));
    } catch (e) {
      debugPrint('_saveOnboardingState error: $e');
    }
  }

  Future<void> setRole(String role) async {
    _role = role;
    // Default active mode from chosen role.
    _activeMode = (role == 'rider') ? 'rider' : 'passenger';
    final shouldBeDriver = role == 'rider' || role == 'both';
    if (_currentUser != null && _currentUser!.isDriver != shouldBeDriver) {
      _currentUser = _currentUser!.copyWith(isDriver: shouldBeDriver);
      try { await SupabaseService.updateIsDriver(_currentUser!.id, shouldBeDriver); } catch (_) {}
    }
    await _saveOnboardingState();
    notifyListeners();
  }

  Future<void> setRiderVerified(bool value) async {
    _riderVerified = value;
    await _saveOnboardingState();
    notifyListeners();
  }

  Future<void> _syncUser(User supabaseUser, {bool forceRefresh = false}) async {
    final metadata = supabaseUser.userMetadata ?? const <String, dynamic>{};
    _currentUser = UserModel(
      id: supabaseUser.id,
      name: metadata['name'] as String? ?? '',
      phone: (supabaseUser.phone ?? '').replaceAll('+91', ''),
      email: supabaseUser.email ?? (metadata['email'] as String?) ?? '',
      authProvider: metadata['auth_provider'] as String? ?? '',
      firebaseUid: metadata['firebase_uid'] as String? ?? '',
      profilePic: metadata['profile_pic'] as String? ?? '',
      isDriver: metadata['is_driver'] as bool? ?? false,
      isAdmin: metadata['is_admin'] as bool? ?? false,
      gender: metadata['gender'] as String? ?? '',
      homeArea: metadata['home_area'] as String? ?? '',
      showPhone: metadata['show_phone'] as bool? ?? false,
      language: metadata['language'] as String? ?? 'English',
      emergencyContact: metadata['emergency_contact'] as String? ?? '',
    );
    // Notify early so AuthGate can route to HomeScreen immediately on reopen
    // (before the profile network fetch completes).
    notifyListeners();

    final cacheKey = 'profile:${supabaseUser.id}';
    final cache = await CacheService.getInstance();

    Map<String, dynamic>? row;
    if (!forceRefresh) {
      final cached = cache.readIfFresh(cacheKey);
      if (cached is Map) row = Map<String, dynamic>.from(cached);
    }

    if (row == null) {
      try {
        final profile = await SupabaseService.fetchProfile(supabaseUser.id);
        if (profile != null) {
          row = profile.toJson();
          await cache.put(cacheKey, row);
        }
      } catch (e) {
        debugPrint('_syncUser profile fetch failed (using session/cache fallback): $e');
      }
    }

    if (row != null) {
      String? nonEmpty(String? value) => value != null && value.isNotEmpty ? value : null;
      _currentUser = _currentUser!.copyWith(
        name: nonEmpty(row['name'] as String?) ?? _currentUser!.name,
        email: nonEmpty(row['email'] as String?) ?? _currentUser!.email,
        authProvider: nonEmpty(row['authProvider'] as String?) ?? _currentUser!.authProvider,
        firebaseUid: nonEmpty(row['firebaseUid'] as String?) ?? _currentUser!.firebaseUid,
        profilePic: nonEmpty(row['profilePic'] as String?) ?? _currentUser!.profilePic,
        isDriver: row['isDriver'] as bool? ?? _currentUser!.isDriver,
        isAdmin: row['isAdmin'] as bool? ?? _currentUser!.isAdmin,
        gender: nonEmpty(row['gender'] as String?) ?? _currentUser!.gender,
        homeArea: nonEmpty(row['homeArea'] as String?) ?? _currentUser!.homeArea,
        showPhone: row['showPhone'] as bool? ?? _currentUser!.showPhone,
        language: nonEmpty(row['language'] as String?) ?? _currentUser!.language,
        emergencyContact: nonEmpty(row['emergencyContact'] as String?) ?? _currentUser!.emergencyContact,
      );
    }

    // Keep a device-side copy of the signed-in user (Google or phone).
    // logout() clears it together with the rest of the cache.
    try {
      await cache.put(
        AppConstants.storageKeyCurrentUser,
        _currentUser!.toJson(),
        ttl: const Duration(days: 365),
      );
    } catch (e) {
      debugPrint('_syncUser cache write failed: $e');
    }

    await _loadOnboardingState(supabaseUser.id);
    // Default role/mode from legacy isDriver flag when no explicit choice stored.
    if (_role.isEmpty) {
      _role = _currentUser!.isDriver ? 'both' : 'passenger';
      _activeMode = _currentUser!.isDriver ? 'rider' : 'passenger';
      await _saveOnboardingState();
    } else {
      // Ensure activeMode is valid for the role.
      if (_activeMode != 'rider' && _activeMode != 'passenger') {
        _activeMode = _currentUser!.isDriver ? 'rider' : 'passenger';
      }
    }
    notifyListeners();
  }

  Future<void> sendOtp(String phone) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await ApiService.post('/auth/send-otp', body: {'phone': phone.trim()});
    } catch (e) {
      _error = _messageFrom(e);
      debugPrint('sendOtp error: $e');
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> dummyLogin() async {
    if (!AppConstants.dummyLoginEnabled) return false;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await ApiService.post('/auth/send-otp', body: {'phone': AppConstants.dummyPhone});
      final data = await ApiService.post('/auth/verify-otp', body: {'phone': AppConstants.dummyPhone, 'otp': '11111'});
      final tokenHash = data['token_hash'] as String?;
      if (tokenHash == null || tokenHash.isEmpty) {
        _error = 'Login token was missing from server response';
        return false;
      }
      final response = await Supabase.instance.client.auth.verifyOTP(tokenHash: tokenHash, type: OtpType.magiclink);
      if (response.user != null) {
        await _syncUser(response.user!, forceRefresh: true);
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('dummyLogin error: $e');
      _error = _messageFrom(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Google login/signup through Firebase. The backend verifies the Firebase
  /// ID token and returns a Supabase session token so the rest of the app
  /// (RLS, realtime, profiles) continues to work unchanged.
  Future<bool> signInWithGoogle() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final idToken = await FirebaseAuthService.signInWithGoogle();
      if (idToken == null || idToken.isEmpty) {
        _error = 'Could not get a Google ID token. Please try again.';
        return false;
      }

      final data = await ApiService.post('/auth/firebase', body: {'id_token': idToken});
      final tokenHash = data['token_hash'] as String?;
      if (tokenHash == null || tokenHash.isEmpty) {
        _error = 'Login token was missing from server response';
        return false;
      }

      final response = await Supabase.instance.client.auth.verifyOTP(tokenHash: tokenHash, type: OtpType.magiclink);

      if (response.user != null) {
        await _syncUser(response.user!, forceRefresh: true);
        return true;
      }
      return false;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        _error = null;
      } else {
        debugPrint('Google sign-in error: $e');
        _error = _googleMessage(e);
      }
      return false;
    } on FirebaseAuthException catch (e) {
      if (_isWebSignInCancelled(e.code)) {
        _error = null;
      } else {
        debugPrint('Firebase sign-in error: $e');
        _error = _googleMessage(e);
      }
      return false;
    } catch (e) {
      debugPrint('signInWithGoogle error: $e');
      _error = _googleMessage(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> verifyOtp(String phone, String otp) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final data = await ApiService.post('/auth/verify-otp', body: {'phone': phone.trim(), 'otp': otp.trim()});

      final tokenHash = data['token_hash'] as String?;
      if (tokenHash == null || tokenHash.isEmpty) {
        _error = 'Login token was missing from server response';
        return false;
      }

      final response = await Supabase.instance.client.auth.verifyOTP(tokenHash: tokenHash, type: OtpType.magiclink);

      if (response.user != null) {
        await _syncUser(response.user!, forceRefresh: true);
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('verifyOtp error: $e');
      _error = _messageFrom(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> updateProfile({
    String? name,
    String? email,
    String? emergencyContact,
    String? gender,
    String? homeArea,
    bool? showPhone,
    String? language,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final metadata = <String, dynamic>{};
      if (name != null) metadata['name'] = name;
      if (email != null) metadata['email'] = email;
      if (gender != null) metadata['gender'] = gender;
      if (homeArea != null) metadata['home_area'] = homeArea;
      if (showPhone != null) metadata['show_phone'] = showPhone;
      if (language != null) metadata['language'] = language;
      if (emergencyContact != null) metadata['emergency_contact'] = emergencyContact;
      if (metadata.isNotEmpty) {
        await Supabase.instance.client.auth.updateUser(UserAttributes(data: metadata));
      }

      _currentUser = _currentUser!.copyWith(
        name: name,
        email: email,
        emergencyContact: emergencyContact,
        gender: gender,
        homeArea: homeArea,
        showPhone: showPhone,
        language: language,
      );

      if (name != null) {
        await SupabaseService.updateProfileName(_currentUser!.id, name);
      }

      // Persist full profile locally (works even if backend has no extra columns).
      final cache = await CacheService.getInstance();
      await cache.put('profile:${_currentUser!.id}', _currentUser!.toJson(), ttl: const Duration(days: 365));
      await cache.put(AppConstants.storageKeyCurrentUser, _currentUser!.toJson(), ttl: const Duration(days: 365));
      notifyListeners();
    } catch (e) {
      debugPrint('updateProfile error: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> toggleDriverMode() async {
    if (_currentUser == null) return;

    // Switch the active UI mode. Allow only modes permitted by the selected role.
    if (_activeMode == 'passenger') {
      if (!canOfferRides) {
        _role = 'both';
      }
      _activeMode = 'rider';
    } else {
      _activeMode = 'passenger';
      if (_role == 'rider') _role = 'both'; // keep ability to go back
    }

    final shouldBeDriver = _activeMode == 'rider';
    _currentUser = _currentUser!.copyWith(isDriver: shouldBeDriver);
    notifyListeners();

    // Best-effort persistence; never throw (throwing here caused a white screen).
    try { await _saveOnboardingState(); } catch (e) { debugPrint('toggleDriverMode save onboarding error: $e'); }
    try {
      final cache = await CacheService.getInstance();
      await cache.put(AppConstants.storageKeyCurrentUser, _currentUser!.toJson(), ttl: const Duration(days: 365));
    } catch (_) {}
    try { await SupabaseService.updateIsDriver(_currentUser!.id, shouldBeDriver); } catch (e) { debugPrint('toggleDriverMode updateIsDriver error: $e'); }
    // NOTE: avoid auth.updateUser() here — it triggers onAuthStateChange which can
    // race and rebuild the UI mid-switch. The local onboarding state is the source of truth.
  }

  Future<void> logout() async {
    await FirebaseAuthService.signOut();
    await Supabase.instance.client.auth.signOut();
    _currentUser = null;
    _error = null;
    _role = '';
    _activeMode = 'passenger';
    _riderVerified = false;
    _onboardingLoaded = false;
    final cache = await CacheService.getInstance();
    await cache.clearAll();
    notifyListeners();
  }

  bool _isWebSignInCancelled(String code) {
    return code == 'popup-closed-by-user' || code == 'cancelled-popup-request' || code == 'web-context-canceled';
  }

  String _googleMessage(Object e) {
    if (e is ApiException) return e.message;
    if (e is FirebaseAuthException) {
      if (e.code == 'firebase-not-configured') return 'Google sign-in is not configured for this build.';
      if (e.code == 'missing-web-client-id') {
        return e.message ?? 'Google sign-up needs the Web OAuth client ID (GOOGLE_WEB_CLIENT_ID).';
      }
      if (e.code == 'firebase-init-failed') {
        return e.message ?? 'Google sign-in could not start. Please continue with phone OTP.';
      }
      if (e.code == 'google-sign-in-unsupported') return 'Google sign-in is not supported on this platform.';
      return e.message ?? 'Google sign-in failed. Please try again.';
    }
    if (e is GoogleSignInException) {
      switch (e.code) {
        case GoogleSignInExceptionCode.canceled:
          return 'Sign-in cancelled.';
        case GoogleSignInExceptionCode.interrupted:
          return 'Sign-in was interrupted. Please try again.';
        case GoogleSignInExceptionCode.clientConfigurationError:
          return 'Google sign-in is misconfigured. Check the OAuth client settings.';
        default:
          final description = e.description ?? '';
          if (description.contains('serverClientId')) {
            return 'Google sign-in needs the Web OAuth client ID (GOOGLE_WEB_CLIENT_ID).';
          }
          return description.isEmpty ? 'Google sign-in failed. Please try again.' : description;
      }
    }
    return 'Something went wrong. Please try again.';
  }

  String _messageFrom(Object e) {
    final message = e is ApiException ? e.message : e.toString();
    if (message.contains('Invalid OTP')) return 'Invalid OTP. Please try again.';
    if (message.contains('expired')) return 'OTP has expired. Request a new one.';
    if (message.contains('wait')) return 'Please wait a moment before requesting a new OTP.';
    // Surface the backend's message instead of masking it.
    if (e is ApiException) return e.message;
    return 'Something went wrong. Please try again.';
  }
}
