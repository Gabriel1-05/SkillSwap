/// ============================================================
/// LOCAL DATA PROVIDER — State Management untuk Local Persistence
/// ============================================================
/// Provider ini mengelola state operasi CRUD pada data lokal.
/// Digunakan oleh halaman Riwayat untuk membaca, mengedit, dan
/// menghapus data request & booking yang tersimpan secara lokal.
///
/// Lokasi kode:  lib/providers/local_data_provider.dart
/// ============================================================
library;

import 'package:flutter/foundation.dart';

import '../core/logging/app_logger.dart';
import '../models/workflow_models.dart';
import '../services/skill_swap_repository.dart';

class LocalDataProvider extends ChangeNotifier {
  LocalDataProvider({
    required SkillSwapRepository repository,
    String? Function()? currentUserId,
  })  : _repository = repository,
        _currentUserId = currentUserId;

  final SkillSwapRepository _repository;
  final String? Function()? _currentUserId;

  List<SkillSwapRequestDraft> requests = [];
  List<SessionBookingDraft> bookings = [];
  bool isLoading = false;
  String? errorMessage;
  String? successMessage;
  int _loadGeneration = 0;
  String? _activeUserId;
  bool _hasActiveUserScope = false;

  bool isScopedToUser(String? userId) =>
      _hasActiveUserScope && _activeUserId == _normalizeUserId(userId);

  // ===== READ =====
  /// Memuat semua data request & booking dari local storage.
  Future<void> loadAll() async {
    final userId = _normalizeUserId(_currentUserId?.call());
    final generation = ++_loadGeneration;
    if (!_hasActiveUserScope || _activeUserId != userId) {
      _activeUserId = userId;
      _hasActiveUserScope = true;
      requests = [];
      bookings = [];
    }
    isLoading = true;
    errorMessage = null;
    successMessage = null;
    notifyListeners();
    try {
      final loadedRequests = await _repository.getCreatedRequests();
      if (!_isCurrentLoad(generation, userId)) return;
      final loadedBookings = await _repository.getCreatedBookings();
      if (!_isCurrentLoad(generation, userId)) return;
      requests = loadedRequests;
      bookings = loadedBookings;
    } catch (error, stackTrace) {
      if (!_isCurrentLoad(generation, userId)) return;
      AppLogger.error(
        'local_data.load.failed',
        error: error,
        stackTrace: stackTrace,
      );
      errorMessage = 'Data lokal gagal dimuat. Coba lagi.';
    } finally {
      if (generation == _loadGeneration) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  // ===== UPDATE =====
  /// Memperbarui request pada index tertentu.
  Future<void> updateRequest(int index, SkillSwapRequestDraft request) =>
      _runMutation(
        () => _repository.updateRequest(index, request),
        'Permintaan gagal diperbarui',
        'Permintaan berhasil diperbarui.',
      );

  /// Memperbarui booking pada index tertentu.
  Future<void> updateBooking(int index, SessionBookingDraft booking) =>
      _runMutation(
        () => _repository.updateBooking(index, booking),
        'Booking gagal diperbarui',
        'Booking berhasil diperbarui.',
      );

  // ===== DELETE =====
  /// Menghapus request pada index tertentu.
  Future<void> deleteRequest(int index) => _runMutation(
        () => _repository.deleteRequest(index),
        'Permintaan gagal dihapus',
        'Permintaan berhasil dihapus.',
      );

  /// Menghapus booking pada index tertentu.
  Future<void> deleteBooking(int index) => _runMutation(
        () => _repository.deleteBooking(index),
        'Booking gagal dihapus',
        'Booking berhasil dihapus.',
      );

  // ===== CLEAR ALL =====
  /// Menghapus seluruh data lokal (reset).
  Future<void> clearAllData() => _runMutation(
        _repository.clearAllData,
        'Data lokal gagal dihapus',
        'Semua data lokal berhasil dihapus.',
      );

  Future<void> _runMutation(
    Future<void> Function() mutation,
    String failureMessage,
    String successMessage,
  ) async {
    final userId = _normalizeUserId(_currentUserId?.call());
    if (!isScopedToUser(userId)) {
      await loadAll();
      if (!isScopedToUser(userId)) return;
    }
    if (_currentUserId != null &&
        _normalizeUserId(_currentUserId()) != userId) {
      return;
    }
    errorMessage = null;
    String? mutationError;
    try {
      await mutation();
    } catch (error, stackTrace) {
      AppLogger.error(
        'local_data.mutation.failed',
        error: error,
        stackTrace: stackTrace,
      );
      mutationError = '$failureMessage. Coba lagi.';
    }
    await loadAll();
    if (_normalizeUserId(_currentUserId?.call()) != userId) return;
    if (mutationError != null) {
      errorMessage = mutationError;
      notifyListeners();
    } else if (errorMessage == null) {
      this.successMessage = successMessage;
      notifyListeners();
    }
  }

  bool _isCurrentLoad(int generation, String? userId) =>
      generation == _loadGeneration &&
      (_currentUserId == null || _normalizeUserId(_currentUserId()) == userId);

  String? _normalizeUserId(String? userId) {
    final normalized = userId?.trim();
    return normalized == null || normalized.isEmpty ? null : normalized;
  }
}
