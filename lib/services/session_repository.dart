import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/learning_models.dart';
import '../models/workflow_models.dart';

class SessionRepositoryException implements Exception {
  const SessionRepositoryException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}

abstract interface class SessionRepository {
  Future<List<LearningSession>> loadForUser(String uid);
  Future<void> createSession(SessionBookingDraft booking, String createdBy);
  Future<void> updateStatus(String sessionId, String status, String actorId);
}

class FirestoreSessionRepository implements SessionRepository {
  FirestoreSessionRepository(this._firestore);

  final FirebaseFirestore _firestore;

  @override
  Future<List<LearningSession>> loadForUser(String uid) async {
    try {
      final snapshots = await Future.wait([
        _firestore
            .collection('sessions')
            .where('teacher_id', isEqualTo: uid)
            .get(),
        _firestore
            .collection('sessions')
            .where('learner_id', isEqualTo: uid)
            .get(),
      ]);
      final docs = <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};
      for (final snapshot in snapshots) {
        for (final doc in snapshot.docs) {
          docs[doc.id] = doc;
        }
      }
      final sessions = docs.values.map((doc) {
        final data = doc.data();
        return LearningSession.fromJson({
          'id': doc.id,
          ...data,
          if (data['start_at'] is Timestamp)
            'start_at': (data['start_at'] as Timestamp).toDate(),
          if (data['end_at'] is Timestamp)
            'end_at': (data['end_at'] as Timestamp).toDate(),
        });
      }).toList()
        ..sort((a, b) => a.startAt.compareTo(b.startAt));
      return sessions;
    } on FirebaseException catch (error) {
      throw SessionRepositoryException(
        _messageFor(error),
        code: error.code,
      );
    } on FormatException catch (error) {
      throw SessionRepositoryException(error.message);
    }
  }

  @override
  Future<void> createSession(
    SessionBookingDraft booking,
    String createdBy,
  ) async {
    if (createdBy.trim().isEmpty) {
      throw const SessionRepositoryException('Silakan masuk terlebih dahulu.');
    }
    if (!booking.startTime.isAfter(DateTime.now()) ||
        !booking.endTime.isAfter(booking.startTime)) {
      throw const SessionRepositoryException('Waktu sesi tidak valid.');
    }
    _validateLocation(booking);
    if (booking.mode == 'online' && !_isHttpUrl(booking.meetingLink)) {
      throw const SessionRepositoryException('Tautan meeting tidak valid.');
    }

    try {
      final request =
          await _firestore.collection('requests').doc(booking.requestId).get();
      final requestData = request.data();
      if (requestData == null || requestData['status'] != 'accepted') {
        throw const SessionRepositoryException(
          'Sesi hanya dapat dibuat dari request yang diterima.',
          code: 'request-not-accepted',
        );
      }
      final senderId = requestData['sender_id'] as String? ?? '';
      final receiverId = requestData['receiver_id'] as String? ?? '';
      final teachSkillId = requestData['teach_skill_id'] as String? ?? '';
      final learnSkillId = requestData['learn_skill_id'] as String? ?? '';
      final expectedDirection = booking.skillId == teachSkillId
          ? (booking.teacherId == senderId && booking.learnerId == receiverId)
          : booking.skillId == learnSkillId &&
              booking.teacherId == receiverId &&
              booking.learnerId == senderId;
      if (!expectedDirection || !{senderId, receiverId}.contains(createdBy)) {
        throw const SessionRepositoryException(
          'Peserta atau skill sesi tidak sesuai dengan request.',
        );
      }
      final sessionId = '${booking.requestId}__${booking.skillId}';
      await _firestore.collection('sessions').doc(sessionId).set({
        'id': sessionId,
        'request_id': booking.requestId,
        'skill_id': booking.skillId,
        'teacher_id': booking.teacherId,
        'learner_id': booking.learnerId,
        'start_at': Timestamp.fromDate(booking.startTime),
        'end_at': Timestamp.fromDate(booking.endTime),
        'mode': booking.mode,
        'meeting_link': booking.meetingLink.trim(),
        'status': 'upcoming',
        'created_by': createdBy,
        'created_at': FieldValue.serverTimestamp(),
      });
    } on SessionRepositoryException {
      rethrow;
    } on FirebaseException catch (error) {
      throw SessionRepositoryException(
        error.code == 'permission-denied'
            ? 'Sesi tidak dapat disimpan. Pastikan request masih diterima dan data sesi valid.'
            : _messageFor(error),
        code: error.code,
      );
    }
  }

  @override
  Future<void> updateStatus(
    String sessionId,
    String status,
    String actorId,
  ) async {
    if (!const ['ongoing', 'completed', 'cancelled'].contains(status)) {
      throw const SessionRepositoryException('Status sesi tidak valid.');
    }
    try {
      final sessionRef = _firestore.collection('sessions').doc(sessionId);
      await _firestore.runTransaction((transaction) async {
        final sessionSnapshot = await transaction.get(sessionRef);
        final data = sessionSnapshot.data();
        if (data == null) {
          throw const SessionRepositoryException('Sesi tidak ditemukan.');
        }
        final oldStatus = data['status'] as String?;
        final teacherId = data['teacher_id'] as String? ?? '';
        final learnerId = data['learner_id'] as String? ?? '';
        if (!{teacherId, learnerId}.contains(actorId)) {
          throw const SessionRepositoryException(
            'Hanya peserta sesi yang dapat mengubah status.',
          );
        }
        final allowed = (oldStatus == 'upcoming' &&
                (status == 'ongoing' || status == 'cancelled')) ||
            (oldStatus == 'ongoing' &&
                (status == 'completed' || status == 'cancelled'));
        if (!allowed) {
          throw const SessionRepositoryException(
            'Perubahan status sesi tidak valid.',
          );
        }
        final endAt = (data['end_at'] as Timestamp).toDate();
        if (status == 'completed' && DateTime.now().isBefore(endAt)) {
          throw const SessionRepositoryException(
            'Sesi hanya dapat diselesaikan setelah waktu berakhir.',
          );
        }

        final userCounts = <String, int>{};
        if (status == 'completed') {
          for (final userId in {teacherId, learnerId}) {
            final userRef = _firestore.collection('users').doc(userId);
            final userSnapshot = await transaction.get(userRef);
            final userData = userSnapshot.data();
            if (userData == null) {
              throw const SessionRepositoryException(
                'Profil peserta sesi tidak ditemukan.',
              );
            }
            userCounts[userId] =
                (userData['totalSessions'] as num?)?.toInt() ?? 0;
          }
        }
        transaction.update(sessionRef, {'status': status});
        for (final entry in userCounts.entries) {
          transaction.update(_firestore.collection('users').doc(entry.key), {
            'totalSessions': entry.value + 1,
            'lastSessionId': sessionId,
          });
        }
      });
    } on SessionRepositoryException {
      rethrow;
    } on FirebaseException catch (error) {
      throw SessionRepositoryException(_messageFor(error), code: error.code);
    }
  }

  void _validateLocation(SessionBookingDraft booking) {
    final hasLatitude = booking.latitude != null;
    final hasLongitude = booking.longitude != null;
    if (hasLatitude != hasLongitude ||
        (hasLatitude &&
            (booking.mode != 'offline' ||
                !booking.latitude!.isFinite ||
                booking.latitude! < -90 ||
                booking.latitude! > 90 ||
                !booking.longitude!.isFinite ||
                booking.longitude! < -180 ||
                booking.longitude! > 180))) {
      throw const SessionRepositoryException('Lokasi sesi tidak valid.');
    }
  }

  bool _isHttpUrl(String value) {
    final uri = Uri.tryParse(value);
    return uri != null &&
        uri.hasAuthority &&
        const ['http', 'https'].contains(uri.scheme);
  }

  String _messageFor(FirebaseException error) => switch (error.code) {
        'unavailable' ||
        'deadline-exceeded' ||
        'network-request-failed' =>
          'Koneksi ke server bermasalah. Coba lagi saat jaringan tersedia.',
        'already-exists' => 'Sesi untuk skill ini sudah dijadwalkan.',
        'permission-denied' =>
          'Perubahan sesi ditolak. Periksa status sesi dan hak akses.',
        _ => 'Sesi gagal diproses (${error.code}).',
      };
}
