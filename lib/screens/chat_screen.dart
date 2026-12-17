import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../models/skill_swap_request_record.dart';
import '../models/view_state.dart';
import '../providers/auth_provider.dart';
import '../providers/chat_provider.dart';
import '../providers/sent_request_provider.dart';

class ChatsScreen extends StatelessWidget {
  const ChatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final requests = context.watch<SentRequestProvider>();
    final userId = context.watch<AuthProvider>().user?.uid;
    final accepted = [
      ...requests.requests,
      ...requests.incomingRequests,
    ].where((request) => request.status == 'accepted').toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return Scaffold(
      appBar: AppBar(title: const Text('Chat')),
      body: userId == null
          ? const Center(child: Text('Masuk untuk membuka chat.'))
          : requests.state == ViewState.loading ||
                  requests.state == ViewState.idle
              ? const Center(child: CircularProgressIndicator())
              : requests.state == ViewState.error
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(requests.errorMessage ??
                              'Daftar chat gagal dimuat.'),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            onPressed: requests.retry,
                            child: const Text('Coba lagi'),
                          ),
                        ],
                      ),
                    )
                  : accepted.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'Chat akan tersedia setelah permintaan SkillSwap diterima.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : ListView.separated(
                          itemCount: accepted.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final request = accepted[index];
                            final partnerUid = request.senderId == userId
                                ? request.receiverId
                                : request.senderId;
                            return ListTile(
                              leading: const CircleAvatar(
                                child: Icon(Icons.chat_bubble_outline),
                              ),
                              title: Text(
                                '${_pretty(request.learnSkillId)} ↔ ${_pretty(request.teachSkillId)}',
                              ),
                              subtitle: Text('Peserta: $partnerUid'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => ChatScreen(
                                    request: request,
                                    currentUserId: userId,
                                    partnerUid: partnerUid,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
    );
  }

  static String _pretty(String id) => id
      .split('-')
      .map((part) =>
          part.isEmpty ? part : '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    required this.request,
    required this.currentUserId,
    required this.partnerUid,
    super.key,
  });

  final SkillSwapRequestRecord request;
  final String currentUserId;
  final String partnerUid;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(context.read<ChatProvider>().openConversation(
            conversation: widget.request.id,
            partnerUid: widget.partnerUid,
            userId: widget.currentUserId,
          ));
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    unawaited(context.read<ChatProvider>().closeConversation());
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text;
    final sent = await context
        .read<ChatProvider>()
        .sendMessage(widget.currentUserId, text);
    if (sent && mounted) _controller.clear();
  }

  Future<void> _retry() => context.read<ChatProvider>().openConversation(
        conversation: widget.request.id,
        partnerUid: widget.partnerUid,
        userId: widget.currentUserId,
      );

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChatProvider>();
    return Scaffold(
      appBar: AppBar(
        title: Text(provider.partnerName ?? 'Chat SkillSwap'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(24),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              '${ChatsScreen._pretty(widget.request.learnSkillId)} ↔ ${ChatsScreen._pretty(widget.request.teachSkillId)}',
              style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          if (provider.errorMessage != null)
            MaterialBanner(
              content: Text(provider.errorMessage!),
              actions: [
                TextButton(onPressed: _retry, child: const Text('Coba lagi')),
              ],
            ),
          Expanded(
            child: provider.isLoading && provider.messages.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    reverse: false,
                    padding: const EdgeInsets.all(16),
                    itemCount: provider.messages.length,
                    itemBuilder: (context, index) {
                      final message = provider.messages[index];
                      final mine = message.senderId == widget.currentUserId;
                      return Align(
                        alignment:
                            mine ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.sizeOf(context).width * 0.78,
                          ),
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.fromLTRB(12, 9, 12, 7),
                          decoration: BoxDecoration(
                            color:
                                mine ? AppColors.pineSoft : AppColors.surface,
                            border: Border.all(color: AppColors.border),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(message.message),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    DateFormat('HH:mm')
                                        .format(message.timestamp.toLocal()),
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: AppColors.inkMuted,
                                    ),
                                  ),
                                  if (mine) ...[
                                    const SizedBox(width: 4),
                                    Icon(
                                      message.readStatus
                                          ? Icons.done_all
                                          : Icons.done,
                                      size: 13,
                                      color: message.readStatus
                                          ? AppColors.indigo
                                          : AppColors.inkMuted,
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 1000,
                      enabled: !provider.isSending,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Tulis pesan...',
                        counterText: '',
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Kirim pesan',
                    onPressed: provider.isSending ? null : _send,
                    icon: provider.isSending
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
