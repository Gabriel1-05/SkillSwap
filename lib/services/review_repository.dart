import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/learning_models.dart';

class ReviewRepositoryException implements Exception {
  const ReviewRepositoryException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}

abstract interface class ReviewRepository {
  Future<List<ReviewRecord>> loadReceived(String userId);
  Future<bool> hasSubmitted(String sessionId, String reviewerId);
  Future<void> submit({
    required String sessionId,
    required String reviewerId,
    required int rating,
    required String comment,
  });
}

class FirestoreReviewRepository implements ReviewRepository {
  FirestoreReviewRepository(this._firestore);

  final FirebaseFirestore _firestore;

  @override
  Future<bool> hasSubmitted(String sessionId, String reviewerId) async {
    final ref =
        _firestore.collection('reviews').doc('${sessionId}__$reviewerId');
    return (await ref.get()).exists;
  }

  @override
  Future<List<ReviewRecord>> loadReceived(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('reviews')
          .where('reviewed_user_id', isEqualTo: userId)
          .orderBy('created_at', descending: true)
          .get();
      return snapshot.docs.map((doc) {
        final data = doc.data();
        final createdAt = data['created_at'];
        return ReviewRecord.fromJson({
          'id': doc.id,
          ...data,
          if (createdAt is Timestamp) 'created_at': createdAt.toDate(),
        });
      }).toList(growable: false);
    } on FirebaseException catch (error) {
      throw ReviewRepositoryException(_messageFor(error), code: error.code);
    }
  }

  @override
  Future<void> submit({
    required String sessionId,
    required String reviewerId,
    required int rating,
    required String comment,
  }) async {
    final normalizedComment = comment.trim();
    if (rating < 1 || rating > 5 || normalizedComment.length > 300) {
      throw const ReviewRepositoryException(
        'Pilih rating 1 sampai 5 dan isi komentar maksimal 300 karakter.',
      );
    }
    final reviewId = '${sessionId}__$reviewerId';
    final reviewRef = _firestore.collection('reviews').doc(reviewId);
    final sessionRef = _firestore.collection('sessions').doc(sessionId);
    try {
      await _firestore.runTransaction((transaction) async {
        final sessionSnapshot = await transaction.get(sessionRef);
        final reviewSnapshot = await transaction.get(reviewRef);
        final session = sessionSnapshot.data();
        if (session == null || session['status'] != 'completed') {
          throw const ReviewRepositoryException(
            'Review hanya dapat diberikan setelah sesi selesai.',
            code: 'session-not-completed',
          );
        }
        if (reviewSnapshot.exists) {
          throw const ReviewRepositoryException(
            'Kamu sudah memberi review untuk sesi ini.',
            code: 'already-reviewed',
          );
        }
        final teacherId = session['teacher_id'] as String? ?? '';
        final learnerId = session['learner_id'] as String? ?? '';
        if (!{teacherId, learnerId}.contains(reviewerId)) {
          throw const ReviewRepositoryException(
            'Hanya peserta sesi yang dapat memberi review.',
          );
        }
        final reviewedUserId = reviewerId == teacherId ? learnerId : teacherId;
        final userRef = _firestore.collection('users').doc(reviewedUserId);
        final publicRef =
            _firestore.collection('public_profiles').doc(reviewedUserId);
        final userSnapshot = await transaction.get(userRef);
        final publicSnapshot = await transaction.get(publicRef);
        final userData = userSnapshot.data();
        final publicData = publicSnapshot.data();
        if (userData == null || publicData == null) {
          throw const ReviewRepositoryException(
            'Profil peserta tidak ditemukan untuk memperbarui rating.',
          );
        }
        final ratingSum = (userData['ratingSum'] as num?)?.toInt() ?? 0;
        final ratingCount = (userData['ratingCount'] as num?)?.toInt() ?? 0;
        final nextSum = ratingSum + rating;
        final nextCount = ratingCount + 1;
        final average = nextSum / nextCount;
        final now = FieldValue.serverTimestamp();

        transaction.set(reviewRef, {
          'session_id': sessionId,
          'reviewer_id': reviewerId,
          'reviewed_user_id': reviewedUserId,
          'rating': rating,
          'comment': normalizedComment,
          'created_at': now,
        });
        transaction.update(userRef, {
          'rating': average,
          'ratingSum': nextSum,
          'ratingCount': nextCount,
          'lastReviewId': reviewId,
        });
        transaction.update(publicRef, {
          'rating': average,
          'ratingSum': nextSum,
          'ratingCount': nextCount,
          'lastReviewId': reviewId,
        });
      });
    } on ReviewRepositoryException {
      rethrow;
    } on FirebaseException catch (error) {
      throw ReviewRepositoryException(_messageFor(error), code: error.code);
    }
  }

  String _messageFor(FirebaseException error) => switch (error.code) {
        'permission-denied' ||
        'unauthenticated' =>
          'Review hanya dapat diberikan oleh peserta sesi yang sudah selesai.',
        'unavailable' ||
        'deadline-exceeded' ||
        'network-request-failed' =>
          'Koneksi ke server bermasalah. Coba lagi saat jaringan tersedia.',
        _ => 'Review gagal diproses (${error.code}).',
      };
}
