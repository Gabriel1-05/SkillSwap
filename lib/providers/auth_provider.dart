import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../core/logging/app_logger.dart';
import '../core/errors/app_exception.dart';
import '../models/view_state.dart';
import '../services/auth_service.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider({AuthService? authService})
      : _authService = authService ?? AuthService();

  final AuthService _authService;
  StreamSubscription<User?>? _authSubscription;
  User? user;
  ViewState state = ViewState.idle;
  String? errorMessage;
  bool _registrationPendingLogin = false;

  void initialize() {
    if (_authSubscription != null) return;
    final changes = _authService.authStateChanges;
    if (changes == null) return;
    user = _authService.currentUser;
    _authSubscription = changes.listen(
      (value) {
        if (!_registrationPendingLogin || value == null) {
          user = value;
        }
        notifyListeners();
      },
      onError: (Object error, StackTrace stackTrace) {
        AppLogger.error(
          'auth.state.listen_failed',
          error: error,
          stackTrace: stackTrace,
        );
        state = ViewState.error;
        errorMessage =
            'Status autentikasi gagal dimuat. Periksa koneksi lalu coba lagi.';
        notifyListeners();
      },
    );
  }

  Future<bool> login(String email, String password) => _run(() async {
        final credential = await _authService.login(email, password);
        _registrationPendingLogin = false;
        user = credential.user;
      });

  Future<bool> register(
    String email,
    String password, {
    String? displayName,
  }) =>
      _run(() async {
        _registrationPendingLogin = true;
        try {
          await _authService.register(
            email,
            password,
            displayName: displayName,
          );
          // Keep the app on the login screen even if Firebase emitted a brief
          // signed-in event while creating the account.
          user = null;
        } on Object {
          _registrationPendingLogin = false;
          rethrow;
        }
      });

  Future<bool> loginWithGoogle() => _run(() async {
        final credential = await _authService.loginWithGoogle();
        _registrationPendingLogin = false;
        user = credential.user;
      });

  Future<bool> sendPasswordReset(String email) => _run(() async {
        await _authService.sendPasswordReset(email);
      });

  Future<void> logout() async {
    await _run(() async {
      await _authService.logout();
      user = null;
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  Future<bool> _run(Future<void> Function() action) async {
    state = ViewState.loading;
    errorMessage = null;
    notifyListeners();
    try {
      await action();
      state = ViewState.loaded;
      notifyListeners();
      return true;
    } on AppException catch (error, stackTrace) {
      AppLogger.warning(
        'auth.operation.failed',
        error: error,
        stackTrace: stackTrace,
      );
      state = ViewState.error;
      errorMessage = error.message;
      notifyListeners();
      return false;
    } on Object catch (error, stackTrace) {
      AppLogger.error(
        'auth.operation.unexpected_failure',
        error: error,
        stackTrace: stackTrace,
      );
      state = ViewState.error;
      errorMessage = 'Terjadi kesalahan. Silakan coba lagi.';
      notifyListeners();
      return false;
    }
  }
}
