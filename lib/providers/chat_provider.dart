import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/logging/app_logger.dart';
import '../models/learning_models.dart';
import '../services/chat_repository.dart';

class ChatProvider extends ChangeNotifier {
  ChatProvider({required ChatRepository repository}) : _repository = repository;

  final ChatRepository _repository;
  StreamSubscription<List<ChatMessage>>? _subscription;
  List<ChatMessage> messages = const [];
  String? conversationId;
  String? partnerName;
  bool isLoading = false;
  bool isSending = false;
  String? errorMessage;

  Future<void> openConversation({
    required String conversation,
    required String partnerUid,
    required String userId,
  }) async {
    await closeConversation();
    conversationId = conversation;
    isLoading = true;
    errorMessage = null;
    messages = const [];
    notifyListeners();
    try {
      partnerName = await _repository.loadPartnerName(partnerUid);
      _subscription = _repository.watchMessages(conversation).listen(
        (value) {
          messages = value;
          isLoading = false;
          errorMessage = null;
          notifyListeners();
          unawaited(_repository.markIncomingMessagesRead(
            conversationId: conversation,
            userId: userId,
          ));
        },
        onError: (Object error, StackTrace stackTrace) {
          AppLogger.warning(
            'chat.messages.listen_failed',
            error: error,
            stackTrace: stackTrace,
          );
          isLoading = false;
          errorMessage = error is ChatRepositoryException
              ? error.message
              : 'Pesan gagal dimuat. Coba lagi.';
          notifyListeners();
        },
      );
    } on Object catch (error, stackTrace) {
      AppLogger.error(
        'chat.open.failed',
        error: error,
        stackTrace: stackTrace,
      );
      isLoading = false;
      errorMessage = 'Chat gagal dibuka. Coba lagi.';
      notifyListeners();
    }
  }

  Future<bool> sendMessage(String userId, String text) async {
    final conversation = conversationId;
    if (conversation == null || isSending) return false;
    isSending = true;
    errorMessage = null;
    notifyListeners();
    try {
      await _repository.sendMessage(
        conversationId: conversation,
        senderId: userId,
        message: text,
      );
      return true;
    } on ChatRepositoryException catch (error, stackTrace) {
      AppLogger.warning(
        'chat.message.send_failed',
        error: error,
        stackTrace: stackTrace,
      );
      errorMessage = error.message;
      return false;
    } on Object catch (error, stackTrace) {
      AppLogger.error(
        'chat.message.send_unexpected_failure',
        error: error,
        stackTrace: stackTrace,
      );
      errorMessage = 'Pesan gagal dikirim. Coba lagi.';
      return false;
    } finally {
      isSending = false;
      notifyListeners();
    }
  }

  Future<void> closeConversation() async {
    await _subscription?.cancel();
    _subscription = null;
    conversationId = null;
    partnerName = null;
    messages = const [];
    isLoading = false;
    errorMessage = null;
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
