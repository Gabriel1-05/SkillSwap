import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../models/learning_models.dart';
import '../models/profile_details.dart' show supportedSkillLabels;
import '../models/view_state.dart';
import '../models/workflow_models.dart';
import '../providers/auth_provider.dart';
import '../providers/booking_provider.dart';
import '../providers/review_provider.dart';
import '../screens/review_screen.dart';
import '../widgets/loading_status.dart';
import 'auth_screen.dart';
import 'sent_requests_screen.dart';

class BookingScreen extends StatefulWidget {
  const BookingScreen({super.key});

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _dateController = TextEditingController();
  final _startController = TextEditingController();
  final _endController = TextEditingController();
  final _meetingLinkController = TextEditingController();
  DateTime? _date;
  TimeOfDay? _startTime;
  TimeOfDay? _endTime;
  String? _requestId;
  String _mode = 'online';
  String? _timeError;
  String? _observedUid;
  bool _hasObservedAuth = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = context.read<AuthProvider?>();
    final uid = auth?.user?.uid;
    if (_hasObservedAuth && uid == _observedUid) return;
    _hasObservedAuth = true;
    _observedUid = uid;
    if (auth == null || uid != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final provider = context.read<BookingProvider>();
        unawaited(provider.loadAcceptedSkillSwaps());
        if (uid != null) unawaited(provider.loadSessions(uid));
      });
    }
  }

  @override
  void dispose() {
    _dateController.dispose();
    _startController.dispose();
    _endController.dispose();
    _meetingLinkController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BookingProvider>();
    final auth = context.watch<AuthProvider?>();
    final isGuest = auth != null && auth.user == null;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 34),
          children: [
            const Text(
              'Jadwalkan sesi',
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 28,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
                'Pilih permintaan yang sudah diterima dan atur waktu belajar.'),
            const SizedBox(height: 22),
            if (isGuest)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.ochreSoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.lock_outline_rounded,
                              color: AppColors.ochreInk),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Masuk terlebih dahulu untuk menjadwalkan sesi',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Masuk atau daftar agar kamu bisa mengatur jadwal sesi belajar bersama temanmu.',
                      style: TextStyle(fontSize: 13.5),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => const AuthScreen()),
                      ),
                      icon: const Icon(Icons.login),
                      label: const Text('Masuk atau daftar'),
                    ),
                  ],
                ),
              )
            else if (provider.state == ViewState.loading)
              const Padding(
                padding: EdgeInsets.all(36),
                child: LoadingStatus(message: 'Memuat permintaan diterima...'),
              )
            else if (provider.state == ViewState.error)
              _BookingErrorState(
                message: provider.errorMessage ?? 'Data gagal dimuat.',
                onRetry: provider.loadAcceptedSkillSwaps,
              )
            else if (provider.state == ViewState.empty)
              _BookingEmptyState(
                showRequestsButton: auth != null,
                onOpenRequests: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SentRequestsScreen(),
                    ),
                  );
                  if (context.mounted) {
                    await context
                        .read<BookingProvider>()
                        .loadAcceptedSkillSwaps();
                  }
                },
              )
            else
              _buildForm(provider),
            if (auth?.user?.uid case final uid?)
              _buildSessionSection(provider, uid),
          ],
        ),
      ),
    );
  }

  Widget _buildForm(BookingProvider provider) {
    final swaps = provider.acceptedSkillSwaps;
    if (swaps.isNotEmpty &&
        (_requestId == null || !swaps.any((s) => s.id == _requestId))) {
      _requestId = swaps.first.id;
    }

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _requestId,
            decoration: const InputDecoration(
              labelText: 'Permintaan yang diterima',
              border: OutlineInputBorder(),
            ),
            items: swaps
                .map((swap) => DropdownMenuItem(
                      value: swap.id,
                      child: Text('${swap.partnerName} · ${swap.skillName}'),
                    ))
                .toList(),
            onChanged: provider.isSubmitting
                ? null
                : (value) => setState(() => _requestId = value),
            validator: (value) => value == null ? 'Pilih permintaan.' : null,
          ),
          const SizedBox(height: 16),
          TextFormField(
            key: const ValueKey('booking-date'),
            controller: _dateController,
            readOnly: true,
            enabled: !provider.isSubmitting,
            decoration: const InputDecoration(
              labelText: 'Tanggal sesi',
              suffixIcon: Icon(Icons.calendar_today_outlined),
              border: OutlineInputBorder(),
            ),
            onTap: _pickDate,
            validator: (_) {
              if (_date == null) return 'Pilih tanggal sesi.';
              final today = DateUtils.dateOnly(DateTime.now());
              if (DateUtils.dateOnly(_date!).isBefore(today)) {
                return 'Tanggal sesi tidak boleh di masa lalu.';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                  child: _timeField(
                      key: const ValueKey('booking-start-time'),
                      controller: _startController,
                      label: 'Mulai',
                      onTap: _pickStartTime)),
              const SizedBox(width: 12),
              Expanded(
                  child: _timeField(
                      key: const ValueKey('booking-end-time'),
                      controller: _endController,
                      label: 'Selesai',
                      onTap: _pickEndTime)),
            ],
          ),
          if (_timeError != null) ...[
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Text(
                _timeError!,
                style: const TextStyle(color: Color(0xFFB3261E)),
              ),
            ),
          ],
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _mode,
            decoration: const InputDecoration(
              labelText: 'Mode belajar',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'online', child: Text('Online')),
              DropdownMenuItem(value: 'offline', child: Text('Tatap muka')),
            ],
            onChanged: provider.isSubmitting
                ? null
                : (value) => setState(() => _mode = value ?? 'online'),
          ),
          if (_mode == 'offline') ...[
            const SizedBox(height: 12),
            const Text(
              'Lokasi bersifat opsional. Jika dipilih, koordinat hanya disimpan di perangkat/browser ini dan tidak dikirim ke Firebase.',
              style: TextStyle(fontSize: 12, color: Color(0xFF68736E)),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: provider.isCapturingLocation || provider.isSubmitting
                  ? null
                  : provider.captureCurrentLocation,
              icon: provider.isCapturingLocation
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location_outlined),
              label: Text(
                provider.isCapturingLocation
                    ? 'Mengambil lokasi...'
                    : provider.capturedLocation == null
                        ? 'Gunakan lokasi saat ini'
                        : 'Ambil ulang lokasi',
              ),
            ),
            if (provider.locationErrorMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    provider.locationErrorMessage!,
                    style: const TextStyle(color: Color(0xFFB3261E)),
                  ),
                ),
              ),
            if (provider.capturedLocation case final location?) ...[
              Text(
                'Lokasi tersimpan lokal: ${location.latitude.toStringAsFixed(5)}, ${location.longitude.toStringAsFixed(5)} (akurasi ±${location.accuracyMeters.round()} m)',
                style: const TextStyle(
                  color: AppColors.indigo,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              TextButton.icon(
                onPressed: provider.isSubmitting
                    ? null
                    : () {
                        provider.clearCapturedLocation();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Lokasi dihapus dari formulir.'),
                          ),
                        );
                      },
                icon: const Icon(Icons.delete_outline),
                label: const Text('Hapus lokasi'),
              ),
            ],
          ],
          if (_mode == 'online') ...[
            const SizedBox(height: 16),
            TextFormField(
              key: const ValueKey('booking-meeting-link'),
              controller: _meetingLinkController,
              enabled: !provider.isSubmitting,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Tautan meeting',
                hintText: 'https://meet.google.com/...',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (_mode != 'online') return null;
                final uri = Uri.tryParse(value?.trim() ?? '');
                if (uri == null ||
                    !uri.hasAuthority ||
                    !['http', 'https'].contains(uri.scheme)) {
                  return 'Masukkan tautan http atau https yang valid.';
                }
                return null;
              },
            ),
          ],
          if (provider.submitError != null) ...[
            const SizedBox(height: 10),
            Semantics(
              liveRegion: true,
              child: Text(
                provider.submitError!,
                style: const TextStyle(color: Color(0xFFB3261E)),
              ),
            ),
          ],
          if (provider.didSubmit) ...[
            const SizedBox(height: 10),
            Semantics(
              liveRegion: true,
              child: const Text(
                'Sesi berhasil dijadwalkan.',
                style: TextStyle(
                  color: AppColors.indigo,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: provider.isSubmitting ? null : () => _submit(provider),
            icon: provider.isSubmitting
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.event_available_outlined),
            label: Text(provider.isSubmitting
                ? 'Menyimpan jadwal...'
                : 'Buat jadwal sesi'),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionSection(BookingProvider provider, String userId) {
    final sessions = provider.sessions;
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Jadwal sesi',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          if (provider.sessionState == ViewState.loading && sessions.isEmpty)
            const Center(child: CircularProgressIndicator())
          else if (provider.sessionState == ViewState.error)
            Column(
              children: [
                Text(provider.sessionErrorMessage ?? 'Sesi gagal dimuat.'),
                TextButton(
                  onPressed: () => provider.loadSessions(userId),
                  child: const Text('Coba lagi'),
                ),
              ],
            )
          else if (sessions.isEmpty)
            const Text('Belum ada sesi yang tersimpan.')
          else
            ...sessions.map((session) => _sessionCard(
                  provider: provider,
                  session: session,
                  userId: userId,
                )),
        ],
      ),
    );
  }

  Widget _sessionCard({
    required BookingProvider provider,
    required LearningSession session,
    required String userId,
  }) {
    final partnerId =
        session.teacherId == userId ? session.learnerId : session.teacherId;
    final partnerName = provider.acceptedSkillSwaps
            .where((swap) =>
                swap.requestId == session.requestId &&
                swap.partnerName.isNotEmpty)
            .firstOrNull
            ?.partnerName ??
        'Teman belajar';
    final (statusLabel, badgeBg, badgeFg) = switch (session.status) {
      'upcoming' => ('Akan datang', AppColors.pineSoft, AppColors.indigo),
      'ongoing' => ('Sedang berlangsung', AppColors.lime, AppColors.ink),
      'completed' => ('Selesai', AppColors.surfaceMuted, AppColors.ink),
      'cancelled' => ('Dibatalkan', const Color(0xFFFFE9E7), AppColors.danger),
      _ => (session.status, AppColors.surfaceMuted, AppColors.ink),
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.ink, width: 1.35),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${supportedSkillLabels[session.skillId] ?? session.skillId} · $partnerName',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: AppColors.ink,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: AppColors.ink, width: 1.1),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: badgeFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.schedule_outlined,
                  size: 14, color: AppColors.inkMuted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(session.startAt.toLocal())} – ${DateFormat('HH:mm').format(session.endAt.toLocal())}',
                  style: const TextStyle(fontSize: 12.5, color: AppColors.ink),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(
                session.mode == 'online'
                    ? Icons.videocam_outlined
                    : Icons.place_outlined,
                size: 14,
                color: AppColors.inkMuted,
              ),
              const SizedBox(width: 6),
              Text(
                session.mode == 'online' ? 'Online' : 'Tatap muka',
                style:
                    const TextStyle(fontSize: 12.5, color: AppColors.inkMuted),
              ),
            ],
          ),
          if (session.mode == 'online' && session.meetingLink.isNotEmpty) ...[
            const SizedBox(height: 6),
            InkWell(
              onTap: () {
                Clipboard.setData(ClipboardData(text: session.meetingLink));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Tautan meeting disalin.')),
                );
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.link, size: 15, color: AppColors.indigo),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        session.meetingLink,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.indigo,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(Icons.copy_outlined,
                        size: 14, color: AppColors.inkMuted),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (session.status == 'upcoming')
                OutlinedButton(
                  onPressed: () => _updateSessionStatus(
                    provider,
                    session,
                    userId,
                    'ongoing',
                  ),
                  child: const Text('Mulai sesi'),
                ),
              if (session.status == 'upcoming' || session.status == 'ongoing')
                TextButton(
                  onPressed: () => _updateSessionStatus(
                    provider,
                    session,
                    userId,
                    'cancelled',
                  ),
                  child: const Text('Batalkan'),
                ),
              if (session.status == 'ongoing')
                FilledButton(
                  onPressed: () => _updateSessionStatus(
                    provider,
                    session,
                    userId,
                    'completed',
                  ),
                  child: const Text('Selesaikan'),
                ),
              if (session.status == 'completed')
                FutureBuilder<bool>(
                  future: context
                      .read<ReviewProvider>()
                      .hasSubmitted(session.id, userId),
                  builder: (context, snapshot) {
                    if (snapshot.data == true) {
                      return const Chip(label: Text('Review terkirim'));
                    }
                    return FilledButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ReviewScreen(
                            sessionId: session.id,
                            reviewerId: userId,
                            reviewedUserId: partnerId,
                            partnerName: partnerName,
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.star_outline_rounded, size: 17),
                      label: const Text('Beri rating'),
                    );
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _updateSessionStatus(
    BookingProvider provider,
    LearningSession session,
    String userId,
    String nextStatus,
  ) async {
    if (nextStatus == 'cancelled' || nextStatus == 'completed') {
      final action =
          nextStatus == 'cancelled' ? 'membatalkan' : 'menyelesaikan';
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('${action[0].toUpperCase()}${action.substring(1)} sesi?'),
          content: Text('Status sesi akan diubah menjadi "$nextStatus".'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Kembali'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action[0].toUpperCase() + action.substring(1)),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    final success = await provider.updateSessionStatus(
      sessionId: session.id,
      status: nextStatus,
      actorId: userId,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(success
          ? 'Status sesi diperbarui.'
          : (provider.sessionErrorMessage ?? 'Status sesi gagal diperbarui.')),
    ));
  }

  Widget _timeField({
    required Key key,
    required TextEditingController controller,
    required String label,
    required VoidCallback onTap,
  }) {
    return TextFormField(
      key: key,
      controller: controller,
      readOnly: true,
      onTap: onTap,
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: const Icon(Icons.schedule_outlined),
        border: const OutlineInputBorder(),
      ),
      validator: (_) => controller.text.isEmpty ? 'Pilih jam.' : null,
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateUtils.dateOnly(now),
      lastDate: DateTime(now.year + 2),
      locale: const Locale('id', 'ID'),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _date = picked;
      _dateController.text = '${picked.day}/${picked.month}/${picked.year}';
    });
  }

  Future<void> _pickStartTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _startTime ?? const TimeOfDay(hour: 9, minute: 0),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _startTime = picked;
      _startController.text = picked.format(context);
      _timeError = null;
    });
  }

  Future<void> _pickEndTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _endTime ?? const TimeOfDay(hour: 10, minute: 0),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _endTime = picked;
      _endController.text = picked.format(context);
      _timeError = null;
    });
  }

  Future<void> _submit(BookingProvider provider) async {
    final valid = _formKey.currentState!.validate();
    final swap = provider.acceptedSkillSwaps
        .where((item) => item.id == _requestId)
        .firstOrNull;
    if (!valid ||
        swap == null ||
        _date == null ||
        _startTime == null ||
        _endTime == null) {
      return;
    }

    final start = _combine(_date!, _startTime!);
    final end = _combine(_date!, _endTime!);
    if (!end.isAfter(start)) {
      setState(() => _timeError = 'Waktu selesai harus setelah waktu mulai.');
      return;
    }

    setState(() => _timeError = null);
    final success = await provider.submitBooking(
      SessionBookingDraft(
        requestId: swap.requestId,
        skillId: swap.skillId,
        teacherId: swap.teacherId,
        learnerId: swap.learnerId,
        date: DateUtils.dateOnly(_date!),
        startTime: start,
        endTime: end,
        mode: _mode,
        meetingLink:
            _mode == 'online' ? _meetingLinkController.text.trim() : '',
        latitude:
            _mode == 'offline' ? provider.capturedLocation?.latitude : null,
        longitude:
            _mode == 'offline' ? provider.capturedLocation?.longitude : null,
        locationAccuracyMeters: _mode == 'offline'
            ? provider.capturedLocation?.accuracyMeters
            : null,
      ),
      createdBy: context.read<AuthProvider?>()?.user?.uid,
    );
    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sesi berhasil dijadwalkan dan tersimpan.'),
        ),
      );
    }
  }

  DateTime _combine(DateTime date, TimeOfDay time) =>
      DateTime(date.year, date.month, date.day, time.hour, time.minute);
}

class _BookingErrorState extends StatelessWidget {
  const _BookingErrorState({required this.message, required this.onRetry});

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

class _BookingEmptyState extends StatelessWidget {
  const _BookingEmptyState({
    this.showRequestsButton = false,
    this.onOpenRequests,
  });

  final bool showRequestsButton;
  final VoidCallback? onOpenRequests;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 30),
        child: Column(
          children: [
            const Icon(Icons.event_busy_outlined,
                size: 38, color: AppColors.inkMuted),
            const SizedBox(height: 10),
            const Text(
              'Belum ada permintaan yang diterima untuk dijadwalkan.',
              textAlign: TextAlign.center,
            ),
            if (showRequestsButton && onOpenRequests != null) ...[
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: onOpenRequests,
                icon: const Icon(Icons.inbox_outlined, size: 18),
                label: const Text('Lihat permintaan masuk'),
              ),
            ],
          ],
        ),
      );
}
