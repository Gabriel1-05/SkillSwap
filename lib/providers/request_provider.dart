import 'package:flutter/foundation.dart';

import '../core/logging/app_logger.dart';
import '../models/view_state.dart';
import '../models/workflow_models.dart';
import '../services/skill_swap_request_api.dart';
import '../services/skill_swap_repository.dart';

class RequestProvider extends ChangeNotifier {
  RequestProvider({
    required SkillSwapRepository repository,
    SkillSwapRequestApi? requestApi,
    Future<List<RequestCandidate>> Function()? candidateLoader,
  })  : _repository = repository,
        _requestApi = requestApi,
        _candidateLoader = candidateLoader;

  final SkillSwapRepository _repository;
  final SkillSwapRequestApi? _requestApi;
  final Future<List<RequestCandidate>> Function()? _candidateLoader;
  bool get requiresAuthentication => _requestApi != null;
  SkillSwapRequestApi? get requestApi => _requestApi;
  List<RequestCandidate> candidates = [];
  ViewState state = ViewState.idle;
  bool isSubmitting = false;
  String? errorMessage;
  String? submitError;
  bool didSubmit = false;
  int _candidateLoadGeneration = 0;

  Future<void> loadCandidates() async {
    final generation = ++_candidateLoadGeneration;
    state = ViewState.loading;
    errorMessage = null;
    notifyListeners();
    try {
      final loadedCandidates = await (_candidateLoader?.call() ??
          _repository.getRequestCandidates());
      if (generation != _candidateLoadGeneration) return;
      candidates = loadedCandidates;
      state = candidates.isEmpty ? ViewState.empty : ViewState.loaded;
    } catch (error, stackTrace) {
      if (generation != _candidateLoadGeneration) return;
      AppLogger.error(
        'request.candidates.load_failed',
        error: error,
        stackTrace: stackTrace,
      );
      state = ViewState.error;
      errorMessage = 'Rekomendasi belum dapat dimuat.';
    }
    if (generation == _candidateLoadGeneration) notifyListeners();
  }

  Future<bool> submitRequest(
    SkillSwapRequestDraft request, {
    String? senderId,
  }) async {
    if (isSubmitting) return false;
    isSubmitting = true;
    submitError = null;
    didSubmit = false;
    notifyListeners();
    try {
      final requestApi = _requestApi;
      if (requestApi == null) {
        await _repository.createRequest(request);
      } else {
        await requestApi.createRequest(
            senderId: senderId ?? '', request: request);
      }
      didSubmit = true;
      return true;
    } on SkillSwapRequestApiException catch (error, stackTrace) {
      AppLogger.warning(
        'request.submit.failed',
        error: error,
        stackTrace: stackTrace,
      );
      submitError = error.message;
      return false;
    } on FormatException catch (error, stackTrace) {
      AppLogger.warning(
        'request.submit.invalid_data',
        error: error,
        stackTrace: stackTrace,
      );
      submitError = error.message;
      return false;
    } catch (error, stackTrace) {
      AppLogger.error(
        'request.submit.unexpected_failure',
        error: error,
        stackTrace: stackTrace,
      );
      submitError = 'Permintaan gagal dikirim. Silakan coba lagi.';
      return false;
    } finally {
      isSubmitting = false;
      notifyListeners();
    }
  }
}
