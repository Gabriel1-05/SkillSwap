import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../models/view_state.dart';
import '../models/workflow_models.dart';
import '../providers/auth_provider.dart';
import '../providers/discover_provider.dart';
import '../providers/request_provider.dart';
import '../widgets/loading_status.dart';
import 'auth_screen.dart';

class RequestScreen extends StatefulWidget {
  const RequestScreen({this.initialCandidateId, super.key});

  final String? initialCandidateId;

  @override
  State<RequestScreen> createState() => _RequestScreenState();
}

class _RequestScreenState extends State<RequestScreen>
    with WidgetsBindingObserver {
  final _formKey = GlobalKey<FormState>();
  final _messageController = TextEditingController();
  final _messageFocusNode = FocusNode();
  final _messageFieldKey = GlobalKey();
  String? _candidateId;
  String? _learnSkill;
  String _teachSkill = 'ui-ux';

  @override
  void initState() {
    super.initState();
    _candidateId = widget.initialCandidateId;
    WidgetsBinding.instance.addObserver(this);
    _messageFocusNode.addListener(_onMessageFocusChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<RequestProvider>();
      final signedIn = context.read<AuthProvider?>()?.user != null;
      if (!provider.requiresAuthentication || signedIn) {
        unawaited(provider.loadCandidates());
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _messageFocusNode
      ..removeListener(_onMessageFocusChanged)
      ..dispose();
    _messageController.dispose();
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    _ensureMessageFieldVisible();
  }

  void _onMessageFocusChanged() {
    if (mounted) setState(() {});
    _ensureMessageFieldVisible();
  }

  void _ensureMessageFieldVisible() {
    if (!_messageFocusNode.hasFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final fieldContext = _messageFieldKey.currentContext;
        if (!mounted || fieldContext == null) return;
        Scrollable.ensureVisible(
          fieldContext,
          alignment: 0.15,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RequestProvider>();
    final signedIn = context.watch<AuthProvider?>()?.user != null;

    if (provider.requiresAuthentication && !signedIn) {
      return Scaffold(
        appBar: AppBar(title: const Text('Kirim permintaan')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.lock_outline, size: 42),
                    const SizedBox(height: 12),
                    const Text(
                      'Masuk terlebih dahulu untuk mengirim permintaan.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _openSignIn,
                      icon: const Icon(Icons.login),
                      label: const Text('Masuk'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Kirim permintaan')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                22,
                16,
                22,
                _messageFocusNode.hasFocus
                    ? math.max(
                        34.0,
                        MediaQuery.sizeOf(context).height -
                            MediaQuery.viewInsetsOf(context).bottom,
                      )
                    : 34,
              ),
              children: [
                const Text('Mulai pertukaran skill dengan teman yang cocok.'),
                const SizedBox(height: 20),
                if (provider.state == ViewState.loading)
                  const Padding(
                    padding: EdgeInsets.all(36),
                    child:
                        LoadingStatus(message: 'Memuat rekomendasi teman...'),
                  )
                else if (provider.state == ViewState.error)
                  _RequestErrorState(
                    message: provider.errorMessage ?? 'Data gagal dimuat.',
                    onRetry: provider.loadCandidates,
                  )
                else if (provider.state == ViewState.empty)
                  const _RequestEmptyState()
                else
                  _buildForm(context, provider),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openSignIn() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const AuthScreen()),
    );
    if (!mounted || context.read<AuthProvider?>()?.user == null) return;
    await context.read<RequestProvider>().loadCandidates();
  }

  Widget _buildForm(BuildContext context, RequestProvider provider) {
    final currentUser = context.read<DiscoverProvider>().currentUser;
    if (currentUser.teachSkillIds.isEmpty ||
        currentUser.learnSkillIds.isEmpty) {
      return const _RequestProfileIncomplete();
    }
    if (provider.candidates.isNotEmpty &&
        (_candidateId == null ||
            !provider.candidates.any((c) => c.id == _candidateId))) {
      _candidateId = provider.candidates.first.id;
    }
    final selectedCandidate = provider.candidates
        .where((candidate) => candidate.id == _candidateId)
        .firstOrNull;
    final learnSkills = selectedCandidate?.teachSkillIds ?? const <String>[];
    if (learnSkills.isNotEmpty &&
        (_learnSkill == null || !learnSkills.contains(_learnSkill))) {
      _learnSkill = learnSkills.first;
    } else if (learnSkills.isEmpty) {
      _learnSkill = null;
    }
    if (!currentUser.teachSkillIds.contains(_teachSkill)) {
      _teachSkill = currentUser.teachSkillIds.first;
    }

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _candidateId,
            decoration: const InputDecoration(
              labelText: 'Teman yang diajak',
              border: OutlineInputBorder(),
            ),
            items: provider.candidates
                .map((candidate) => DropdownMenuItem(
                      value: candidate.id,
                      child: Text(candidate.name),
                    ))
                .toList(),
            onChanged: provider.isSubmitting
                ? null
                : (value) => setState(() {
                      _candidateId = value;
                      final candidate = provider.candidates
                          .where((item) => item.id == value)
                          .firstOrNull;
                      _learnSkill = candidate?.teachSkillIds.firstOrNull;
                    }),
            validator: (value) => value == null ? 'Pilih teman belajar.' : null,
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            isExpanded: true,
            key: ValueKey('learn-${_candidateId ?? 'none'}'),
            initialValue: _learnSkill,
            decoration: const InputDecoration(
              labelText: 'Skill yang ingin dipelajari',
              border: OutlineInputBorder(),
            ),
            items: learnSkills
                .map((skill) => DropdownMenuItem(
                      value: skill,
                      child: Text(_prettySkill(skill)),
                    ))
                .toList(),
            onChanged: provider.isSubmitting
                ? null
                : (value) => setState(() => _learnSkill = value),
            validator: (value) =>
                value == null ? 'Pilih skill yang dipelajari.' : null,
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _teachSkill,
            decoration: const InputDecoration(
              labelText: 'Skill yang kamu tawarkan',
              border: OutlineInputBorder(),
            ),
            items: currentUser.teachSkillIds
                .map((skill) => DropdownMenuItem(
                      value: skill,
                      child: Text(_prettySkill(skill)),
                    ))
                .toList(),
            onChanged: provider.isSubmitting
                ? null
                : (value) => setState(() => _teachSkill = value ?? _teachSkill),
            validator: (value) =>
                value == null ? 'Pilih skill yang ditawarkan.' : null,
          ),
          const SizedBox(height: 16),
          TextFormField(
            key: _messageFieldKey,
            controller: _messageController,
            focusNode: _messageFocusNode,
            enabled: !provider.isSubmitting,
            minLines: 3,
            maxLines: 5,
            maxLength: 300,
            scrollPadding: const EdgeInsets.only(bottom: 24),
            decoration: const InputDecoration(
              labelText: 'Pesan untuk temanmu',
              hintText: 'Ceritakan rencana pertukaran skill kalian.',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              final message = value?.trim() ?? '';
              if (message.isEmpty) return 'Pesan tidak boleh kosong.';
              if (message.length > 300) return 'Pesan maksimal 300 karakter.';
              return null;
            },
          ),
          if (provider.submitError != null) ...[
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Text(
                provider.submitError!,
                style: const TextStyle(color: Color(0xFFB3261E)),
              ),
            ),
          ],
          if (provider.didSubmit) ...[
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: const Text(
                'Permintaan terkirim.',
                style: TextStyle(
                  color: AppColors.indigo,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: provider.isSubmitting ? null : () => _submit(provider),
            icon: provider.isSubmitting
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send_outlined),
            label: Text(
                provider.isSubmitting ? 'Mengirim...' : 'Kirim permintaan'),
          ),
        ],
      ),
    );
  }

  Future<void> _submit(RequestProvider provider) async {
    if (!_formKey.currentState!.validate()) return;
    final candidateId = _candidateId;
    final learnSkill = _learnSkill;
    if (candidateId == null || learnSkill == null) return;
    final senderId = provider.requiresAuthentication
        ? context.read<AuthProvider>().user?.uid
        : null;
    await provider.submitRequest(
      SkillSwapRequestDraft(
        receiverId: candidateId,
        teachSkill: _teachSkill,
        learnSkill: learnSkill,
        message: _messageController.text.trim(),
      ),
      senderId: senderId,
    );
  }
}

class _RequestErrorState extends StatelessWidget {
  const _RequestErrorState({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          const Icon(Icons.cloud_off_outlined,
              size: 38, color: Color(0xFF9B4B42)),
          const SizedBox(height: 10),
          Semantics(
            liveRegion: true,
            child: Text(message, textAlign: TextAlign.center),
          ),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba lagi'),
          ),
        ],
      );
}

class _RequestEmptyState extends StatelessWidget {
  const _RequestEmptyState();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 30),
        child: Column(
          children: [
            Icon(Icons.person_search_outlined,
                size: 38, color: Color(0xFF68736E)),
            SizedBox(height: 10),
            Text('Belum ada teman yang bisa diajak bertukar skill.'),
          ],
        ),
      );
}

class _RequestProfileIncomplete extends StatelessWidget {
  const _RequestProfileIncomplete();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 30),
        child: Column(
          children: [
            Icon(Icons.person_outline, size: 38, color: Color(0xFF68736E)),
            SizedBox(height: 10),
            Text(
              'Tambahkan skill yang bisa diajarkan dan dipelajari di Profil sebelum mengirim request.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
}

String _prettySkill(String skill) => skill
    .split('-')
    .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
    .join('/');
