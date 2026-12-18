import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../models/profile_details.dart' show supportedSkillLabels;
import '../models/skill_swap_request_record.dart';
import '../models/view_state.dart';
import '../providers/auth_provider.dart';
import '../providers/sent_request_provider.dart';
import '../widgets/loading_status.dart';
import 'auth_screen.dart';
import 'chat_screen.dart';

class SentRequestsScreen extends StatefulWidget {
  const SentRequestsScreen({super.key});

  @override
  State<SentRequestsScreen> createState() => _SentRequestsScreenState();
}

class _SentRequestsScreenState extends State<SentRequestsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_load());
    });
  }

  Future<void> _load() async {
    final userId = context.read<AuthProvider>().user?.uid;
    await context.read<SentRequestProvider>().load(userId);
  }

  Future<void> _updateStatus(String requestId, String status) async {
    final userId = context.read<AuthProvider>().user?.uid;
    if (userId == null) return;
    final ok = await context.read<SentRequestProvider>().updateStatus(
          requestId: requestId,
          status: status,
          currentUserId: userId,
        );
    if (!mounted) return;
    final message = ok
        ? switch (status) {
            'accepted' => 'Permintaan diterima.',
            'declined' => 'Permintaan ditolak.',
            'cancelled' => 'Permintaan dibatalkan.',
            _ => 'Status diperbarui.',
          }
        : (context.read<SentRequestProvider>().actionError ??
            'Gagal memperbarui status.');
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SentRequestProvider>();
    final isGuest = context.watch<AuthProvider>().user == null;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Permintaan Belajar'),
          bottom: TabBar(
            tabs: [
              Tab(text: 'Masuk (${provider.incomingRequests.length})'),
              Tab(text: 'Terkirim (${provider.requests.length})'),
            ],
          ),
        ),
        body: switch (provider.state) {
          ViewState.loading => const LoadingStatus(
              message: 'Memuat permintaan dari Firestore...',
            ),
          ViewState.error => _ErrorView(
              message: provider.errorMessage ?? 'Permintaan gagal dimuat.',
              onRetry: () => unawaited(_load()),
              onSignIn: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const AuthScreen()),
              ),
              showSignIn: isGuest,
            ),
          ViewState.empty ||
          ViewState.idle ||
          ViewState.loaded =>
            provider.state == ViewState.idle
                ? const LoadingStatus(
                    message: 'Memuat permintaan dari Firestore...',
                  )
                : TabBarView(
                    children: [
                      _RequestList(
                        requests: provider.incomingRequests,
                        currentUserId: context.watch<AuthProvider>().user?.uid,
                        emptyMessage: 'Belum ada permintaan masuk.',
                        isIncoming: true,
                        isUpdating: provider.isUpdating,
                        onRefresh: _load,
                        onRespond: _updateStatus,
                      ),
                      _RequestList(
                        requests: provider.requests,
                        currentUserId: context.watch<AuthProvider>().user?.uid,
                        emptyMessage: 'Belum ada permintaan terkirim.',
                        isIncoming: false,
                        isUpdating: provider.isUpdating,
                        onRefresh: _load,
                        onRespond: _updateStatus,
                      ),
                    ],
                  ),
        },
      ),
    );
  }
}

class _RequestList extends StatelessWidget {
  const _RequestList({
    required this.requests,
    required this.currentUserId,
    required this.emptyMessage,
    required this.isIncoming,
    required this.isUpdating,
    required this.onRefresh,
    required this.onRespond,
  });

  final List<SkillSwapRequestRecord> requests;
  final String? currentUserId;
  final String emptyMessage;
  final bool isIncoming;
  final bool isUpdating;
  final Future<void> Function() onRefresh;
  final Future<void> Function(String requestId, String status) onRespond;

  @override
  Widget build(BuildContext context) {
    if (requests.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          children: [
            const SizedBox(height: 100),
            Icon(Icons.inbox_outlined, size: 44, color: AppColors.inkMuted),
            const SizedBox(height: 12),
            Text(
              emptyMessage,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.inkMuted),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.builder(
        padding: const EdgeInsets.all(20),
        itemCount: requests.length,
        itemBuilder: (context, index) {
          final request = requests[index];
          final isPending = request.status == 'pending';
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: AppColors.pineSoft,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.swap_horiz_rounded,
                              size: 18, color: AppColors.pine),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${_pretty(request.learnSkillId)} ↔ ${_pretty(request.teachSkillId)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        _StatusBadge(status: request.status),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      request.message,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      DateFormat('d MMM yyyy, HH:mm')
                          .format(request.createdAt.toLocal()),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.inkMuted,
                      ),
                    ),
                    if (isPending) ...[
                      const SizedBox(height: 14),
                      if (isIncoming)
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: isUpdating
                                    ? null
                                    : () => onRespond(request.id, 'declined'),
                                child: const Text('Tolak'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton(
                                onPressed: isUpdating
                                    ? null
                                    : () => onRespond(request.id, 'accepted'),
                                child: const Text('Terima'),
                              ),
                            ),
                          ],
                        )
                      else
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: isUpdating
                                ? null
                                : () => onRespond(request.id, 'cancelled'),
                            child: const Text('Batalkan permintaan'),
                          ),
                        ),
                    ] else if (request.status == 'accepted' &&
                        currentUserId != null) ...[
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            final partnerUid = request.senderId == currentUserId
                                ? request.receiverId
                                : request.senderId;
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ChatScreen(
                                  request: request,
                                  currentUserId: currentUserId!,
                                  partnerUid: partnerUid,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.chat_bubble_outline, size: 17),
                          label: const Text('Buka chat'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (label, bg, fg) = switch (status) {
      'accepted' => ('Diterima', AppColors.pineSoft, AppColors.pine),
      'declined' => ('Ditolak', const Color(0xFFFFE9E7), AppColors.danger),
      'cancelled' => ('Dibatalkan', AppColors.surfaceMuted, AppColors.inkMuted),
      _ => ('Menunggu', AppColors.ochreSoft, AppColors.ochreInk),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({
    required this.message,
    required this.onRetry,
    required this.onSignIn,
    required this.showSignIn,
  });

  final String message;
  final VoidCallback onRetry;
  final VoidCallback onSignIn;
  final bool showSignIn;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_outlined, size: 42),
              const SizedBox(height: 12),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                children: [
                  OutlinedButton(
                    onPressed: onRetry,
                    child: const Text('Coba lagi'),
                  ),
                  if (showSignIn)
                    FilledButton(
                      onPressed: onSignIn,
                      child: const Text('Masuk'),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
}

String _pretty(String skill) => supportedSkillLabels[skill] ?? skill;
