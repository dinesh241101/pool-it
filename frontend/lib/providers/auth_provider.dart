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

  UserModel? get currentUser => _currentUser;
  bool get isLoggedIn => _currentUser != null;
  bool get isLoading => _isLoading;
  /// True once we've determined whether a persisted session exists and
  /// restored the local user. AuthGate should show a loading screen until this
  /// is true to avoid flashing login / blank states on app restart.
  bool get isInitialized => _isInitialized;
  String? get error => _error;
  bool get isAdmin => _currentUser?.isAdmin ?? false;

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
        notifyListeners();
      }
    } catch (e) {
      debugPrint('AuthProvider._restoreCachedUser error: $e');
    }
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

  Future<void> updateProfile({String? name, String? email, String? emergencyContact}) async {
    _isLoading = true;
    notifyListeners();

    try {
      final metadata = <String, dynamic>{};
      if (name != null) metadata['name'] = name;
      if (email != null) metadata['email'] = email;
      if (metadata.isNotEmpty) {
        await Supabase.instance.client.auth.updateUser(UserAttributes(data: metadata));
      }

      if (name != null) {
        _currentUser = _currentUser!.copyWith(name: name);
        await SupabaseService.updateProfileName(_currentUser!.id, name);
      }
      if (email != null) {
        _currentUser = _currentUser!.copyWith(email: email);
      }

      final cache = await CacheService.getInstance();
      await cache.remove('profile:${_currentUser!.id}');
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
    final newValue = !_currentUser!.isDriver;
    _currentUser = _currentUser!.copyWith(isDriver: newValue);
    notifyListeners();

    await SupabaseService.updateIsDriver(_currentUser!.id, newValue);
    try {
      await Supabase.instance.client.auth.updateUser(UserAttributes(data: {'is_driver': newValue}));
    } catch (_) {}
  }

  Future<void> logout() async {
    await FirebaseAuthService.signOut();
    await Supabase.instance.client.auth.signOut();
    _currentUser = null;
    _error = null;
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
