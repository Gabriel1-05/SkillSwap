import 'package:flutter_test/flutter_test.dart';
import 'package:skillswap/core/utils/validators.dart';
import 'package:skillswap/models/profile_details.dart';
import 'package:skillswap/services/profile_repository.dart';

class _Identity implements ProfileIdentity {
  @override
  String? get uid => 'p11-test-user';

  @override
  String? get email => 'p11@example.test';

  @override
  String? get displayName => 'P11 Test';
}

class _DataSource implements ProfileDataSource {
  bool wasRead = false;
  Map<String, dynamic>? created;

  @override
  Future<Map<String, dynamic>?> getProfile(String uid) async {
    wasRead = true;
    return null;
  }

  @override
  Future<void> createProfile(String uid, Map<String, dynamic> profile) async {
    created = profile;
  }

  @override
  Future<void> updateProfile(String uid, Map<String, dynamic> fields) async {}
}

ProfileDetails _profile({
  List<String>? teachSkills,
  List<String>? learnSkills,
  List<String>? availability,
  String? learningMode,
}) =>
    ProfileDetails(
      name: 'P11 Learner',
      university: 'University Test',
      major: 'Computer Science',
      teachSkillIds: teachSkills ?? const [],
      learnSkillIds: learnSkills ?? const [],
      availability: availability ?? const [],
      learningMode: learningMode ?? 'online',
    );

FirestoreProfileRepository _repository(_DataSource source) =>
    FirestoreProfileRepository(dataSource: source, identity: _Identity());

void main() {
  group('P11 regression matrix', () {
    for (final skill in supportedSkillLabels.keys) {
      test('accepts supported teaching skill: $skill', () async {
        final source = _DataSource();
        await _repository(source).saveCurrentProfile(
          _profile(teachSkills: [skill]),
        );
        expect(source.created?['teachSkillIds'], [skill]);
      });

      test('accepts supported learning skill: $skill', () async {
        final source = _DataSource();
        await _repository(source).saveCurrentProfile(
          _profile(learnSkills: [skill]),
        );
        expect(source.created?['learnSkillIds'], [skill]);
      });
    }

    for (var index = 0; index < 25; index++) {
      final invalidSkill = 'unsupported-skill-$index';
      test('rejects unsupported teaching skill $index', () async {
        final source = _DataSource();
        await expectLater(
          _repository(source).saveCurrentProfile(
            _profile(teachSkills: [invalidSkill]),
          ),
          throwsA(isA<ProfileRepositoryException>()),
        );
        expect(source.wasRead, isFalse);
        expect(source.created, isNull);
      });

      test('rejects unsupported learning skill $index', () async {
        final source = _DataSource();
        await expectLater(
          _repository(source).saveCurrentProfile(
            _profile(learnSkills: [invalidSkill]),
          ),
          throwsA(isA<ProfileRepositoryException>()),
        );
        expect(source.wasRead, isFalse);
        expect(source.created, isNull);
      });
    }

    for (final slot in supportedAvailabilityLabels.keys) {
      test('accepts supported availability: $slot', () async {
        final source = _DataSource();
        await _repository(source).saveCurrentProfile(
          _profile(availability: [slot]),
        );
        expect(source.created?['availability'], [slot]);
      });
    }

    for (var index = 0; index < 15; index++) {
      final invalidSlot = 'unknown-day-period-$index';
      test('rejects unsupported availability $index', () async {
        final source = _DataSource();
        await expectLater(
          _repository(source).saveCurrentProfile(
            _profile(availability: [invalidSlot]),
          ),
          throwsA(isA<ProfileRepositoryException>()),
        );
        expect(source.created, isNull);
      });
    }

    for (final mode in supportedLearningModes) {
      test('accepts supported learning mode: $mode', () async {
        final source = _DataSource();
        await _repository(source).saveCurrentProfile(
          _profile(learningMode: mode),
        );
        expect(source.created?['learningMode'], mode);
      });
    }

    for (var index = 0; index < 10; index++) {
      final invalidMode = 'mode-$index';
      test('rejects unsupported learning mode $index', () async {
        final source = _DataSource();
        await expectLater(
          _repository(source).saveCurrentProfile(
            _profile(learningMode: invalidMode),
          ),
          throwsA(isA<ProfileRepositoryException>()),
        );
        expect(source.created, isNull);
      });
    }

    for (var length = 2; length <= 21; length++) {
      final name = 'N${List.filled(length - 1, 'a').join()}';
      test('accepts a profile name of length $length', () {
        expect(validateName(name), isNull);
      });
    }

    for (var length = 51; length <= 65; length++) {
      final name = List.filled(length, 'N').join();
      test('rejects a profile name of length $length', () {
        expect(validateName(name), isNotNull);
      });
    }

    for (final length in [2, 5, 10, 50, 100]) {
      final university = List.filled(length, 'U').join();
      test('accepts a university name of length $length', () {
        expect(validateUniversity(university), isNull);
      });
    }

    for (final length in [1, 101]) {
      final university = List.filled(length, 'U').join();
      test('rejects a university name of length $length', () {
        expect(validateUniversity(university), isNotNull);
      });
    }

    for (final length in [2, 80]) {
      final major = List.filled(length, 'M').join();
      test('accepts a major name of length $length', () {
        expect(validateMajor(major), isNull);
      });
    }

    test('rejects a major name above the maximum length', () {
      expect(validateMajor(List.filled(81, 'M').join()), isNotNull);
    });
  });
}
