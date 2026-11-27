import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/match_result.dart';
import '../models/profile_details.dart';
import '../models/view_state.dart';
import 'auth_screen.dart';
import 'booking_screen.dart';
import 'local_data_screen.dart';
import 'request_screen.dart';
import 'profile_edit_screen.dart';
import 'sent_requests_screen.dart';
import '../providers/discover_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/local_data_provider.dart';
import '../providers/profile_photo_provider.dart';
import '../providers/profile_provider.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;
  String? _scheduledDiscoverySignature;

  void _goToDiscover() => setState(() => _selectedIndex = 1);
  void _goToProfile() => setState(() => _selectedIndex = 4);

  static const _destinations = [
    NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Beranda'),
    NavigationDestination(icon: Icon(Icons.travel_explore), label: 'Temukan'),
    NavigationDestination(
        icon: Icon(Icons.storage_outlined), label: 'Data Lokal'),
    NavigationDestination(icon: Icon(Icons.event_outlined), label: 'Sesi'),
    NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profil'),
  ];

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final profileProvider = context.watch<ProfileProvider?>();
    final uid = auth.user?.uid;
    final profile = uid == null ? null : profileProvider?.profileForUser(uid);
    final fallbackName = auth.user?.displayName?.trim().isNotEmpty == true
        ? auth.user!.displayName!.trim()
        : auth.user?.email?.split('@').first ?? 'Pengguna';
    _scheduleDiscoveryUpdate(
      uid: uid,
      profile: profile,
      fallbackName: fallbackName,
      isProfileLoading: profileProvider?.isLoading ?? false,
      hasProfileError: profileProvider?.errorMessage != null,
    );

    final pages = [
      const _HomePage(),
      const _DiscoverPage(),
      const LocalDataScreen(),
      const BookingScreen(),
      const _ProfilePage(),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final useNavigationRail = constraints.maxWidth >= 840;
        void selectDestination(int index) {
          setState(() => _selectedIndex = index);
          if (index == 2) context.read<LocalDataProvider>().loadAll();
        }

        final pageContent = SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: useNavigationRail ? 1040 : double.infinity,
              ),
              child: IndexedStack(index: _selectedIndex, children: pages),
            ),
          ),
        );

        return Scaffold(
          body: useNavigationRail
              ? Row(
                  children: [
                    NavigationRail(
                      selectedIndex: _selectedIndex,
                      labelType: NavigationRailLabelType.all,
                      destinations: _destinations
                          .map(
                            (destination) => NavigationRailDestination(
                              icon: destination.icon,
                              label: Text(destination.label),
                            ),
                          )
                          .toList(),
                      onDestinationSelected: selectDestination,
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(child: pageContent),
                  ],
                )
              : pageContent,
          bottomNavigationBar: useNavigationRail
              ? null
              : NavigationBar(
                  selectedIndex: _selectedIndex,
                  destinations: _destinations,
                  onDestinationSelected: selectDestination,
                  backgroundColor: const Color(0xFFFCFCF8),
                  indicatorColor: const Color(0xFFDDEBE3),
                ),
        );
      },
    );
  }

  void _scheduleDiscoveryUpdate({
    required String? uid,
    required ProfileDetails? profile,
    required String fallbackName,
    required bool isProfileLoading,
    required bool hasProfileError,
  }) {
    final signature = uid == null
        ? 'demo'
        : '$uid|$fallbackName|$isProfileLoading|$hasProfileError|${profile?.toEditableFields()}';
    if (_scheduledDiscoverySignature == signature) return;
    _scheduledDiscoverySignature = signature;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || context.read<AuthProvider>().user?.uid != uid) return;
      if (uid == null) {
        context.read<DiscoverProvider>().loadRecommendations();
        return;
      }
      final currentProfileProvider = context.read<ProfileProvider?>();
      unawaited(
        context.read<DiscoverProvider>().updateAccount(
              uid: uid,
              fallbackName: fallbackName,
              profile: currentProfileProvider?.profileForUser(uid),
              isProfileLoading: currentProfileProvider?.isLoading ?? false,
              hasProfileError: currentProfileProvider?.errorMessage != null,
            ),
      );
    });
  }
}

class _HomePage extends StatelessWidget {
  const _HomePage();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DiscoverProvider>();
    final featured = provider.matches.isEmpty ? null : provider.matches.first;
    final auth = context.watch<AuthProvider>();
    final profileProvider = context.watch<ProfileProvider?>();
    final profile = auth.user == null
        ? null
        : profileProvider?.profileForUser(auth.user!.uid);
    final savedName = profile?.name.trim();
    final authName = auth.user?.displayName?.trim();
    final emailName = auth.user?.email?.split('@').first.trim();
    final greetingName = savedName?.isNotEmpty == true
        ? savedName!
        : authName?.isNotEmpty == true
            ? authName!
            : emailName?.isNotEmpty == true
                ? emailName!
                : provider.currentUser.name;
    final dateLabel = _indonesianDateLabel(DateTime.now());

    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 32),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(dateLabel,
                      style: const TextStyle(
                        color: Color(0xFF6F7B72),
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      )),
                  const SizedBox(height: 8),
                  Text('Halo, $greetingName.',
                      style: const TextStyle(
                        color: Color(0xFF193A36),
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                      )),
                ],
              ),
            ),
            CircleAvatar(
              radius: 25,
              backgroundColor: const Color(0xFFDCE9DE),
              child: Text(
                greetingName.isEmpty ? '?' : greetingName.substring(0, 1),
                style: const TextStyle(
                  color: Color(0xFF1F6B57),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 26),
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: const Color(0xFF1F6B57),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.swap_horiz_rounded,
                  color: Color(0xFFFFD58A), size: 28),
              SizedBox(height: 22),
              Text('Belajar satu hal baru.\nBagikan yang kamu tahu.',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 23,
                      height: 1.16,
                      fontWeight: FontWeight.w800)),
              SizedBox(height: 10),
              Text('Skill tumbuh lebih cepat saat dipelajari bersama.',
                  style: TextStyle(color: Color(0xFFD8E8DF), fontSize: 14)),
            ],
          ),
        ),
        const SizedBox(height: 28),
        _SectionHeading(
          title: 'Skill kamu',
          action: 'Lihat profil',
          onTap: () =>
              context.findAncestorStateOfType<_AppShellState>()?._goToProfile(),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ...provider.currentUser.teachSkillIds.map(
              (skill) => _SkillTag(
                label: 'Bisa mengajar · ${_prettySkill(skill)}',
                color: const Color(0xFFE9E5D7),
              ),
            ),
            ...provider.currentUser.learnSkillIds.map(
              (skill) => _SkillTag(
                label: 'Ingin belajar · ${_prettySkill(skill)}',
                color: const Color(0xFFDCE9DE),
              ),
            ),
            if (provider.currentUser.teachSkillIds.isEmpty &&
                provider.currentUser.learnSkillIds.isEmpty)
              const Text('Tambahkan skill di profil untuk memulai.'),
          ],
        ),
        const SizedBox(height: 30),
        _SectionHeading(
          title: 'Teman yang cocok',
          action: 'Lihat semua',
          onTap: () => context
              .findAncestorStateOfType<_AppShellState>()
              ?._goToDiscover(),
        ),
        const SizedBox(height: 12),
        if (featured != null)
          _MatchCard(
            match: featured,
            onRequest: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const RequestScreen(),
              ),
            ),
          ),
      ],
    );
  }
}

class _DiscoverPage extends StatelessWidget {
  const _DiscoverPage();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DiscoverProvider>();
    final isGuest = context.watch<AuthProvider>().user == null;
    final firstLearnSkill = provider.currentUser.learnSkillIds.firstOrNull;

    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 32),
      children: [
        const Text('Temukan teman belajar',
            style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: Color(0xFF193A36))),
        const SizedBox(height: 8),
        const Text('Rekomendasi berdasarkan skill dan waktu luangmu.'),
        if (isGuest) ...[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF1D9),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'Mode pratinjau: rekomendasi ini memakai profil contoh. Masuk untuk melihat profil nyata dan mengirim permintaan.',
              ),
            ),
          ),
        ],
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const SentRequestsScreen(),
            ),
          ),
          icon: const Icon(Icons.outbox_outlined),
          label: const Text('Lihat request terkirim dari backend'),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
              color: const Color(0xFFECEFE5),
              borderRadius: BorderRadius.circular(8)),
          child: Row(
            children: [
              const Icon(Icons.auto_awesome_outlined, color: Color(0xFF1F6B57)),
              const SizedBox(width: 12),
              Expanded(
                  child: Text(
                      firstLearnSkill == null
                          ? 'Pilih skill yang ingin dipelajari di Profil'
                          : 'Rekomendasi untuk belajar ${_prettySkill(firstLearnSkill)}',
                      style: const TextStyle(
                          color: Color(0xFF193A36),
                          fontWeight: FontWeight.w700))),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (provider.state == ViewState.loading)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(28),
                  child: CircularProgressIndicator()))
        else if (provider.state == ViewState.empty)
          _EmptyRecommendations(
            message: provider.emptyMessage ?? 'Belum ada teman yang cocok.',
          )
        else if (provider.state == ViewState.error)
          _DiscoveryError(
            message: provider.errorMessage ?? 'Rekomendasi gagal dimuat.',
            onRetry: () => unawaited(provider.retry()),
          )
        else
          ...provider.matches.map((match) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _MatchCard(
                  match: match,
                  onRequest: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const RequestScreen(),
                    ),
                  ),
                ),
              )),
      ],
    );
  }
}

class _MatchCard extends StatelessWidget {
  const _MatchCard({required this.match, this.onRequest});

  final MatchResult match;
  final VoidCallback? onRequest;

  @override
  Widget build(BuildContext context) {
    final user = match.user;
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFEFA),
        border: Border.all(color: const Color(0xFFE5E8DF)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 23,
                backgroundColor: const Color(0xFFFFE7C1),
                child: Text(user.name.substring(0, 1),
                    style: const TextStyle(
                        color: Color(0xFF754C1E), fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user.name,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              color: Color(0xFF193A36))),
                      const SizedBox(height: 3),
                      Text(user.major,
                          style: const TextStyle(
                              fontSize: 12, color: Color(0xFF68736E))),
                    ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('${match.displayPercent}%',
                    style: const TextStyle(
                        color: Color(0xFF1F6B57),
                        fontSize: 20,
                        fontWeight: FontWeight.w800)),
                const Text('KECOCOKAN',
                    style: TextStyle(
                        color: Color(0xFF68736E),
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6)),
              ]),
            ],
          ),
          const SizedBox(height: 16),
          Row(children: [
            const Icon(Icons.star_rounded, color: Color(0xFFE9A64A), size: 18),
            const SizedBox(width: 4),
            Text(
                user.ratingCount == 0
                    ? 'Belum ada ulasan'
                    : user.rating.toStringAsFixed(1),
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(width: 8),
            const Text('·'),
            const SizedBox(width: 8),
            Text(
                user.learningMode == 'online'
                    ? 'Online'
                    : user.learningMode == 'offline'
                        ? 'Tatap muka'
                        : 'Fleksibel',
                style: const TextStyle(fontSize: 12, color: Color(0xFF68736E))),
          ]),
          const SizedBox(height: 14),
          Wrap(
              spacing: 7,
              runSpacing: 7,
              children: user.teachSkillIds
                  .map((skill) => _SkillTag(
                      label: 'Mengajar  ·  ${_prettySkill(skill)}',
                      color: const Color(0xFFE9E5D7)))
                  .toList()),
          if (match.isTwoWay) ...[
            const SizedBox(height: 13),
            const Row(children: [
              Icon(Icons.swap_horiz, size: 17, color: Color(0xFF1F6B57)),
              SizedBox(width: 5),
              Text('Pertukaran dua arah',
                  style: TextStyle(
                      color: Color(0xFF1F6B57),
                      fontWeight: FontWeight.w700,
                      fontSize: 12))
            ]),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onRequest,
              icon: const Icon(Icons.person_add_alt_1, size: 17),
              label: const Text('Kirim permintaan'),
              style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF1F6B57),
                  side: const BorderSide(color: Color(0xFF9CB9A8)),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6))),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfilePage extends StatefulWidget {
  const _ProfilePage();

  @override
  State<_ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<_ProfilePage> {
  String? _observedUid;
  bool _hasObservedUid = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final uid = context.read<AuthProvider>().user?.uid;
    if (_hasObservedUid && uid == _observedUid) return;
    _hasObservedUid = true;
    _observedUid = uid;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<ProfileProvider?>();
      unawaited(context.read<ProfilePhotoProvider>().loadForUser(uid));
      if (uid == null) {
        provider?.clear();
      } else if (provider != null) {
        unawaited(provider.loadCurrentProfile(uid));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<DiscoverProvider>().currentUser;
    final auth = context.watch<AuthProvider>();
    final profileProvider = context.watch<ProfileProvider?>();
    final profilePhoto = context.watch<ProfilePhotoProvider>();
    final profile = auth.user == null
        ? null
        : profileProvider?.profileForUser(auth.user!.uid);
    final savedName = profile?.name.trim();
    final authName = auth.user?.displayName?.trim();
    final emailName = auth.user?.email?.split('@').first.trim();
    final displayName = savedName?.isNotEmpty == true
        ? savedName!
        : authName?.isNotEmpty == true
            ? authName!
            : emailName?.isNotEmpty == true
                ? emailName!
                : user.name;
    final photoBelongsToCurrentUser =
        profilePhoto.isActiveForUser(auth.user?.uid);
    final photoBytes =
        photoBelongsToCurrentUser ? profilePhoto.photoBytes : null;
    final photoStatus =
        photoBelongsToCurrentUser ? profilePhoto.statusMessage : null;
    final photoError =
        photoBelongsToCurrentUser ? profilePhoto.errorMessage : null;
    final profileEducation = [profile?.major, profile?.university]
        .whereType<String>()
        .where((value) => value.trim().isNotEmpty)
        .join(' · ');
    final education = profile == null
        ? auth.user == null
            ? '${user.major} · ${user.university}'
            : profileProvider?.isLoading == true
                ? 'Memuat profil...'
                : 'Lengkapi kampus dan program studi'
        : profileEducation.isEmpty
            ? 'Lengkapi kampus dan program studi'
            : profileEducation;
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 30, 22, 32),
      children: [
        const Text('Profil',
            style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: Color(0xFF193A36))),
        const SizedBox(height: 26),
        Semantics(
          label: photoBytes == null
              ? 'Foto profil belum dipilih'
              : 'Foto profil tersimpan di perangkat',
          image: photoBytes != null,
          child: CircleAvatar(
            radius: 38,
            backgroundColor: const Color(0xFFDCE9DE),
            foregroundImage:
                photoBytes == null ? null : MemoryImage(photoBytes),
            child: photoBytes == null
                ? Text(displayName.isEmpty ? '?' : displayName.substring(0, 1),
                    style: const TextStyle(
                        fontSize: 28,
                        color: Color(0xFF1F6B57),
                        fontWeight: FontWeight.w800))
                : null,
          ),
        ),
        const SizedBox(height: 14),
        Center(
            child: Text(displayName,
                style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF193A36)))),
        const SizedBox(height: 5),
        Center(child: Text(education, textAlign: TextAlign.center)),
        const SizedBox(height: 30),
        const _SectionHeading(title: 'Bisa mengajar'),
        const SizedBox(height: 10),
        Wrap(
            spacing: 8,
            children: user.teachSkillIds
                .map((skill) => _SkillTag(
                    label: _prettySkill(skill), color: const Color(0xFFE9E5D7)))
                .toList()),
        const SizedBox(height: 24),
        const _SectionHeading(title: 'Ingin belajar'),
        const SizedBox(height: 10),
        Wrap(
            spacing: 8,
            children: user.learnSkillIds
                .map((skill) => _SkillTag(
                    label: _prettySkill(skill), color: const Color(0xFFDCE9DE)))
                .toList()),
        const SizedBox(height: 24),
        ListTile(
            leading: Icon(Icons.schedule_outlined),
            title: Text('Ketersediaan'),
            subtitle: Text(
              user.availability.isEmpty
                  ? 'Belum diatur'
                  : user.availability
                      .map((slot) => supportedAvailabilityLabels[slot] ?? slot)
                      .join(', '),
            )),
        ListTile(
            leading: Icon(Icons.laptop_mac_outlined),
            title: Text('Mode belajar'),
            subtitle: Text(switch (user.learningMode) {
              'offline' => 'Tatap muka',
              'flexible' => 'Fleksibel',
              _ => 'Online',
            })),
        const SizedBox(height: 12),
        Semantics(
          liveRegion: true,
          child: Text(
            photoStatus ??
                'Foto profil kamera hanya disimpan di perangkat/browser ini; foto tidak diunggah.',
            style: const TextStyle(fontSize: 12, color: Color(0xFF68736E)),
          ),
        ),
        if (photoError != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                photoError,
                style: const TextStyle(color: Color(0xFFB3261E)),
              ),
            ),
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: !photoBelongsToCurrentUser || profilePhoto.isLoading
              ? null
              : profilePhoto.capture,
          icon: profilePhoto.isLoading
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.camera_alt_outlined),
          label: Text(profilePhoto.isLoading
              ? 'Menyiapkan foto...'
              : 'Ambil foto profil'),
        ),
        if (photoBytes != null)
          TextButton.icon(
            onPressed: !photoBelongsToCurrentUser || profilePhoto.isLoading
                ? null
                : profilePhoto.removePhoto,
            icon: const Icon(Icons.delete_outline),
            label: const Text('Hapus foto lokal'),
          ),
        const SizedBox(height: 18),
        if (auth.user == null)
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AuthScreen()),
            ),
            icon: const Icon(Icons.login),
            label: const Text('Masuk atau daftar dengan Firebase'),
          )
        else ...[
          if (profileProvider?.errorMessage != null)
            Semantics(
              liveRegion: true,
              child: Text(
                profileProvider!.errorMessage!,
                style: const TextStyle(color: Color(0xFFB3261E)),
              ),
            ),
          if (profileProvider != null)
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ProfileEditScreen(uid: auth.user!.uid),
                ),
              ),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit profil'),
            ),
          const SizedBox(height: 8),
          Center(
              child: Text('Firebase: ${auth.user!.email ?? auth.user!.uid}')),
          const SizedBox(height: 8),
          if (auth.errorMessage != null)
            Semantics(
              liveRegion: true,
              child: Text(
                auth.errorMessage!,
                style: const TextStyle(color: Color(0xFFB3261E)),
              ),
            ),
          OutlinedButton.icon(
            onPressed: auth.state == ViewState.loading ? null : auth.logout,
            icon: const Icon(Icons.logout),
            label: auth.state == ViewState.loading
                ? const Text('Sedang keluar...')
                : const Text('Keluar dari Firebase'),
          ),
        ],
      ],
    );
  }
}

class _EmptyRecommendations extends StatelessWidget {
  const _EmptyRecommendations({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Column(children: [
          const Icon(Icons.search_off, size: 38, color: Color(0xFF839087)),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
        ]),
      );
}

class _DiscoveryError extends StatelessWidget {
  const _DiscoveryError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(Icons.cloud_off_outlined, size: 38),
            const SizedBox(height: 10),
            Text(message, textAlign: TextAlign.center),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba lagi'),
            ),
          ],
        ),
      );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, this.action, this.onTap});

  final String title;
  final String? action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
            child: Text(title,
                style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF193A36)))),
        if (action != null)
          TextButton(
              onPressed: onTap,
              child: Text(action!, style: const TextStyle(fontSize: 12))),
      ]);
}

class _SkillTag extends StatelessWidget {
  const _SkillTag({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration:
            BoxDecoration(color: color, borderRadius: BorderRadius.circular(5)),
        child: Text(label,
            style: const TextStyle(
                fontSize: 11,
                color: Color(0xFF3D5147),
                fontWeight: FontWeight.w600)),
      );
}

String _prettySkill(String skill) => skill
    .split('-')
    .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
    .join('/');

String _indonesianDateLabel(DateTime date) {
  const weekdays = [
    'SENIN',
    'SELASA',
    'RABU',
    'KAMIS',
    'JUMAT',
    'SABTU',
    'MINGGU',
  ];
  const months = [
    'JANUARI',
    'FEBRUARI',
    'MARET',
    'APRIL',
    'MEI',
    'JUNI',
    'JULI',
    'AGUSTUS',
    'SEPTEMBER',
    'OKTOBER',
    'NOVEMBER',
    'DESEMBER',
  ];
  return '${weekdays[date.weekday - 1]}, ${date.day} ${months[date.month - 1]}';
}
