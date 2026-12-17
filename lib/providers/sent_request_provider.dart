import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/logging/app_logger.dart';
import '../models/skill_swap_request_record.dart';
import '../models/view_state.dart';
import '../services/skill_swap_request_api.dart';

enum AppNotificationType {
  incomingRequest,
  requestAccepted,
  requestDeclined,
}

class AppNotification {
  const AppNotification({
    required this.type,
    required this.message,
  });

  final AppNotificationType type;
  final String message;
}

class SentRequestProvider extends ChangeNotifier {
  SentRequestProvider({required SkillSwapRequestApi api}) : _api = api;

  final SkillSwapRequestApi _api;
  List<SkillSwapRequestRecord> requests = [];
  List<SkillSwapRequestRecord> incomingRequests = [];
  ViewState state = ViewState.idle;
  bool isUpdating = false;
  String? errorMessage;
  String? actionError;
  int _loadGeneration = 0;

  String? _listeningUid;
  StreamSubscription<List<SkillSwapRequestRecord>>? _sentSub;
  StreamSubscription<List<SkillSwapRequestRecord>>? _incomingSub;
  bool _hasInitialSentSnapshot = false;
  bool _hasInitialIncomingSnapshot = false;
  final Map<String, String> _knownSentStatuses = {};
  final Set<String> _knownIncomingIds = {};
  final List<AppNotification> _notificationQueue = [];

  int get pendingIncomingCount =>
      incomingRequests.where((r) => r.status == 'pending').length;

  int get acceptedCount => [...requests, ...incomingRequests]
      .where((r) => r.status == 'accepted')
      .length;

  AppNotification? takeNextNotification() {
    if (_notificationQueue.isEmpty) return null;
    return _notificationQueue.removeAt(0);
  }

  void syncUser(String? userId) {
    final normalized = userId?.trim();
    final target =
        (normalized == null || normalized.isEmpty) ? null : normalized;
    if (target == _listeningUid) return;
    _stopListening();
    _listeningUid = target;
    if (target == null) {
      requests = [];
      incomingRequests = [];
      state = ViewState.idle;
      errorMessage = null;
      notifyListeners();
      return;
    }
    _startListening(target);
  }

  void _startListening(String userId) {
    _hasInitialSentSnapshot = false;
    _hasInitialIncomingSnapshot = false;
    _knownSentStatuses.clear();
    _knownIncomingIds.clear();

    _sentSub = _api.watchSentRequests(userId).listen(
      (records) {
        if (_listeningUid != userId) return;
        if (_hasInitialSentSnapshot) {
          for (final record in records) {
            final previous = _knownSentStatuses[record.id];
            if (previous == 'pending' && record.status == 'accepted') {
              _notificationQueue.add(
                const AppNotification(
                  type: AppNotificationType.requestAccepted,
                  message:
                      'Permintaan belajarmu diterima! Sekarang bisa jadwalkan sesi.',
                ),
              );
            } else if (previous == 'pending' && record.status == 'declined') {
              _notificationQueue.add(
                const AppNotification(
                  type: AppNotificationType.requestDeclined,
                  message: 'Permintaan belajarmu ditolak oleh partner.',
                ),
              );
            }
          }
        }
        _hasInitialSentSnapshot = true;
        _knownSentStatuses
          ..clear()
          ..addEntries(records.map((r) => MapEntry(r.id, r.status)));
        requests = records;
        if (state == ViewState.idle || state == ViewState.loading) {
          state = (requests.isEmpty && incomingRequests.isEmpty)
              ? ViewState.empty
              : ViewState.loaded;
        } else if (state == ViewState.empty || state == ViewState.loaded) {
          state = (requests.isEmpty && incomingRequests.isEmpty)
              ? ViewState.empty
              : ViewState.loaded;
        }
        notifyListeners();
      },
      onError: (Object error, StackTrace stackTrace) {
        AppLogger.warning(
          'sent_request.watch_sent.failed',
          error: error,
          stackTrace: stackTrace,
        );
        if (_listeningUid == userId) {
          state = ViewState.error;
          errorMessage =
              'Permintaan gagal dimuat. Periksa koneksi lalu coba lagi.';
          notifyListeners();
        }
      },
    );

    _incomingSub = _api.watchIncomingRequests(userId).listen(
      (records) {
        if (_listeningUid != userId) return;
        if (_hasInitialIncomingSnapshot) {
          final hasNewPending = records.any(
            (r) => r.status == 'pending' && !_knownIncomingIds.contains(r.id),
          );
          if (hasNewPending) {
            _notificationQueue.add(
              const AppNotification(
                type: AppNotificationType.incomingRequest,
                message: 'Ada permintaan belajar baru masuk!',
              ),
            );
          }
        }
        _hasInitialIncomingSnapshot = true;
        _knownIncomingIds
          ..clear()
          ..addAll(records.map((r) => r.id));
        incomingRequests = records;
        if (state == ViewState.idle ||
            state == ViewState.loading ||
            state == ViewState.empty ||
            state == ViewState.loaded) {
          state = (requests.isEmpty && incomingRequests.isEmpty)
              ? ViewState.empty
              : ViewState.loaded;
        }
        notifyListeners();
      },
      onError: (Object error, StackTrace stackTrace) {
        AppLogger.warning(
          'sent_request.watch_incoming.failed',
          error: error,
          stackTrace: stackTrace,
        );
        if (_listeningUid == userId) {
          state = ViewState.error;
          errorMessage =
              'Permintaan gagal dimuat. Periksa koneksi lalu coba lagi.';
          notifyListeners();
        }
      },
    );
  }

  void retry() {
    final userId = _listeningUid;
    if (userId == null) return;
    _stopListening();
    _listeningUid = null;
    syncUser(userId);
  }

  void _stopListening() {
    unawaited(_sentSub?.cancel());
    unawaited(_incomingSub?.cancel());
    _sentSub = null;
    _incomingSub = null;
    _notificationQueue.clear();
  }

  @override
  void dispose() {
    _stopListening();
    super.dispose();
  }

  Future<void> load(String? userId) async {
    final generation = ++_loadGeneration;
    if (userId == null || userId.trim().isEmpty) {
      requests = [];
      incomingRequests = [];
      state = ViewState.error;
      errorMessage = 'Masuk dengan akun Firebase untuk memuat request.';
      notifyListeners();
      return;
    }
    requests = [];
    incomingRequests = [];
    state = ViewState.loading;
    errorMessage = null;
    actionError = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _api.getSentRequests(userId),
        _api.getIncomingRequests(userId),
      ]);
      if (generation != _loadGeneration) return;
      requests = results[0];
      incomingRequests = results[1];
      _knownSentStatuses
        ..clear()
        ..addEntries(requests.map((r) => MapEntry(r.id, r.status)));
      _knownIncomingIds
        ..clear()
        ..addAll(incomingRequests.map((r) => r.id));
      state = (requests.isEmpty && incomingRequests.isEmpty)
          ? ViewState.empty
          : ViewState.loaded;
    } on FormatException catch (error, stackTrace) {
      if (generation != _loadGeneration) return;
      AppLogger.warning(
        'sent_request.load.invalid_data',
        error: error,
        stackTrace: stackTrace,
      );
      state = ViewState.error;
      errorMessage = 'Data dari backend tidak valid: ${error.message}';
    } on SkillSwapRequestApiException catch (error, stackTrace) {
      if (generation != _loadGeneration) return;
      AppLogger.warning(
        'sent_request.load.failed',
        error: error,
        stackTrace: stackTrace,
      );
      state = ViewState.error;
      errorMessage = error.message;
    } catch (error, stackTrace) {
      if (generation != _loadGeneration) return;
      AppLogger.error(
        'sent_request.load.unexpected_failure',
        error: error,
        stackTrace: stackTrace,
      );
      state = ViewState.error;
      errorMessage = 'Request gagal dimuat. Coba lagi.';
    }
    if (generation == _loadGeneration) notifyListeners();
  }

  Future<bool> updateStatus({
    required String requestId,
    required String status,
    required String currentUserId,
  }) async {
    if (isUpdating) return false;
    isUpdating = true;
    actionError = null;
    notifyListeners();
    try {
      await _api.updateRequestStatus(requestId: requestId, status: status);
      await load(currentUserId);
      return true;
    } on SkillSwapRequestApiException catch (error, stackTrace) {
      AppLogger.warning(
        'sent_request.update_status.failed',
        error: error,
        stackTrace: stackTrace,
      );
      actionError = error.message;
      return false;
    } catch (error, stackTrace) {
      AppLogger.error(
        'sent_request.update_status.unexpected_failure',
        error: error,
        stackTrace: stackTrace,
      );
      actionError = 'Status permintaan gagal diperbarui.';
      return false;
    } finally {
      isUpdating = false;
      notifyListeners();
    }
  }
}
