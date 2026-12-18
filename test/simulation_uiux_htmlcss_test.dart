import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:skillswap/models/profile_details.dart';
import 'package:skillswap/models/user_model.dart';
import 'package:skillswap/models/view_state.dart';
import 'package:skillswap/providers/discover_provider.dart';
import 'package:skillswap/services/discovery_repository.dart';
import 'package:skillswap/services/matching_service.dart';
import 'package:skillswap/widgets/profile_form.dart';

class _SimulatedFirestoreDiscoveryRepository implements DiscoveryRepository {
  _SimulatedFirestoreDiscoveryRepository(this.publicProfiles);

  final List<UserModel> publicProfiles;

  @override
  Future<List<UserModel>> loadCandidates({
    String? excludingUid,
    List<String>? requiredSkills,
  }) async {
    final skills = requiredSkills?.toSet() ?? const <String>{};
    if (skills.isEmpty || skills.length > 10) return const [];
    // Simulates Firestore:
    // .collection('public_profiles').where('teachSkillIds', arrayContainsAny: skills)
    return publicProfiles
        .where((p) =>
            p.id != excludingUid &&
            p.teachSkillIds.isNotEmpty &&
            p.teachSkillIds.any(skills.contains))
        .toList(growable: false);
  }
}

void main() {
  testWidgets(
      'Simulation: User picks learn UI/UX & teach HTML/CSS in ProfileForm and checks visibility in DiscoverProvider',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    ProfileDetails? savedProfile;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProfileForm(
            initialProfile: const ProfileDetails(
              name: 'Budi',
              university: 'Universitas Indonesia',
              major: 'Informatika',
              year: 2024,
              teachSkillIds: [],
              learnSkillIds: [],
              availability: ['sat_morning'],
              learningMode: 'online',
            ),
            isSaving: false,
            onSave: (details) async {
              savedProfile = details;
              return true;
            },
          ),
        ),
      ),
    );

    // 1. User selects HTML/CSS under "Skill yang bisa diajarkan" (first Chip)
    //    and UI/UX under "Skill yang ingin dipelajari" (second Chip).
    final htmlCssTeachChip = find.widgetWithText(FilterChip, 'HTML/CSS').first;
    final uiUxLearnChip = find.widgetWithText(FilterChip, 'UI/UX').at(1);
    await tester.ensureVisible(htmlCssTeachChip);
    await tester.tap(htmlCssTeachChip);
    await tester.pump();
    await tester.ensureVisible(uiUxLearnChip);
    await tester.tap(uiUxLearnChip);
    await tester.pump();

    final saveBtn = find.widgetWithText(FilledButton, 'Simpan profil');
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(savedProfile, isNotNull);
    expect(savedProfile!.teachSkillIds, ['html-css']);
    expect(savedProfile!.learnSkillIds, ['ui-ux']);
    expect(savedProfile!.isComplete, isTrue);

    // 2. Simulate public_profiles in Firestore:
    //    - Sinta teaches UI/UX and wants to learn HTML/CSS (two-way match!)
    //    - Raka teaches UI/UX and wants to learn Python (one-way match)
    //    - Dina teaches Python and wants Music Production (no match)
    final publicProfiles = <UserModel>[
      UserModel.fromPublicProfile('uid_budi', savedProfile!.toPublicDocument(uid: 'uid_budi')),
      const UserModel(
        id: 'uid_sinta',
        name: 'Sinta Wijaya',
        university: 'Universitas Indonesia',
        major: 'DKV',
        teachSkillIds: ['ui-ux'],
        learnSkillIds: ['html-css'],
        availability: ['sat_morning'],
        learningMode: 'online',
        rating: 4.8,
        ratingCount: 5,
      ),
      const UserModel(
        id: 'uid_raka',
        name: 'Raka Pratama',
        university: 'ITB',
        major: 'Desain',
        teachSkillIds: ['ui-ux'],
        learnSkillIds: ['python'],
        availability: [],
        learningMode: 'offline',
        rating: 0,
        ratingCount: 0,
      ),
      const UserModel(
        id: 'uid_dina',
        name: 'Dina',
        university: 'UI',
        major: 'Sastra',
        teachSkillIds: ['python'],
        learnSkillIds: ['music-production'],
        availability: ['sat_morning'],
        learningMode: 'online',
        rating: 0,
        ratingCount: 0,
      ),
    ];

    // Perspektif A: Budi (teach: html-css, learn: ui-ux) logs in
    final repo = _SimulatedFirestoreDiscoveryRepository(publicProfiles);
    final providerForBudi = DiscoverProvider(
      matchingService: const MatchingService(),
      repository: repo,
    );

    await providerForBudi.updateAccount(
      uid: 'uid_budi',
      fallbackName: 'Budi',
      profile: savedProfile,
      isProfileLoading: false,
      hasProfileError: false,
    );

    expect(providerForBudi.state, ViewState.loaded);
    expect(providerForBudi.matches.map((m) => m.user.name).toList(), ['Sinta Wijaya', 'Raka Pratama']);
    expect(providerForBudi.matches.first.isTwoWay, isTrue);
    expect(providerForBudi.matches.first.displayPercent, 100);
    expect(providerForBudi.matches.last.isTwoWay, isFalse);
    expect(providerForBudi.matches.last.displayPercent, 50);

    // Perspektif B: Sinta (teach: ui-ux, learn: html-css) logs in -> DOES Budi appear?
    final sintaProfile = const ProfileDetails(
      name: 'Sinta Wijaya',
      university: 'Universitas Indonesia',
      major: 'DKV',
      year: 2023,
      teachSkillIds: ['ui-ux'],
      learnSkillIds: ['html-css'],
      availability: ['sat_morning'],
      learningMode: 'online',
    );
    final providerForSinta = DiscoverProvider(
      matchingService: const MatchingService(),
      repository: repo,
    );
    await providerForSinta.updateAccount(
      uid: 'uid_sinta',
      fallbackName: 'Sinta Wijaya',
      profile: sintaProfile,
      isProfileLoading: false,
      hasProfileError: false,
    );

    expect(providerForSinta.state, ViewState.loaded);
    expect(providerForSinta.matches.map((m) => m.user.name).toList(), ['Budi']);
    expect(providerForSinta.matches.first.isTwoWay, isTrue);
    expect(providerForSinta.matches.first.displayPercent, 95); // 50 + 20 + 15 + 10 + 0 (no rating yet)

    // Perspektif C: User with learn ['ui-ux'] when NO candidate in Firestore teaches ui-ux
    final emptyRepo = _SimulatedFirestoreDiscoveryRepository([
      UserModel.fromPublicProfile('uid_budi', savedProfile!.toPublicDocument(uid: 'uid_budi')),
      publicProfiles.last, // Dina teaches python only
    ]);
    final providerEmpty = DiscoverProvider(
      matchingService: const MatchingService(),
      repository: emptyRepo,
    );
    await providerEmpty.updateAccount(
      uid: 'uid_budi',
      fallbackName: 'Budi',
      profile: savedProfile,
      isProfileLoading: false,
      hasProfileError: false,
    );

    expect(providerEmpty.state, ViewState.empty);
    expect(providerEmpty.matches, isEmpty);
    expect(providerEmpty.emptyMessage, 'Belum ada teman dengan skill yang cocok.');
  });
}
