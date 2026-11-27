import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/logging/app_logger.dart';
import '../services/local_storage_service.dart';
import '../services/profile_photo_service.dart';

class ProfilePhotoProvider extends ChangeNotifier {
  ProfilePhotoProvider({
    required LocalStorageService storage,
    required ProfilePhotoPicker picker,
  })  : _storage = storage,
        _picker = picker;

  static const _storageKey = 'profile_photo_jpeg_base64';
  static const _maxPhotoBytes = 256 * 1024;

  final LocalStorageService _storage;
  final ProfilePhotoPicker _picker;

  String? _activeUserId;
  int _operationGeneration = 0;
  Uint8List? photoBytes;
  bool isLoading = false;
  String? errorMessage;
  String? statusMessage;

  bool isActiveForUser(String? userId) {
    final normalizedUserId = userId?.trim();
    final requestedUserId = normalizedUserId == null || normalizedUserId.isEmpty
        ? null
        : normalizedUserId;
    return _activeUserId == requestedUserId;
  }

  Future<void> load() => loadForUser(_activeUserId);

  /// Loads a separate local photo for each signed-in account. A null user id
  /// keeps the existing guest photo key for users who have not signed in.
  Future<void> loadForUser(String? userId) async {
    final normalizedUserId = userId?.trim();
    _activeUserId = normalizedUserId == null || normalizedUserId.isEmpty
        ? null
        : normalizedUserId;
    final generation = ++_operationGeneration;
    final storageKey = _storageKeyFor(_activeUserId);
    isLoading = true;
    errorMessage = null;
    statusMessage = null;
    photoBytes = null;
    notifyListeners();
    try {
      final encoded = _storage.getString(storageKey);
      if (encoded == null) return;
      final maximumEncodedLength = ((_maxPhotoBytes + 2) ~/ 3) * 4;
      if (encoded.length > maximumEncodedLength) {
        throw const FormatException('Ukuran foto profil melebihi batas.');
      }
      final decoded = base64Decode(encoded);
      if (decoded.lengthInBytes > _maxPhotoBytes) {
        throw const FormatException('Ukuran foto profil melebihi batas.');
      }
      if (generation == _operationGeneration) photoBytes = decoded;
    } on FormatException catch (error, stackTrace) {
      if (generation != _operationGeneration) return;
      AppLogger.warning(
        'profile_photo.load.invalid_data',
        error: error,
        stackTrace: stackTrace,
      );
      errorMessage = 'Foto profil lokal tidak valid: ${error.message}';
    } on Object catch (error, stackTrace) {
      if (generation != _operationGeneration) return;
      AppLogger.error(
        'profile_photo.load.failed',
        error: error,
        stackTrace: stackTrace,
      );
      errorMessage = 'Foto profil gagal dimuat. Coba lagi.';
    } finally {
      if (generation == _operationGeneration) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> capture() async {
    if (isLoading) return false;
    final generation = _operationGeneration;
    final storageKey = _storageKeyFor(_activeUserId);
    isLoading = true;
    errorMessage = null;
    statusMessage = null;
    notifyListeners();
    try {
      final image = await _picker.capture();
      if (generation != _operationGeneration) return false;
      if (image == null) {
        statusMessage = 'Pemilihan foto dibatalkan; foto tidak diubah.';
        return false;
      }
      if (image.lengthInBytes > _maxPhotoBytes) {
        errorMessage =
            'Foto terlalu besar. Ambil ulang dengan resolusi lebih kecil.';
        return false;
      }
      await _storage.setString(storageKey, base64Encode(image));
      if (generation != _operationGeneration) return false;
      photoBytes = Uint8List.fromList(image);
      statusMessage = 'Foto profil berhasil disimpan di perangkat ini.';
      return true;
    } on PlatformException catch (error, stackTrace) {
      if (generation != _operationGeneration) return false;
      AppLogger.warning(
        'profile_photo.capture.platform_failed',
        error: error,
        stackTrace: stackTrace,
      );
      errorMessage = switch (error.code) {
        'camera_access_denied' ||
        'cameraPermission' =>
          'Izin kamera ditolak. Izinkan kamera di pengaturan browser/perangkat lalu coba lagi.',
        _ => 'Kamera tidak dapat digunakan. Periksa izin lalu coba lagi.',
      };
      return false;
    } on Object catch (error, stackTrace) {
      if (generation != _operationGeneration) return false;
      AppLogger.error(
        'profile_photo.capture.failed',
        error: error,
        stackTrace: stackTrace,
      );
      errorMessage = 'Foto profil gagal disimpan. Coba lagi.';
      return false;
    } finally {
      if (generation == _operationGeneration) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> removePhoto() async {
    if (isLoading) return;
    final generation = _operationGeneration;
    final storageKey = _storageKeyFor(_activeUserId);
    isLoading = true;
    errorMessage = null;
    statusMessage = null;
    notifyListeners();
    try {
      await _storage.remove(storageKey);
      if (generation != _operationGeneration) return;
      photoBytes = null;
      statusMessage = 'Foto profil lokal berhasil dihapus.';
    } on Object catch (error, stackTrace) {
      if (generation != _operationGeneration) return;
      AppLogger.error(
        'profile_photo.remove.failed',
        error: error,
        stackTrace: stackTrace,
      );
      errorMessage = 'Foto profil gagal dihapus. Coba lagi.';
    } finally {
      if (generation == _operationGeneration) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  String _storageKeyFor(String? userId) =>
      userId == null ? _storageKey : '${_storageKey}_$userId';
}
