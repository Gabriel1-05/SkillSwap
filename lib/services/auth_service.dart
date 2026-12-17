import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../core/logging/app_logger.dart';
import '../core/errors/app_exception.dart';

class AuthService {
  AuthService({FirebaseAuth? auth}) : _providedAuth = auth;

  final FirebaseAuth? _providedAuth;

  bool get isConfigured => _providedAuth != null || Firebase.apps.isNotEmpty;

  User? get currentUser => isConfigured ? _auth.currentUser : null;

  Stream<User?>? get authStateChanges =>
      isConfigured ? _auth.authStateChanges() : null;

  FirebaseAuth get _auth {
    if (_providedAuth != null) return _providedAuth;
    if (Firebase.apps.isEmpty) {
      throw const AppException(
        'firebase-not-configured',
        'Firebase belum dikonfigurasi. Login dan reset kata sandi belum tersedia.',
      );
    }
    return FirebaseAuth.instance;
  }

  Future<UserCredential> register(
    String email,
    String password, {
    String? displayName,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final name = displayName?.trim() ?? '';
      if (name.isNotEmpty && credential.user != null) {
        try {
          await credential.user!.updateDisplayName(name);
        } on Object catch (error, stackTrace) {
          // Account creation already succeeded. A display-name update failure
          // must not make the UI report that registration itself failed.
          AppLogger.warning(
            'auth.register.display_name_update_failed',
            error: error,
            stackTrace: stackTrace,
          );
        }
      }
      // Firebase signs a newly created account in automatically. Registration
      // should only create the account; require a separate login afterward.
      await _auth.signOut();
      return credential;
    } on FirebaseAuthException catch (error, stackTrace) {
      AppLogger.warning(
        'auth.register.firebase_failed',
        error: error,
        stackTrace: stackTrace,
      );
      throw AppException(error.code, _mapError(error.code));
    } on AppException {
      rethrow;
    } catch (error, stackTrace) {
      AppLogger.error(
        'auth.register.unexpected_failure',
        error: error,
        stackTrace: stackTrace,
      );
      throw const AppException(
          'unknown', 'Terjadi kesalahan, silakan coba lagi.');
    }
  }

  Future<UserCredential> login(String email, String password) async {
    try {
      return await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (error, stackTrace) {
      AppLogger.warning(
        'auth.login.firebase_failed',
        error: error,
        stackTrace: stackTrace,
      );
      throw AppException(error.code, _mapError(error.code));
    } on AppException {
      rethrow;
    } catch (error, stackTrace) {
      AppLogger.error(
        'auth.login.unexpected_failure',
        error: error,
        stackTrace: stackTrace,
      );
      throw const AppException(
          'unknown', 'Terjadi kesalahan, silakan coba lagi.');
    }
  }

  Future<UserCredential> loginWithGoogle() async {
    try {
      final provider = GoogleAuthProvider()
        ..setCustomParameters({'prompt': 'select_account'});
      if (kIsWeb) {
        return await _auth.signInWithPopup(provider);
      }
      return await _auth.signInWithProvider(provider);
    } on FirebaseAuthException catch (error, stackTrace) {
      AppLogger.warning(
        'auth.google_login.firebase_failed',
        error: error,
        stackTrace: stackTrace,
      );
      throw AppException(error.code, _mapError(error.code));
    } on AppException {
      rethrow;
    } catch (error, stackTrace) {
      AppLogger.error(
        'auth.google_login.unexpected_failure',
        error: error,
        stackTrace: stackTrace,
      );
      throw const AppException(
          'unknown', 'Gagal masuk dengan Google, silakan coba lagi.');
    }
  }

  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (error, stackTrace) {
      AppLogger.warning(
        'auth.password_reset.firebase_failed',
        error: error,
        stackTrace: stackTrace,
      );
      throw AppException(error.code, _mapError(error.code));
    } catch (error, stackTrace) {
      AppLogger.error(
        'auth.password_reset.unexpected_failure',
        error: error,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  Future<void> logout() => _auth.signOut();

  String _mapError(String code) {
    switch (code) {
      case 'invalid-credential':
      case 'user-not-found':
      case 'wrong-password':
        return 'Email atau kata sandi tidak cocok. Jika akun memakai Google, pilih Masuk dengan Google.';
      case 'email-already-in-use':
        return 'Email sudah terdaftar. Jika akun dibuat dengan Google, pilih Masuk dengan Google.';
      case 'weak-password':
        return 'Kata sandi terlalu lemah, minimal 8 karakter.';
      case 'invalid-email':
        return 'Format email tidak valid.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan, coba lagi beberapa saat.';
      case 'network-request-failed':
        return 'Koneksi internet bermasalah, coba lagi.';
      case 'popup-closed-by-user':
      case 'cancelled-popup-request':
      case 'web-context-canceled':
        return 'Masuk dengan Google dibatalkan.';
      case 'popup-blocked':
        return 'Popup diblokir browser. Izinkan popup lalu coba lagi.';
      case 'unauthorized-domain':
        return 'Domain ini belum terdaftar di Authorized domains Firebase.';
      case 'operation-not-allowed':
        return 'Masuk dengan Google belum diaktifkan di Firebase Console.';
      default:
        return 'Terjadi kesalahan ($code), silakan coba lagi.';
    }
  }
}
