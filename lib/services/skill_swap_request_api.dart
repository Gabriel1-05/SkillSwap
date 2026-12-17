import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/profile_details.dart';
import '../models/skill_swap_request_record.dart';
import '../models/workflow_models.dart';

class SkillSwapRequestApiException implements Exception {
  const SkillSwapRequestApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract interface class SkillSwapRequestDataSource {
  Future<List<Map<String, dynamic>>> getSentRequests(String senderId);
  Future<List<Map<String, dynamic>>> getIncomingRequests(String receiverId);
  Stream<List<Map<String, dynamic>>> watchSentRequests(String senderId);
  Stream<List<Map<String, dynamic>>> watchIncomingRequests(String receiverId);
  Future<void> createRequest(Map<String, dynamic> request);
  Future<void> updateRequestStatus(String requestId, String status);
}

class FirestoreSkillSwapRequestDataSource
    implements SkillSwapRequestDataSource {
  FirestoreSkillSwapRequestDataSource(this._firestore);

  final FirebaseFirestore _firestore;

  @override
  Future<List<Map<String, dynamic>>> getSentRequests(String senderId) async {
    try {
      final snapshot = await _firestore
          .collection('requests')
          .where('sender_id', isEqualTo: senderId)
          .get();
      return snapshot.docs.map((document) {
        final data = document.data();
        final createdAt = data['created_at'];
        return {
          'id': document.id,
          ...data,
          if (createdAt is Timestamp) 'created_at': createdAt.toDate(),
        };
      }).toList();
    } on FirebaseException catch (error) {
      throw SkillSwapRequestApiException(_messageFor(error));
    }
  }

  @override
  Future<List<Map<String, dynamic>>> getIncomingRequests(
      String receiverId) async {
    try {
      final snapshot = await _firestore
          .collection('requests')
          .where('receiver_id', isEqualTo: receiverId)
          .get();
      return snapshot.docs.map((document) {
        final data = document.data();
        final createdAt = data['created_at'];
        return {
          'id': document.id,
          ...data,
          if (createdAt is Timestamp) 'created_at': createdAt.toDate(),
        };
      }).toList();
    } on FirebaseException catch (error) {
      throw SkillSwapRequestApiException(_messageFor(error));
    }
  }

  @override
  Stream<List<Map<String, dynamic>>> watchSentRequests(String senderId) =>
      _firestore
          .collection('requests')
          .where('sender_id', isEqualTo: senderId)
          .snapshots()
          .map(_mapSnapshotDocs);

  @override
  Stream<List<Map<String, dynamic>>> watchIncomingRequests(String receiverId) =>
      _firestore
          .collection('requests')
          .where('receiver_id', isEqualTo: receiverId)
          .snapshots()
          .map(_mapSnapshotDocs);

  List<Map<String, dynamic>> _mapSnapshotDocs(
      QuerySnapshot<Map<String, dynamic>> snapshot) {
    return snapshot.docs.map((document) {
      final data = document.data();
      final createdAt = data['created_at'];
      return {
        'id': document.id,
        ...data,
        if (createdAt is Timestamp) 'created_at': createdAt.toDate(),
      };
    }).toList();
  }

  @override
  Future<void> createRequest(Map<String, dynamic> request) async {
    try {
      final requestRef = _firestore.collection('requests').doc();
      final activeKey = request['active_key'] as String?;
      if (activeKey == null || activeKey.isEmpty) {
        throw const FormatException('Kunci request aktif tidak valid.');
      }
      final keyRef =
          _firestore.collection('active_request_keys').doc(activeKey);
      final batch = _firestore.batch();
      batch.set(requestRef, request);
      batch.set(keyRef, {
        'request_id': requestRef.id,
        'sender_id': request['sender_id'],
        'receiver_id': request['receiver_id'],
        'teach_skill_id': request['teach_skill_id'],
        'learn_skill_id': request['learn_skill_id'],
      });
      await batch.commit();
    } on FirebaseException catch (error) {
      throw SkillSwapRequestApiException(_messageFor(error));
    }
  }

  @override
  Future<void> updateRequestStatus(String requestId, String status) async {
    try {
      final requestRef = _firestore.collection('requests').doc(requestId);
      await _firestore.runTransaction((transaction) async {
        final snapshot = await transaction.get(requestRef);
        final data = snapshot.data();
        if (data == null) {
          throw const FormatException('Request tidak ditemukan.');
        }
        final activeKey = data['active_key'];
        if ((status == 'declined' || status == 'cancelled') &&
            activeKey is String &&
            activeKey.isNotEmpty) {
          transaction.delete(
            _firestore.collection('active_request_keys').doc(activeKey),
          );
        }
        transaction.update(requestRef, {'status': status});
      });
    } on FirebaseException catch (error) {
      throw SkillSwapRequestApiException(_messageFor(error));
    }
  }

  String _messageFor(FirebaseException error) {
    switch (error.code) {
      case 'permission-denied':
      case 'unauthenticated':
        return 'Silakan masuk dengan akun Firebase sebelum mengakses request.';
      case 'unavailable':
      case 'deadline-exceeded':
      case 'network-request-failed':
        return 'Backend tidak dapat dijangkau. Periksa koneksi lalu coba lagi.';
      default:
        return 'Request gagal diproses oleh backend (${error.code}).';
    }
  }
}

class UnconfiguredSkillSwapRequestDataSource
    implements SkillSwapRequestDataSource {
  const UnconfiguredSkillSwapRequestDataSource();

  @override
  Future<List<Map<String, dynamic>>> getSentRequests(String senderId) =>
      Future.error(const SkillSwapRequestApiException(
        'Firebase belum dikonfigurasi. Tambahkan konfigurasi Firebase untuk memakai API request.',
      ));

  @override
  Future<List<Map<String, dynamic>>> getIncomingRequests(String receiverId) =>
      Future.error(const SkillSwapRequestApiException(
        'Firebase belum dikonfigurasi. Tambahkan konfigurasi Firebase untuk memakai API request.',
      ));

  @override
  Stream<List<Map<String, dynamic>>> watchSentRequests(String senderId) =>
      const Stream.empty();

  @override
  Stream<List<Map<String, dynamic>>> watchIncomingRequests(String receiverId) =>
      const Stream.empty();

  @override
  Future<void> createRequest(Map<String, dynamic> request) =>
      Future.error(const SkillSwapRequestApiException(
        'Firebase belum dikonfigurasi. Tambahkan konfigurasi Firebase untuk memakai API request.',
      ));

  @override
  Future<void> updateRequestStatus(String requestId, String status) =>
      Future.error(const SkillSwapRequestApiException(
        'Firebase belum dikonfigurasi. Tambahkan konfigurasi Firebase untuk memakai API request.',
      ));
}

class SkillSwapRequestApi {
  SkillSwapRequestApi(this._dataSource);

  final SkillSwapRequestDataSource _dataSource;

  Future<List<SkillSwapRequestRecord>> getSentRequests(String senderId) async {
    try {
      final rows = await _dataSource.getSentRequests(senderId);
      final requests = rows.map(SkillSwapRequestRecord.fromJson).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return requests;
    } on SkillSwapRequestApiException {
      rethrow;
    } on FormatException {
      rethrow;
    } on Object {
      throw const SkillSwapRequestApiException(
        'Gagal memuat request dari backend. Coba lagi.',
      );
    }
  }

  Future<List<SkillSwapRequestRecord>> getIncomingRequests(
      String receiverId) async {
    try {
      final rows = await _dataSource.getIncomingRequests(receiverId);
      final requests = rows.map(SkillSwapRequestRecord.fromJson).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return requests;
    } on SkillSwapRequestApiException {
      rethrow;
    } on FormatException {
      rethrow;
    } on Object {
      throw const SkillSwapRequestApiException(
        'Gagal memuat request masuk dari backend. Coba lagi.',
      );
    }
  }

  Stream<List<SkillSwapRequestRecord>> watchSentRequests(String senderId) =>
      _dataSource.watchSentRequests(senderId).map((rows) =>
          rows.map(SkillSwapRequestRecord.fromJson).toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt)));

  Stream<List<SkillSwapRequestRecord>> watchIncomingRequests(
          String receiverId) =>
      _dataSource.watchIncomingRequests(receiverId).map((rows) =>
          rows.map(SkillSwapRequestRecord.fromJson).toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt)));

  Future<void> updateRequestStatus({
    required String requestId,
    required String status,
  }) async {
    if (requestId.trim().isEmpty ||
        !const ['accepted', 'declined', 'cancelled'].contains(status)) {
      throw const FormatException('Status request tidak valid.');
    }
    try {
      await _dataSource.updateRequestStatus(requestId, status);
    } on SkillSwapRequestApiException {
      rethrow;
    } on Object {
      throw const SkillSwapRequestApiException(
        'Gagal memperbarui status request. Coba lagi.',
      );
    }
  }

  Future<void> createRequest({
    required String senderId,
    required SkillSwapRequestDraft request,
  }) async {
    if (senderId.trim().isEmpty) {
      throw const SkillSwapRequestApiException(
        'Akun Firebase diperlukan untuk mengirim request.',
      );
    }
    if (request.receiverId.trim().isEmpty ||
        request.receiverId == senderId ||
        !supportedSkillLabels.containsKey(request.teachSkill) ||
        !supportedSkillLabels.containsKey(request.learnSkill) ||
        request.message.trim().isEmpty ||
        request.message.trim().length > 300) {
      throw const FormatException('Data request tidak valid.');
    }
    try {
      await _dataSource.createRequest({
        'sender_id': senderId,
        'receiver_id': request.receiverId,
        'teach_skill_id': request.teachSkill,
        'learn_skill_id': request.learnSkill,
        'active_key': activeKeyFor(
          senderId: senderId,
          receiverId: request.receiverId,
          teachSkillId: request.teachSkill,
          learnSkillId: request.learnSkill,
        ),
        'message': request.message.trim(),
        'status': 'pending',
        'created_at': FieldValue.serverTimestamp(),
      });
    } on SkillSwapRequestApiException {
      rethrow;
    } on Object {
      throw const SkillSwapRequestApiException(
        'Gagal menyimpan request ke backend. Coba lagi.',
      );
    }
  }

  static String activeKeyFor({
    required String senderId,
    required String receiverId,
    required String teachSkillId,
    required String learnSkillId,
  }) =>
      '$senderId|$receiverId|$teachSkillId|$learnSkillId';
}
