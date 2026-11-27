import 'package:flutter/foundation.dart';

import '../core/logging/app_logger.dart';
import '../models/profile_details.dart';
import '../services/profile_repository.dart';

class ProfileProvider extends ChangeNotifier {
  ProfileProvider({
    required ProfileRepository repository,
    String? Function()? currentUid,
  })  : _repository = repository,
        _currentUid = currentUid;

  final ProfileRepository _repository;
  final String? Function()? _currentUid;

  ProfileDetails? profile;
  bool isLoading = false;
  bool isSaving = false;
  String? errorMessage;
  String? statusMessage;
  String? _activeUid;
  String? _loadedForUid;
  String? _attemptedUid;
  int _accountGeneration = 0;
  int _loadGeneration = 0;

  ProfileDetails? profileForUser(String uid) =>
      _loadedForUid == uid ? profile : null;

  Future<void> loadCurrentProfile(
    String uid, {
    bool force = false,
  }) async {
    if (uid.trim().isEmpty) {
      clear();
      return;
    }
    if (_currentUid != null && _currentUid() != uid) return;
    if (_activeUid != uid) {
      _activeUid = uid;
      _accountGeneration++;
      _loadGeneration++;
      _loadedForUid = null;
      _attemptedUid = null;
      profile = null;
      isLoading = false;
      isSaving = false;
      errorMessage = null;
      statusMessage = null;
    }
    if (isLoading && _attemptedUid == uid) return;
    if (!force && _attemptedUid == uid && _loadedForUid == uid) return;

    final accountGeneration = _accountGeneration;
    final loadGeneration = ++_loadGeneration;
    _attemptedUid = uid;
    isLoading = true;
    errorMessage = null;
    statusMessage = null;
    notifyListeners();

    try {
      final loadedProfile = await _repository.loadCurrentProfile();
      if (accountGeneration != _accountGeneration ||
          loadGeneration != _loadGeneration) {
        return;
      }
      profile = loadedProfile;
      _loadedForUid = uid;
    } on ProfileRepositoryException catch (error, stackTrace) {
      AppLogger.warning(
        'profile.load.failed',
        error: error,
        stackTrace: stackTrace,
      );
      if (accountGeneration != _accountGeneration ||
          loadGeneration != _loadGeneration) {
        return;
      }
      profile = null;
      _loadedForUid = null;
      errorMessage = error.message;
    } on Object catch (error, stackTrace) {
      AppLogger.error(
        'profile.load.unexpected_failure',
        error: error,
        stackTrace: stackTrace,
      );
      if (accountGeneration != _accountGeneration ||
          loadGeneration != _loadGeneration) {
        return;
      }
      profile = null;
      _loadedForUid = null;
      errorMessage = 'Profil gagal dimuat. Coba lagi.';
    } finally {
      if (accountGeneration == _accountGeneration &&
          loadGeneration == _loadGeneration) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> saveCurrentProfile(String uid, ProfileDetails details) async {
    if (isSaving ||
        uid.trim().isEmpty ||
        _activeUid != uid ||
        _loadedForUid != uid ||
        (_currentUid != null && _currentUid() != uid)) {
      return false;
    }
    final accountGeneration = _accountGeneration;
    isSaving = true;
    errorMessage = null;
    statusMessage = null;
    notifyListeners();

    try {
      await _repository.saveCurrentProfile(details);
      if (accountGeneration != _accountGeneration) return false;
      profile = details;
      _loadedForUid = uid;
      _attemptedUid = uid;
      statusMessage = 'Profil berhasil disimpan.';
      return true;
    } on ProfileRepositoryException catch (error, stackTrace) {
      AppLogger.warning(
        'profile.save.failed',
        error: error,
        stackTrace: stackTrace,
      );
      if (accountGeneration == _accountGeneration) {
        errorMessage = error.message;
      }
      return false;
    } on Object catch (error, stackTrace) {
      AppLogger.error(
        'profile.save.unexpected_failure',
        error: error,
        stackTrace: stackTrace,
      );
      if (accountGeneration == _accountGeneration) {
        errorMessage = 'Profil gagal disimpan. Coba lagi.';
      }
      return false;
    } finally {
      if (accountGeneration == _accountGeneration) {
        isSaving = false;
        notifyListeners();
      }
    }
  }

  void clear() {
    _accountGeneration++;
    _loadGeneration++;
    _activeUid = null;
    _loadedForUid = null;
    _attemptedUid = null;
    profile = null;
    isLoading = false;
    isSaving = false;
    errorMessage = null;
    statusMessage = null;
    notifyListeners();
  }
}
