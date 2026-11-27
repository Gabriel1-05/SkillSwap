import 'package:flutter/foundation.dart';

import '../core/logging/app_logger.dart';
import '../models/view_state.dart';
import '../models/workflow_models.dart';
import '../services/location_capture_service.dart';
import '../services/skill_swap_repository.dart';

class BookingProvider extends ChangeNotifier {
  BookingProvider({
    required SkillSwapRepository repository,
    LocationCaptureService locationService =
        const GeolocatorLocationCaptureService(),
    Future<List<AcceptedSkillSwap>> Function()? acceptedSwapsLoader,
  })  : _repository = repository,
        _locationService = locationService,
        _acceptedSwapsLoader = acceptedSwapsLoader;

  final SkillSwapRepository _repository;
  final LocationCaptureService _locationService;
  final Future<List<AcceptedSkillSwap>> Function()? _acceptedSwapsLoader;
  List<AcceptedSkillSwap> acceptedSkillSwaps = [];
  ViewState state = ViewState.idle;
  bool isSubmitting = false;
  bool isCapturingLocation = false;
  CapturedLocation? capturedLocation;
  String? errorMessage;
  String? submitError;
  String? locationErrorMessage;
  bool didSubmit = false;
  int _acceptedSwapsLoadGeneration = 0;

  Future<void> captureCurrentLocation() async {
    if (isCapturingLocation || isSubmitting) return;
    isCapturingLocation = true;
    locationErrorMessage = null;
    notifyListeners();
    try {
      capturedLocation = await _locationService.capture();
    } on LocationCaptureException catch (error, stackTrace) {
      AppLogger.warning(
        'booking.location.capture_failed',
        error: error,
        stackTrace: stackTrace,
      );
      locationErrorMessage = error.message;
    } on Object catch (error, stackTrace) {
      AppLogger.error(
        'booking.location.capture_unexpected_failure',
        error: error,
        stackTrace: stackTrace,
      );
      locationErrorMessage = 'Lokasi gagal didapat. Silakan coba lagi.';
    } finally {
      isCapturingLocation = false;
      notifyListeners();
    }
  }

  void clearCapturedLocation() {
    capturedLocation = null;
    locationErrorMessage = null;
    notifyListeners();
  }

  Future<void> loadAcceptedSkillSwaps() async {
    final generation = ++_acceptedSwapsLoadGeneration;
    state = ViewState.loading;
    errorMessage = null;
    notifyListeners();
    try {
      final loadedSwaps = await (_acceptedSwapsLoader?.call() ??
          _repository.getAcceptedSkillSwaps());
      if (generation != _acceptedSwapsLoadGeneration) return;
      acceptedSkillSwaps = loadedSwaps;
      state = acceptedSkillSwaps.isEmpty ? ViewState.empty : ViewState.loaded;
    } catch (error, stackTrace) {
      if (generation != _acceptedSwapsLoadGeneration) return;
      AppLogger.error(
        'booking.accepted.load_failed',
        error: error,
        stackTrace: stackTrace,
      );
      state = ViewState.error;
      errorMessage = 'Permintaan diterima belum dapat dimuat.';
    }
    if (generation == _acceptedSwapsLoadGeneration) notifyListeners();
  }

  Future<bool> submitBooking(SessionBookingDraft booking) async {
    if (isSubmitting) return false;
    isSubmitting = true;
    submitError = null;
    didSubmit = false;
    notifyListeners();
    try {
      await _repository.createBooking(booking);
      didSubmit = true;
      return true;
    } catch (error, stackTrace) {
      AppLogger.error(
        'booking.submit.failed',
        error: error,
        stackTrace: stackTrace,
      );
      submitError = error is FormatException
          ? error.message
          : 'Jadwal sesi gagal disimpan. Silakan coba lagi.';
      return false;
    } finally {
      isSubmitting = false;
      notifyListeners();
    }
  }
}
