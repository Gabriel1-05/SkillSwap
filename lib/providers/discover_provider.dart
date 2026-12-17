import 'package:flutter/foundation.dart';

import '../models/match_result.dart';
import '../models/profile_details.dart';
import '../models/user_model.dart';
import '../models/view_state.dart';
import '../services/discovery_repository.dart';
import '../services/matching_service.dart';

class DiscoverProvider extends ChangeNotifier {
  DiscoverProvider({
    MatchingService matchingService = const MatchingService(),
    DiscoveryRepository? repository,
  })  : _matchingService = matchingService,
        _repository = repository {
    loadRecommendations();
  }

  final MatchingService _matchingService;
  final DiscoveryRepository? _repository;
  UserModel _currentUser = demoUsers.first;
  UserModel get currentUser => _currentUser;

  List<MatchResult> matches = [];
  ViewState state = ViewState.idle;
  String? errorMessage;
  String? emptyMessage;
  String? _activeAccountKey;
  String? _activeUid;
  String _fallbackName = '';
  ProfileDetails? _activeProfile;
  bool _profileIsLoading = false;
  bool _profileHasError = false;
  int _loadGeneration = 0;

  void loadRecommendations() {
    _loadGeneration++;
    _activeAccountKey = 'demo';
    _activeUid = null;
    _activeProfile = null;
    _currentUser = demoUsers.first;
    state = ViewState.loading;
    matches = _matchingService.getRankedMatches(
      currentUser,
      demoUsers.skip(1).toList(),
    );
    state = matches.isEmpty ? ViewState.empty : ViewState.loaded;
    errorMessage = null;
    emptyMessage = null;
    notifyListeners();
  }

  Future<void> updateAccount({
    required String uid,
    required String fallbackName,
    required ProfileDetails? profile,
    required bool isProfileLoading,
    required bool hasProfileError,
    bool force = false,
  }) async {
    final profileKey = profile?.toEditableFields().toString() ?? 'no-profile';
    final accountKey =
        '$uid|$fallbackName|$isProfileLoading|$hasProfileError|$profileKey';
    if (!force && accountKey == _activeAccountKey) return;

    _activeAccountKey = accountKey;
    _activeUid = uid;
    _fallbackName = fallbackName;
    _activeProfile = profile;
    _profileIsLoading = isProfileLoading;
    _profileHasError = hasProfileError;
    final generation = ++_loadGeneration;
    _currentUser = _userFromProfile(uid, fallbackName, profile);
    matches = [];
    errorMessage = null;
    emptyMessage = null;

    if (profile == null) {
      if (isProfileLoading) {
        state = ViewState.loading;
      } else if (hasProfileError) {
        state = ViewState.error;
        errorMessage = 'Profil belum dapat dimuat. Coba lagi.';
      } else {
        state = ViewState.empty;
        emptyMessage = 'Lengkapi profil untuk mendapatkan rekomendasi.';
      }
      notifyListeners();
      return;
    }

    if (profile.teachSkillIds?.isEmpty != false ||
        profile.learnSkillIds?.isEmpty != false) {
      state = ViewState.empty;
      emptyMessage =
          'Tambahkan skill yang diajarkan dan dipelajari di profil Anda.';
      notifyListeners();
      return;
    }

    final repository = _repository;
    if (repository == null) {
      state = ViewState.error;
      errorMessage = 'Rekomendasi belum dapat dimuat. Coba lagi.';
      notifyListeners();
      return;
    }

    state = ViewState.loading;
    notifyListeners();
    try {
      final candidates = await repository.loadCandidates(
        excludingUid: uid,
        requiredSkills: profile.learnSkillIds,
      );
      if (generation != _loadGeneration) return;
      matches = _matchingService
          .getRankedMatches(currentUser, candidates)
          .toList(growable: false);
      state = matches.isEmpty ? ViewState.empty : ViewState.loaded;
      if (matches.isEmpty) {
        emptyMessage = 'Belum ada teman dengan skill yang cocok.';
      }
    } on DiscoveryRepositoryException catch (error) {
      if (generation != _loadGeneration) return;
      state = ViewState.error;
      errorMessage = error.message;
    } on Object {
      if (generation != _loadGeneration) return;
      state = ViewState.error;
      errorMessage = 'Rekomendasi belum dapat dimuat. Coba lagi.';
    }
    if (generation == _loadGeneration) notifyListeners();
  }

  Future<void> retry() {
    final uid = _activeUid;
    if (uid == null) {
      loadRecommendations();
      return Future<void>.value();
    }
    return updateAccount(
      uid: uid,
      fallbackName: _fallbackName,
      profile: _activeProfile,
      isProfileLoading: _profileIsLoading,
      hasProfileError: _profileHasError,
      force: true,
    );
  }

  UserModel _userFromProfile(
    String uid,
    String fallbackName,
    ProfileDetails? profile,
  ) =>
      UserModel(
        id: uid,
        name: profile?.name ?? fallbackName,
        university: profile?.university ?? '',
        major: profile?.major ?? '',
        teachSkillIds: profile?.teachSkillIds ?? const [],
        learnSkillIds: profile?.learnSkillIds ?? const [],
        availability: profile?.availability ?? const [],
        learningMode: profile?.learningMode ?? 'online',
        rating: profile?.rating ?? 0,
        ratingCount: profile?.ratingCount ?? 0,
      );
}

const demoUsers = <UserModel>[
  UserModel(
    id: 'seed_gabriel',
    name: 'Gabriel',
    university: 'Universitas Indonesia',
    major: 'Informatika',
    teachSkillIds: ['ui-ux', 'html-css'],
    learnSkillIds: ['python', 'data-science'],
    availability: [
      'mon_evening',
      'wed_evening',
      'sat_morning',
      'sat_afternoon',
      'sun_afternoon',
    ],
    learningMode: 'online',
    rating: 0,
    ratingCount: 0,
  ),
  UserModel(
    id: 'seed_andi',
    name: 'Andi Pratama',
    university: 'Universitas Indonesia',
    major: 'Sistem Informasi',
    teachSkillIds: ['python', 'data-science'],
    learnSkillIds: ['ui-ux'],
    availability: [
      'wed_evening',
      'fri_evening',
      'sat_afternoon',
      'sun_afternoon',
    ],
    learningMode: 'online',
    rating: 4.5,
    ratingCount: 4,
  ),
  UserModel(
    id: 'seed_sarah',
    name: 'Sarah',
    university: 'Universitas Indonesia',
    major: 'Ilmu Komunikasi',
    teachSkillIds: ['public-speaking'],
    learnSkillIds: ['photoshop'],
    availability: ['tue_evening', 'sat_afternoon'],
    learningMode: 'flexible',
    rating: 4.8,
    ratingCount: 5,
  ),
  UserModel(
    id: 'seed_kevin',
    name: 'Kevin',
    university: 'Universitas Indonesia',
    major: 'Desain Komunikasi Visual',
    teachSkillIds: ['photoshop'],
    learnSkillIds: ['public-speaking'],
    availability: ['tue_evening', 'sat_afternoon'],
    learningMode: 'offline',
    rating: 4.2,
    ratingCount: 3,
  ),
  UserModel(
    id: 'seed_dina',
    name: 'Dina',
    university: 'Universitas Indonesia',
    major: 'Sastra Inggris',
    teachSkillIds: ['english'],
    learnSkillIds: ['music-production'],
    availability: ['mon_afternoon', 'thu_evening'],
    learningMode: 'online',
    rating: 0,
    ratingCount: 0,
  ),
];
