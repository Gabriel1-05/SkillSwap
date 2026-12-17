import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/learning_models.dart';

class ChatRepositoryException implements Exception {
  const ChatRepositoryException(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract interface class ChatRepository {
  Future<String> loadPartnerName(String partnerUid);
  Stream<List<ChatMessage>> watchMessages(String conversationId);
  Future<void> sendMessage({
    required String conversationId,
    required String senderId,
    required String message,
  });
  Future<void> markIncomingMessagesRead({
    required String conversationId,
    required String userId,
  });
}

class FirestoreChatRepository implements ChatRepository {
  FirestoreChatRepository(this._firestore);

  final FirebaseFirestore _firestore;

  @override
  Future<String> loadPartnerName(String partnerUid) async {
    try {
      final snapshot =
          await _firestore.collection('public_profiles').doc(partnerUid).get();
      final name = snapshot.data()?['name'];
      if (name is String && name.trim().isNotEmpty) return name.trim();
      return partnerUid;
    } on FirebaseException {
      return partnerUid;
    }
  }

  @override
  Stream<List<ChatMessage>> watchMessages(String conversationId) => _firestore
      .collection('messages')
      .where('conversation_id', isEqualTo: conversationId)
      .orderBy('timestamp')
      .snapshots()
      .map((snapshot) => snapshot.docs.map((doc) {
            final data = doc.data();
            final timestamp = data['timestamp'];
            return ChatMessage.fromJson({
              'id': doc.id,
              ...data,
              if (timestamp is Timestamp) 'timestamp': timestamp.toDate(),
            });
          }).toList(growable: false));

  @override
  Future<void> sendMessage({
    required String conversationId,
    required String senderId,
    required String message,
  }) async {
    final text = message.trim();
    if (conversationId.trim().isEmpty || senderId.trim().isEmpty) {
      throw const ChatRepositoryException('Sesi chat tidak valid.');
    }
    if (text.isEmpty || text.length > 1000) {
      throw const ChatRepositoryException(
        'Pesan harus berisi 1 sampai 1000 karakter.',
      );
    }
    try {
      await _firestore.collection('messages').add({
        'conversation_id': conversationId,
        'sender_id': senderId,
        'message': text,
        'timestamp': FieldValue.serverTimestamp(),
        'read_status': false,
      });
    } on FirebaseException catch (error) {
      throw ChatRepositoryException(_messageFor(error));
    }
  }

  @override
  Future<void> markIncomingMessagesRead({
    required String conversationId,
    required String userId,
  }) async {
    try {
      while (true) {
        final snapshot = await _firestore
            .collection('messages')
            .where('conversation_id', isEqualTo: conversationId)
            .where('read_status', isEqualTo: false)
            .where('sender_id', isNotEqualTo: userId)
            .orderBy('sender_id')
            .limit(450)
            .get();
        final unread = snapshot.docs;
        if (unread.isEmpty) return;
        final batch = _firestore.batch();
        for (final doc in unread) {
          batch.update(doc.reference, {'read_status': true});
        }
        await batch.commit();
        if (snapshot.docs.length < 450) return;
      }
    } on FirebaseException catch (error) {
      throw ChatRepositoryException(_messageFor(error));
    }
  }

  String _messageFor(FirebaseException error) => switch (error.code) {
        'permission-denied' ||
        'unauthenticated' =>
          'Chat hanya tersedia untuk peserta request yang diterima.',
        'unavailable' ||
        'deadline-exceeded' ||
        'network-request-failed' =>
          'Koneksi chat bermasalah. Periksa jaringan lalu coba lagi.',
        _ => 'Pesan gagal diproses (${error.code}).',
      };
}
