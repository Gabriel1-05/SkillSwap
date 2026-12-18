import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../models/profile_details.dart' show supportedSkillLabels;
import '../models/skill_swap_request_record.dart';
import '../models/view_state.dart';
import '../providers/auth_provider.dart';
import '../providers/booking_provider.dart';
import '../providers/chat_provider.dart';
import '../providers/sent_request_provider.dart';
import '../widgets/loading_status.dart';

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
    final acceptedSwaps = context.watch<BookingProvider?>()?.acceptedSkillSwaps ?? const [];
    final knownNames = <String, String>{};
    for (final swap in acceptedSwaps) {
      final partnerId = swap.teacherId == userId ? swap.learnerId : swap.teacherId;
      if (swap.partnerName.trim().isNotEmpty) {
        knownNames[partnerId] = swap.partnerName.trim();
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Chat')),
      body: userId == null
          ? const Center(child: Text('Masuk untuk membuka chat.'))
          : requests.state == ViewState.loading ||
                  requests.state == ViewState.idle
              ? const LoadingStatus(message: 'Memuat daftar percakapan...')
              : requests.state == ViewState.error
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.cloud_off_outlined,
                                size: 40, color: AppColors.danger),
                            const SizedBox(height: 10),
                            Text(
                              requests.errorMessage ?? 'Daftar chat gagal dimuat.',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton(
                              onPressed: requests.retry,
                              child: const Text('Coba lagi'),
                            ),
                          ],
                        ),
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
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                          itemCount: accepted.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final request = accepted[index];
                            final partnerUid = request.senderId == userId
                                ? request.receiverId
                                : request.senderId;
                            final partnerName =
                                knownNames[partnerUid] ?? 'Teman Belajar';
                            final initials = partnerName
                                .trim()
                                .split(RegExp(r'\s+'))
                                .where((p) => p.isNotEmpty)
                                .take(2)
                                .map((p) => p[0].toUpperCase())
                                .join();
                            return InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => ChatScreen(
                                    request: request,
                                    currentUserId: userId,
                                    partnerUid: partnerUid,
                                  ),
                                ),
                              ),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                      color: AppColors.ink, width: 1.35),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: AppColors.lime,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                            color: AppColors.ink, width: 1.3),
                                      ),
                                      child: Text(
                                        initials.isEmpty ? 'TB' : initials,
                                        style: const TextStyle(
                                          color: AppColors.ink,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            partnerName,
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.ink,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${_pretty(request.learnSkillId)} ↔ ${_pretty(request.teachSkillId)}',
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              color: AppColors.inkMuted,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: AppColors.pineSoft,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Icon(
                                        Icons.chat_bubble_outline_rounded,
                                        size: 18,
                                        color: AppColors.indigo,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
    );
  }

  static String _pretty(String id) => supportedSkillLabels[id] ?? id;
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
                ? const LoadingStatus(message: 'Memuat pesan...')
                : provider.messages.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'Belum ada pesan. Mulailah diskusi jadwal belajarmu!',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    : ListView.builder(
                        reverse: false,
                        padding: const EdgeInsets.all(16),
                        itemCount: provider.messages.length,
                        itemBuilder: (context, index) {
                          final message = provider.messages[index];
                          final mine = message.senderId == widget.currentUserId;
                          return Align(
                            alignment: mine
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Container(
                              constraints: BoxConstraints(
                                maxWidth:
                                    MediaQuery.sizeOf(context).width * 0.78,
                              ),
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.fromLTRB(13, 10, 13, 8),
                              decoration: BoxDecoration(
                                color: mine
                                    ? AppColors.pineSoft
                                    : AppColors.surface,
                                border: Border.all(
                                  color: mine
                                      ? AppColors.indigo
                                      : AppColors.ink,
                                  width: 1.25,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      message.message,
                                      style: const TextStyle(
                                        color: AppColors.ink,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        DateFormat('HH:mm').format(
                                            message.timestamp.toLocal()),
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
          Container(
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.ink, width: 1.2)),
            ),
            child: SafeArea(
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
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.ink,
                        foregroundColor: AppColors.lime,
                        minimumSize: const Size(48, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: provider.isSending ? null : _send,
                      icon: provider.isSending
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.lime,
                              ),
                            )
                          : const Icon(Icons.send_rounded),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
