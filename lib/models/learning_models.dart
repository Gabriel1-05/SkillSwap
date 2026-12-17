class LearningSession {
  const LearningSession({
    required this.id,
    required this.requestId,
    required this.skillId,
    required this.teacherId,
    required this.learnerId,
    required this.startAt,
    required this.endAt,
    required this.mode,
    required this.meetingLink,
    required this.status,
    required this.createdBy,
  });

  final String id;
  final String requestId;
  final String skillId;
  final String teacherId;
  final String learnerId;
  final DateTime startAt;
  final DateTime endAt;
  final String mode;
  final String meetingLink;
  final String status;
  final String createdBy;

  factory LearningSession.fromJson(Map<String, dynamic> json) =>
      LearningSession(
        id: _requiredString(json, 'id'),
        requestId: _requiredString(json, 'request_id'),
        skillId: _requiredString(json, 'skill_id'),
        teacherId: _requiredString(json, 'teacher_id'),
        learnerId: _requiredString(json, 'learner_id'),
        startAt: _requiredDate(json, 'start_at'),
        endAt: _requiredDate(json, 'end_at'),
        mode: _requiredString(json, 'mode'),
        meetingLink: json['meeting_link'] as String? ?? '',
        status: _requiredString(json, 'status'),
        createdBy: _requiredString(json, 'created_by'),
      );
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.message,
    required this.timestamp,
    required this.readStatus,
  });

  final String id;
  final String conversationId;
  final String senderId;
  final String message;
  final DateTime timestamp;
  final bool readStatus;

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        id: _requiredString(json, 'id'),
        conversationId: _requiredString(json, 'conversation_id'),
        senderId: _requiredString(json, 'sender_id'),
        message: _requiredString(json, 'message'),
        timestamp: _requiredDate(json, 'timestamp'),
        readStatus: json['read_status'] == true,
      );
}

class ReviewRecord {
  const ReviewRecord({
    required this.id,
    required this.sessionId,
    required this.reviewerId,
    required this.reviewedUserId,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  final String id;
  final String sessionId;
  final String reviewerId;
  final String reviewedUserId;
  final int rating;
  final String comment;
  final DateTime createdAt;

  factory ReviewRecord.fromJson(Map<String, dynamic> json) => ReviewRecord(
        id: _requiredString(json, 'id'),
        sessionId: _requiredString(json, 'session_id'),
        reviewerId: _requiredString(json, 'reviewer_id'),
        reviewedUserId: _requiredString(json, 'reviewed_user_id'),
        rating: (json['rating'] as num).toInt(),
        comment: json['comment'] as String? ?? '',
        createdAt: _requiredDate(json, 'created_at'),
      );
}

String _requiredString(Map<String, dynamic> data, String key) {
  final value = data[key];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('Field "$key" harus berisi teks.');
  }
  return value;
}

DateTime _requiredDate(Map<String, dynamic> data, String key) {
  final value = data[key];
  if (value is DateTime) return value;
  if (value is String) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed;
  }
  throw FormatException('Field "$key" bukan tanggal valid.');
}
