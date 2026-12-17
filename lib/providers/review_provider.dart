import 'package:flutter/foundation.dart';

import '../core/logging/app_logger.dart';
import '../models/learning_models.dart';
import '../models/view_state.dart';
import '../services/review_repository.dart';

class ReviewProvider extends ChangeNotifier {
  ReviewProvider({required ReviewRepository repository})
      : _repository = repository;

  final ReviewRepository _repository;
  List<ReviewRecord> receivedReviews = const [];
  ViewState state = ViewState.idle;
  bool isSubmitting = false;
  String? errorMessage;
  String? successMessage;

  Future<void> loadReceived(String userId) async {
    state = ViewState.loading;
    errorMessage = null;
    notifyListeners();
    try {
      receivedReviews = await _repository.loadReceived(userId);
      state = receivedReviews.isEmpty ? ViewState.empty : ViewState.loaded;
    } on ReviewRepositoryException catch (error, stackTrace) {
      AppLogger.warning(
        'review.load.failed',
        error: error,
        stackTrace: stackTrace,
      );
      state = ViewState.error;
      errorMessage = error.message;
    } on Object catch (error, stackTrace) {
      AppLogger.error(
        'review.load.unexpected_failure',
        error: error,
        stackTrace: stackTrace,
      );
      state = ViewState.error;
      errorMessage = 'Review gagal dimuat. Coba lagi.';
    }
    notifyListeners();
  }

  Future<bool> hasSubmitted(String sessionId, String reviewerId) async {
    try {
      return await _repository.hasSubmitted(sessionId, reviewerId);
    } on Object catch (error, stackTrace) {
      AppLogger.warning(
        'review.existence_check.failed',
        error: error,
        stackTrace: stackTrace,
      );
      return false;
    }
  }

  Future<bool> submit({
    required String sessionId,
    required String reviewerId,
    required int rating,
    required String comment,
  }) async {
    if (isSubmitting) return false;
    isSubmitting = true;
    errorMessage = null;
    successMessage = null;
    notifyListeners();
    try {
      await _repository.submit(
        sessionId: sessionId,
        reviewerId: reviewerId,
        rating: rating,
        comment: comment,
      );
      successMessage = 'Review berhasil dikirim.';
      return true;
    } on ReviewRepositoryException catch (error, stackTrace) {
      AppLogger.warning(
        'review.submit.failed',
        error: error,
        stackTrace: stackTrace,
      );
      errorMessage = error.message;
      return false;
    } on Object catch (error, stackTrace) {
      AppLogger.error(
        'review.submit.unexpected_failure',
        error: error,
        stackTrace: stackTrace,
      );
      errorMessage = 'Review gagal dikirim. Coba lagi.';
      return false;
    } finally {
      isSubmitting = false;
      notifyListeners();
    }
  }
}
