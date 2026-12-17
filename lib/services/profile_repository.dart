import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/utils/validators.dart';
import '../models/profile_details.dart'
    show
        ProfileDetails,
        supportedAvailabilityLabels,
        supportedLearningModes,
        supportedSkillLabels;

abstract interface class ProfileRepository {
  Future<ProfileDetails> loadCurrentProfile();
  Future<void> saveCurrentProfile(ProfileDetails profile);
}

abstract interface class ProfileDataSource {
  Future<Map<String, dynamic>?> getProfile(String uid);
  Future<void> createProfile(String uid, Map<String, dynamic> profile);
  Future<void> updateProfile(String uid, Map<String, dynamic> fields);
}

abstract interface class PublicProfileDataSource {
  Future<void> savePublicProfile(String uid, Map<String, dynamic> profile);
}

abstract interface class ProfileIdentity {
  String? get uid;
  String? get email;
  String? get displayName;
}

class FirebaseProfileIdentity implements ProfileIdentity {
  FirebaseProfileIdentity(this._auth);

  final FirebaseAuth _auth;

  @override
  String? get uid => _auth.currentUser?.uid;

  @override
  String? get email => _auth.currentUser?.email;

  @override
  String? get displayName => _auth.currentUser?.displayName;
}

class ProfileRepositoryException implements Exception {
  const ProfileRepositoryException(this.message);

  final String message;

  @override
  String toString() => message;
}

class FirestoreProfileDataSource
    implements ProfileDataSource, PublicProfileDataSource {
  FirestoreProfileDataSource(this._firestore);

  final FirebaseFirestore _firestore;

  @override
  Future<Map<String, dynamic>?> getProfile(String uid) async {
    try {
      final snapshot = await _firestore.collection('users').doc(uid).get();
      return snapshot.data();
    } on FirebaseException catch (error) {
      throw ProfileRepositoryException(_messageFor(error, writing: false));
    }
  }

  @override
  Future<void> createProfile(String uid, Map<String, dynamic> profile) async {
    try {
      await _firestore.collection('users').doc(uid).set(profile);
    } on FirebaseException catch (error) {
      throw ProfileRepositoryException(_messageFor(error, writing: true));
    }
  }

  @override
  Future<void> updateProfile(String uid, Map<String, dynamic> fields) async {
    try {
      await _firestore.collection('users').doc(uid).update(fields);
    } on FirebaseException catch (error) {
      throw ProfileRepositoryException(_messageFor(error, writing: true));
    }
  }

  @override
  Future<void> savePublicProfile(
    String uid,
    Map<String, dynamic> profile,
  ) async {
    try {
      final ref = _firestore.collection('public_profiles').doc(uid);
      final existing = await ref.get();
      if (existing.exists) {
        final current = existing.data() ?? const <String, dynamic>{};
        final fields = <String, dynamic>{...profile};
        if (!current.containsKey('rating')) fields['rating'] = 0;
        if (!current.containsKey('ratingCount')) fields['ratingCount'] = 0;
        if (!current.containsKey('ratingSum')) fields['ratingSum'] = 0;
        await ref.update(fields);
      } else {
        await ref.set({
          ...profile,
          'rating': 0,
          'ratingCount': 0,
          'ratingSum': 0,
        });
      }
    } on FirebaseException catch (error) {
      throw ProfileRepositoryException(_messageFor(error, writing: true));
    }
  }

  String _messageFor(FirebaseException error, {required bool writing}) {
    if (error.code == 'permission-denied' || error.code == 'unauthenticated') {
      return 'Anda tidak memiliki akses ke profil ini.';
    }
    if (error.code == 'unavailable' || error.code == 'deadline-exceeded') {
      return 'Koneksi ke server bermasalah. Coba lagi saat jaringan tersedia.';
    }
    return writing ? 'Profil gagal disimpan.' : 'Profil gagal dimuat.';
  }
}

class FirestoreProfileRepository implements ProfileRepository {
  FirestoreProfileRepository({
    required ProfileDataSource dataSource,
    required ProfileIdentity identity,
  })  : _dataSource = dataSource,
        _identity = identity;

  final ProfileDataSource _dataSource;
  final ProfileIdentity _identity;

  @override
  Future<ProfileDetails> loadCurrentProfile() async {
    final uid = _requireSignedInUser();
    try {
      final data = await _dataSource.getProfile(uid);
      if (data == null) return _newProfileDefaults();
      if (data['id'] != uid) {
        throw const FormatException('ID profil tidak cocok dengan akun.');
      }
      return ProfileDetails.fromMap(data);
    } on ProfileRepositoryException {
      rethrow;
    } on FormatException {
      throw const ProfileRepositoryException(
        'Data profil tidak lengkap. Periksa kembali data profil Anda.',
      );
    } on Object {
      throw const ProfileRepositoryException('Profil gagal dimuat.');
    }
  }

  @override
  Future<void> saveCurrentProfile(ProfileDetails profile) async {
    _validate(profile);
    final uid = _requireSignedInUser();
    final email = _identity.email?.trim();
    if (email == null || email.isEmpty) {
      throw const ProfileRepositoryException(
        'Akun Firebase perlu memiliki email untuk menyimpan profil.',
      );
    }

    try {
      final existing = await _dataSource.getProfile(uid);
      if (existing == null) {
        await _dataSource.createProfile(
          uid,
          profile.toNewDocument(uid: uid, email: email),
        );
      } else {
        await _dataSource.updateProfile(uid, profile.toEditableFields());
      }
      if (_dataSource case final PublicProfileDataSource publicProfileSource) {
        await publicProfileSource.savePublicProfile(
          uid,
          profile.toPublicDocument(uid: uid),
        );
      }
    } on ProfileRepositoryException {
      rethrow;
    } on Object {
      throw const ProfileRepositoryException('Profil gagal disimpan.');
    }
  }

  String _requireSignedInUser() {
    final uid = _identity.uid?.trim();
    if (uid == null || uid.isEmpty) {
      throw const ProfileRepositoryException(
        'Silakan masuk terlebih dahulu untuk mengelola profil.',
      );
    }
    return uid;
  }

  ProfileDetails _newProfileDefaults() {
    final displayName = _identity.displayName?.trim() ?? '';
    final email = _identity.email?.trim() ?? '';
    final emailName = email.contains('@') ? email.split('@').first : '';
    return ProfileDetails(
      name: displayName.isNotEmpty ? displayName : emailName,
      university: '',
      major: '',
      year: null,
      teachSkillIds: const [],
      learnSkillIds: const [],
      availability: const [],
      learningMode: 'online',
    );
  }

  void _validate(ProfileDetails profile) {
    final errors = [
      validateName(profile.name),
      validateUniversity(profile.university),
      validateMajor(profile.major),
    ].whereType<String>();
    if (errors.isNotEmpty) {
      throw ProfileRepositoryException(errors.first);
    }
    _validateSkillList(profile.teachSkillIds, 'Skill yang diajarkan');
    _validateSkillList(profile.learnSkillIds, 'Skill yang ingin dipelajari');
    if (profile.year != null &&
        (profile.year! < 2000 || profile.year! > DateTime.now().year)) {
      throw const ProfileRepositoryException('Tahun angkatan tidak valid.');
    }
    final teach = profile.teachSkillIds ?? const <String>[];
    final learn = profile.learnSkillIds ?? const <String>[];
    if (teach.toSet().intersection(learn.toSet()).isNotEmpty) {
      throw const ProfileRepositoryException(
        'Satu skill tidak boleh dipilih untuk diajarkan dan dipelajari sekaligus.',
      );
    }
    final availability = profile.availability;
    if (availability != null &&
        (availability.length > supportedAvailabilityLabels.length ||
            availability.toSet().length != availability.length ||
            availability.any(
              (slot) => !supportedAvailabilityLabels.containsKey(slot),
            ))) {
      throw const ProfileRepositoryException(
        'Pilihan waktu belajar tidak valid.',
      );
    }
    final learningMode = profile.learningMode;
    if (learningMode != null &&
        !supportedLearningModes.contains(learningMode)) {
      throw const ProfileRepositoryException('Mode belajar tidak valid.');
    }
  }

  void _validateSkillList(List<String>? skills, String label) {
    if (skills == null) return;
    if (skills.length > 10 ||
        skills.toSet().length != skills.length ||
        skills.any((skill) => !supportedSkillLabels.containsKey(skill))) {
      throw ProfileRepositoryException('$label tidak valid.');
    }
  }
}
