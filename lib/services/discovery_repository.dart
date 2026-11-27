import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_model.dart';

class DiscoveryRepositoryException implements Exception {
  const DiscoveryRepositoryException(this.message);

  final String message;
}

abstract interface class DiscoveryRepository {
  Future<List<UserModel>> loadCandidates({
    String? excludingUid,
    List<String>? requiredSkills,
  });
}

class FirestoreDiscoveryRepository implements DiscoveryRepository {
  FirestoreDiscoveryRepository(this._firestore);

  final FirebaseFirestore _firestore;

  @override
  Future<List<UserModel>> loadCandidates({
    String? excludingUid,
    List<String>? requiredSkills,
  }) async {
    final skills = requiredSkills?.toSet().toList(growable: false) ?? const [];
    if (skills.isEmpty || skills.length > 10) return const [];
    try {
      final snapshot = await _firestore
          .collection('public_profiles')
          .where('teachSkillIds', arrayContainsAny: skills)
          .get();
      final profiles = snapshot.docs
          .where((document) => document.id != excludingUid)
          .map((document) => UserModel.fromPublicProfile(
                document.id,
                document.data(),
              ))
          .toList(growable: false);
      return profiles
          .where((profile) => profile.teachSkillIds.isNotEmpty)
          .toList(growable: false);
    } on FirebaseException catch (error) {
      throw DiscoveryRepositoryException(_messageFor(error));
    }
  }

  String _messageFor(FirebaseException error) {
    if (error.code == 'permission-denied' || error.code == 'unauthenticated') {
      return 'Masuk ke Firebase untuk melihat rekomendasi teman.';
    }
    if (error.code == 'unavailable' || error.code == 'deadline-exceeded') {
      return 'Rekomendasi belum dapat dimuat. Periksa koneksi lalu coba lagi.';
    }
    return 'Rekomendasi belum dapat dimuat. Coba lagi.';
  }
}
