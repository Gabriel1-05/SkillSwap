import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../models/match_result.dart';
import '../models/learning_models.dart';
import '../models/profile_details.dart';
import '../models/view_state.dart';
import '../models/workflow_models.dart';
import 'auth_screen.dart';
import 'booking_screen.dart';
import 'local_data_screen.dart';
import 'request_screen.dart';
import 'profile_edit_screen.dart';
import 'sent_requests_screen.dart';
import 'chat_screen.dart';
import '../providers/discover_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/booking_provider.dart';
import '../providers/local_data_provider.dart';
import '../providers/profile_photo_provider.dart';
import '../providers/profile_provider.dart';
import '../providers/review_provider.dart';
import '../providers/sent_request_provider.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;
  String? _scheduledDiscoverySignature;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<LocalDataProvider?>()?.loadAll();
    });
  }

  void _goToDiscover() => setState(() => _selectedIndex = 1);
  void _goToBooking() => setState(() => _selectedIndex = 3);
  void _goToProfile() => setState(() => _selectedIndex = 4);

  List<NavigationDestination> _buildDestinations({
    required int pendingIncoming,
    required int acceptedCount,
  }) =>
      [
        const NavigationDestination(
            icon: Icon(Icons.home_outlined), label: 'Beranda'),
        NavigationDestination(
          icon: Badge.count(
            count: pendingIncoming,
            isLabelVisible: pendingIncoming > 0,
            backgroundColor: AppColors.danger,
            child: const Icon(Icons.travel_explore),
          ),
          label: 'Temukan',
        ),
        const NavigationDestination(
            icon: Icon(Icons.storage_outlined), label: 'Data Lokal'),
        NavigationDestination(
          icon: Badge.count(
            count: acceptedCount,
            isLabelVisible: acceptedCount > 0,
            backgroundColor: AppColors.pine,
            child: const Icon(Icons.event_outlined),
          ),
          label: 'Sesi',
        ),
        const NavigationDestination(
            icon: Icon(Icons.person_outline), label: 'Profil'),
      ];

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final profileProvider = context.watch<ProfileProvider?>();
    final sentRequestProvider = context.watch<SentRequestProvider?>();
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
    _scheduleNotificationSync(uid: uid, sentProvider: sentRequestProvider);

    final pendingIncoming =
        uid == null ? 0 : (sentRequestProvider?.pendingIncomingCount ?? 0);
    final acceptedCount =
        uid == null ? 0 : (sentRequestProvider?.acceptedCount ?? 0);
    final destinations = _buildDestinations(
      pendingIncoming: pendingIncoming,
      acceptedCount: acceptedCount,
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
          if (index == 3 && uid != null) {
            unawaited(context.read<BookingProvider>().loadAcceptedSkillSwaps());
          }
        }

        final pageContent = Stack(
          children: [
            const Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _EditorialCanvasPainter(),
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: useNavigationRail ? 1040 : double.infinity,
                  ),
                  child: IndexedStack(index: _selectedIndex, children: pages),
                ),
              ),
            ),
          ],
        );

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            statusBarBrightness: Brightness.light,
            systemNavigationBarColor: AppColors.surface,
            systemNavigationBarIconBrightness: Brightness.dark,
          ),
          child: Scaffold(
            body: useNavigationRail
                ? Row(
                    children: [
                      NavigationRail(
                        selectedIndex: _selectedIndex,
                        labelType: NavigationRailLabelType.all,
                        leading: Padding(
                          padding: const EdgeInsets.only(top: 10, bottom: 18),
                          child: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: AppColors.ink,
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: const [
                                BoxShadow(
                                  color: AppColors.lime,
                                  offset: Offset(2, 2),
                                  blurRadius: 0,
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.swap_horiz_rounded,
                              color: AppColors.lime,
                              size: 22,
                            ),
                          ),
                        ),
                        destinations: destinations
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
                : DecoratedBox(
                    decoration: const BoxDecoration(
                      border: Border(
                        top: BorderSide(color: AppColors.ink, width: 1.3),
                      ),
                    ),
                    child: NavigationBar(
                      selectedIndex: _selectedIndex,
                      destinations: destinations,
                      onDestinationSelected: selectDestination,
                    ),
                  ),
          ),
        );
      },
    );
  }

  void _scheduleNotificationSync({
    required String? uid,
    required SentRequestProvider? sentProvider,
  }) {
    if (sentProvider == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      sentProvider.syncUser(uid);
      final notification = sentProvider.takeNextNotification();
      if (notification == null) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 5),
            content: Text(notification.message),
            action: SnackBarAction(
              label: notification.type == AppNotificationType.requestAccepted
                  ? 'Jadwalkan'
                  : 'Lihat',
              textColor: const Color(0xFFFFD58A),
              onPressed: () {
                if (!mounted) return;
                if (notification.type == AppNotificationType.requestAccepted) {
                  _goToBooking();
                  unawaited(
                    context.read<BookingProvider>().loadAcceptedSkillSwaps(),
                  );
                } else {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SentRequestsScreen(),
                    ),
                  );
                }
              },
            ),
          ),
        );
    });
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
    final isGuest = auth.user == null;
    final greetingName = isGuest
        ? 'Tamu'
        : savedName?.isNotEmpty == true
            ? savedName!
            : authName?.isNotEmpty == true
                ? authName!
                : emailName?.isNotEmpty == true
                    ? emailName!
                    : 'Pengguna';
    final dateLabel = _indonesianDateLabel(DateTime.now());

    final teachSkills =
        isGuest ? const <String>[] : provider.currentUser.teachSkillIds;
    final learnSkills =
        isGuest ? const <String>[] : provider.currentUser.learnSkillIds;
    final teachCount = teachSkills.length;
    final learnCount = learnSkills.length;
    final topPercent = isGuest ? null : featured?.displayPercent;
    final bookingProvider = context.watch<BookingProvider?>();
    final nearestSession = isGuest
        ? null
        : _pickNearestSession(bookingProvider?.sessions ?? const []);
    final nearestBooking = nearestSession == null
        ? null
        : SessionBookingDraft(
            requestId: nearestSession.requestId,
            skillId: nearestSession.skillId,
            teacherId: nearestSession.teacherId,
            learnerId: nearestSession.learnerId,
            date: DateUtils.dateOnly(nearestSession.startAt),
            startTime: nearestSession.startAt,
            endTime: nearestSession.endAt,
            mode: nearestSession.mode,
            meetingLink: nearestSession.meetingLink,
          );
    final nearestPartner = nearestBooking == null
        ? null
        : bookingProvider?.acceptedSkillSwaps
            .where((swap) => swap.requestId == nearestBooking.requestId)
            .firstOrNull
            ?.partnerName;

    final nextSessionSection = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeading(
          eyebrow: 'BERIKUTNYA',
          title: 'Sesi terdekat',
          actionIcon: Icons.chevron_right_rounded,
          onTap: () =>
              context.findAncestorStateOfType<_AppShellState>()?._goToBooking(),
        ),
        const SizedBox(height: 12),
        _NearestSessionCard(
          isGuest: isGuest,
          booking: nearestBooking,
          partnerName: nearestPartner,
          onOpenBooking: () =>
              context.findAncestorStateOfType<_AppShellState>()?._goToBooking(),
          onSignIn: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const AuthScreen()),
          ),
        ),
      ],
    );

    final matchSection = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeading(
          eyebrow: 'BERDASARKAN SKILL-MU',
          title: 'Partner paling cocok',
          action: 'Lihat semua',
          onTap: () => context
              .findAncestorStateOfType<_AppShellState>()
              ?._goToDiscover(),
        ),
        const SizedBox(height: 12),
        if (isGuest)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.ink, width: 1.3),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.pineSoft,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: AppColors.indigo.withValues(alpha: 0.35),
                    ),
                  ),
                  child: const Icon(Icons.lock_outline_rounded,
                      size: 20, color: AppColors.indigo),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Masuk terlebih dahulu untuk melihat teman belajar yang cocok dengan skill-mu.',
                    style: TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
          )
        else if (featured != null)
          _MatchCard(
            match: featured,
            onRequest: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => RequestScreen(
                  initialCandidateId: featured.user.id,
                ),
              ),
            ),
          )
        else
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.ink, width: 1.3),
              boxShadow: [
                BoxShadow(
                  color: AppColors.ink.withValues(alpha: 0.10),
                  offset: const Offset(0, 3),
                  blurRadius: 0,
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.ink, width: 1.1),
                  ),
                  child: const Icon(Icons.person_search_outlined,
                      size: 20, color: AppColors.ink),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    provider.state == ViewState.loading
                        ? 'Sedang mencari partner yang cocok dengan skill-mu...'
                        : provider.emptyMessage ??
                            'Belum ada partner dengan skill yang cocok.',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
      ],
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 32),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(dateLabel,
                      style: const TextStyle(
                        color: AppColors.inkMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                      )),
                  const SizedBox(height: 6),
                  Text('Halo, $greetingName.',
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                      )),
                ],
              ),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () {
                if (isGuest) {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const AuthScreen()),
                  );
                } else {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SentRequestsScreen(),
                    ),
                  );
                }
              },
              child: Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.ink, width: 1.4),
                ),
                child: Badge(
                  isLabelVisible: !isGuest &&
                      (context
                                  .watch<SentRequestProvider?>()
                                  ?.pendingIncomingCount ??
                              0) >
                          0,
                  backgroundColor: AppColors.ochre,
                  smallSize: 8,
                  child: const Icon(
                    Icons.notifications_none_rounded,
                    color: AppColors.ink,
                    size: 22,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        if (!isGuest &&
            (context.watch<SentRequestProvider?>()?.pendingIncomingCount ?? 0) >
                0) ...[
          _PendingRequestAlert(
            count: context.watch<SentRequestProvider?>()!.pendingIncomingCount,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const SentRequestsScreen(),
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
        _HeroBanner(
          onExplore: () => context
              .findAncestorStateOfType<_AppShellState>()
              ?._goToDiscover(),
        ),
        const SizedBox(height: 14),
        _StatStrip(
          teachCount: teachCount,
          learnCount: learnCount,
          topPercent: topPercent,
        ),
        if (!isGuest) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _QuickActionTile(
                  icon: Icons.edit_outlined,
                  label: 'Edit profil',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ProfileEditScreen(uid: auth.user!.uid),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickActionTile(
                  icon: Icons.event_available_outlined,
                  label: 'Jadwalkan sesi',
                  onTap: () => context
                      .findAncestorStateOfType<_AppShellState>()
                      ?._goToBooking(),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 26),
        nextSessionSection,
        const SizedBox(height: 26),
        matchSection,
        if (!isGuest) ...[
          const SizedBox(height: 26),
          _SectionHeading(
            eyebrow: 'KEAHLIAN',
            title: 'Skill kamu',
            action: 'Lihat profil',
            onTap: () => context
                .findAncestorStateOfType<_AppShellState>()
                ?._goToProfile(),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.ink, width: 1.3),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ...teachSkills.map(
                  (skill) => _SkillTag(
                    label: 'Bisa mengajar · ${_prettySkill(skill)}',
                    color: AppColors.surfaceMuted,
                    dotColor: AppColors.ochre,
                  ),
                ),
                ...learnSkills.map(
                  (skill) => _SkillTag(
                    label: 'Ingin belajar · ${_prettySkill(skill)}',
                    color: AppColors.pineSoft,
                    dotColor: AppColors.pine,
                  ),
                ),
                if (teachSkills.isEmpty && learnSkills.isEmpty)
                  const Text('Tambahkan skill di profil untuk memulai.'),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _DiscoverPage extends StatefulWidget {
  const _DiscoverPage();

  @override
  State<_DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends State<_DiscoverPage> {
  final _searchController = TextEditingController();
  String _selectedCategory = 'Semua kategori';

  static const _categories = <String, Set<String>?>{
    'Semua kategori': null,
    'Programming': {'python', 'html-css', 'data-science'},
    'Design': {'ui-ux', 'photoshop'},
    'Business': {'entrepreneurship'},
    'Academic': {'data-science', 'academic-writing'},
    'Language': {'english'},
    'Creative': {'music-production', 'photoshop'},
    'Marketing': {'digital-marketing'},
    'Productivity': {'public-speaking', 'time-management'},
  };

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DiscoverProvider>();
    final isGuest = context.watch<AuthProvider>().user == null;
    final firstLearnSkill = provider.currentUser.learnSkillIds.firstOrNull;
    final query = _searchController.text.trim().toLowerCase();
    final categorySkills = _categories[_selectedCategory];
    final filteredMatches = provider.matches.where((match) {
      final user = match.user;
      final hasCategory = categorySkills == null ||
          user.teachSkillIds.any(categorySkills.contains);
      final hasQuery = query.isEmpty ||
          user.name.toLowerCase().contains(query) ||
          user.teachSkillIds.any((skill) =>
              skill.toLowerCase().contains(query) ||
              _prettySkill(skill).toLowerCase().contains(query));
      return hasCategory && hasQuery;
    }).toList(growable: false);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      children: [
        const Text('Temukan teman belajar',
            style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                color: AppColors.ink)),
        const SizedBox(height: 6),
        const Text('Rekomendasi berdasarkan skill dan waktu luangmu.'),
        if (isGuest) ...[
          const SizedBox(height: 20),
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
                        'Masuk terlebih dahulu untuk menemukan teman belajar',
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
                  'Daftar atau masuk agar kami bisa mencocokkan teman belajar sesuai skill dan jadwalmu.',
                  style: TextStyle(fontSize: 13.5),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const AuthScreen()),
                  ),
                  icon: const Icon(Icons.login),
                  label: const Text('Masuk atau daftar'),
                ),
              ],
            ),
          ),
        ] else ...[
          const SizedBox(height: 16),
          Builder(
            builder: (context) {
              final pending =
                  context.watch<SentRequestProvider?>()?.pendingIncomingCount ??
                      0;
              return OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SentRequestsScreen(),
                  ),
                ),
                icon: Badge.count(
                  count: pending,
                  isLabelVisible: pending > 0,
                  backgroundColor: AppColors.danger,
                  child: const Icon(Icons.inbox_outlined, size: 18),
                ),
                label: Text(pending > 0
                    ? 'Permintaan masuk & terkirim ($pending baru)'
                    : 'Permintaan masuk & terkirim'),
              );
            },
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ChatsScreen()),
            ),
            icon: const Icon(Icons.chat_bubble_outline),
            label: const Text('Buka chat'),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: AppColors.pineSoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.tune_rounded,
                      size: 18, color: AppColors.pine),
                ),
                const SizedBox(width: 12),
                Expanded(
                    child: Text(
                        firstLearnSkill == null
                            ? 'Pilih skill yang ingin dipelajari di Profil'
                            : 'Rekomendasi untuk belajar ${_prettySkill(firstLearnSkill)}',
                        style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700))),
              ],
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Cari nama atau skill yang diajarkan',
              suffixIcon: query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Hapus pencarian',
                      onPressed: () {
                        _searchController.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.close),
                    ),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _selectedCategory,
            decoration: const InputDecoration(
              labelText: 'Kategori skill',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.filter_list),
            ),
            items: _categories.keys
                .map((category) => DropdownMenuItem(
                      value: category,
                      child: Text(category),
                    ))
                .toList(growable: false),
            onChanged: (value) => setState(() {
              _selectedCategory = value ?? 'Semua kategori';
            }),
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
          else if (filteredMatches.isEmpty)
            _EmptyRecommendations(
              message: provider.matches.isEmpty
                  ? provider.emptyMessage ?? 'Belum ada teman yang cocok.'
                  : 'Tidak ada hasil untuk pencarian dan kategori ini.',
            )
          else
            ...filteredMatches.map((match) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _MatchCard(
                    match: match,
                    onRequest: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => RequestScreen(
                          initialCandidateId: match.user.id,
                        ),
                      ),
                    ),
                  ),
                )),
        ],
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
    final currentUser = context.watch<DiscoverProvider>().currentUser;
    final teachLabel = currentUser.teachSkillIds.isEmpty
        ? null
        : _prettySkill(currentUser.teachSkillIds.first);
    final learnLabel = user.teachSkillIds.isEmpty
        ? null
        : _prettySkill(user.teachSkillIds.first);
    final initials = user.name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.ink, width: 1.4),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.ochre,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: AppColors.ink, width: 1.4),
                ),
                child: Text(
                  initials.isEmpty ? '?' : initials,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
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
                              letterSpacing: -0.2,
                              color: AppColors.ink)),
                      const SizedBox(height: 3),
                      Text(user.major,
                          style: const TextStyle(
                              fontSize: 12.5, color: AppColors.inkMuted)),
                    ]),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                decoration: BoxDecoration(
                  color: AppColors.lime,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: AppColors.ink, width: 1.4),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      '${match.displayPercent}%',
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        height: 1.05,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const Text(
                      'COCOK',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 8.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (learnLabel != null || teachLabel != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: const BoxDecoration(
                color: AppColors.surfaceMuted,
                border: Border(
                  left: BorderSide(color: AppColors.indigo, width: 3),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'KAMU BELAJAR',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                            color: AppColors.inkMuted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          learnLabel ?? '-',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Icon(Icons.swap_horiz_rounded,
                        size: 20, color: AppColors.indigo),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'KAMU AJARKAN',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                            color: AppColors.inkMuted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          teachLabel ?? '-',
                          textAlign: TextAlign.end,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(children: [
            const Icon(Icons.star_rounded, color: AppColors.ochre, size: 18),
            const SizedBox(width: 4),
            Text(
                user.ratingCount == 0
                    ? 'Belum ada ulasan'
                    : user.rating.toStringAsFixed(1),
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink)),
            const SizedBox(width: 8),
            const Text('·', style: TextStyle(color: AppColors.inkMuted)),
            const SizedBox(width: 8),
            Icon(
              user.learningMode == 'offline'
                  ? Icons.place_outlined
                  : Icons.laptop_mac_outlined,
              size: 14,
              color: AppColors.inkMuted,
            ),
            const SizedBox(width: 4),
            Text(
                user.learningMode == 'online'
                    ? 'Online'
                    : user.learningMode == 'offline'
                        ? 'Tatap muka'
                        : 'Fleksibel',
                style:
                    const TextStyle(fontSize: 12.5, color: AppColors.inkMuted)),
          ]),
          const SizedBox(height: 12),
          Wrap(
              spacing: 7,
              runSpacing: 7,
              children: user.teachSkillIds
                  .map((skill) => _SkillTag(
                      label: 'Mengajar · ${_prettySkill(skill)}',
                      color: AppColors.surfaceMuted,
                      dotColor: AppColors.ochre))
                  .toList()),
          if (match.isTwoWay) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.pineSoft,
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.swap_horiz_rounded,
                      size: 16, color: AppColors.indigo),
                  SizedBox(width: 6),
                  Text('Pertukaran dua arah',
                      style: TextStyle(
                          color: AppColors.indigo,
                          fontWeight: FontWeight.w700,
                          fontSize: 12))
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onRequest,
              icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
              label: const Text('Kirim permintaan'),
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
        unawaited(
          context.read<ReviewProvider?>()?.loadReceived(uid) ??
              Future<void>.value(),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<DiscoverProvider>().currentUser;
    final auth = context.watch<AuthProvider>();
    final profileProvider = context.watch<ProfileProvider?>();
    final profilePhoto = context.watch<ProfilePhotoProvider>();
    final reviewProvider = context.watch<ReviewProvider?>();
    final receivedReviews =
        reviewProvider?.receivedReviews ?? const <ReviewRecord>[];
    final profile = auth.user == null
        ? null
        : profileProvider?.profileForUser(auth.user!.uid);
    final isGuest = auth.user == null;
    final savedName = profile?.name.trim();
    final authName = auth.user?.displayName?.trim();
    final emailName = auth.user?.email?.split('@').first.trim();
    final displayName = isGuest
        ? 'Mode Tamu'
        : savedName?.isNotEmpty == true
            ? savedName!
            : authName?.isNotEmpty == true
                ? authName!
                : emailName?.isNotEmpty == true
                    ? emailName!
                    : 'Pengguna';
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
    final education = isGuest
        ? 'Belum masuk'
        : profile == null
            ? profileProvider?.isLoading == true
                ? 'Memuat profil...'
                : 'Lengkapi kampus dan program studi'
            : profileEducation.isEmpty
                ? 'Lengkapi kampus dan program studi'
                : profileEducation;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      children: [
        const Text('Profil',
            style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                color: AppColors.ink)),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.ink, width: 1.4),
            boxShadow: const [
              BoxShadow(
                color: AppColors.lime,
                offset: Offset(4, 4),
                blurRadius: 0,
              ),
            ],
          ),
          child: Column(
            children: [
              Semantics(
                label: photoBytes == null
                    ? 'Foto profil belum dipilih'
                    : 'Foto profil tersimpan di perangkat',
                image: photoBytes != null,
                child: CircleAvatar(
                  radius: 40,
                  backgroundColor: AppColors.pineSoft,
                  foregroundImage:
                      photoBytes == null ? null : MemoryImage(photoBytes),
                  child: photoBytes == null
                      ? (isGuest
                          ? const Icon(Icons.person_outline_rounded,
                              size: 36, color: AppColors.pine)
                          : Text(
                              displayName.isEmpty
                                  ? '?'
                                  : displayName.substring(0, 1).toUpperCase(),
                              style: const TextStyle(
                                  fontSize: 28,
                                  color: AppColors.pine,
                                  fontWeight: FontWeight.w800)))
                      : null,
                ),
              ),
              const SizedBox(height: 14),
              Text(displayName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      color: AppColors.ink)),
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  education,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.inkMuted,
                  ),
                ),
              ),
              if (!isGuest) ...[
                const SizedBox(height: 8),
                Text(
                  profile == null || profile.ratingCount == 0
                      ? 'Belum ada rating'
                      : '★ ${profile.rating.toStringAsFixed(1)} · ${profile.ratingCount} review',
                  style: const TextStyle(
                    color: AppColors.ochreInk,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (isGuest) ...[
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surfaceWarm,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFEBD3A9)),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.lock_outline_rounded,
                    size: 20, color: AppColors.ochreInk),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Masuk atau daftar terlebih dahulu untuk mengisi profil kampus, memilih skill, mengatur ketersediaan, dan mengirim permintaan belajar.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.ochreInk,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AuthScreen()),
            ),
            icon: const Icon(Icons.login),
            label: const Text('Masuk atau daftar'),
          ),
        ] else ...[
          const SizedBox(height: 22),
          const _SectionHeading(title: 'Bisa mengajar'),
          const SizedBox(height: 10),
          if (user.teachSkillIds.isEmpty)
            const Text('Belum ada skill mengajar yang dipilih.')
          else
            Wrap(
                spacing: 8,
                runSpacing: 8,
                children: user.teachSkillIds
                    .map((skill) => _SkillTag(
                        label: _prettySkill(skill),
                        color: AppColors.surfaceMuted,
                        dotColor: AppColors.ochre))
                    .toList()),
          const SizedBox(height: 20),
          const _SectionHeading(title: 'Ingin belajar'),
          const SizedBox(height: 10),
          if (user.learnSkillIds.isEmpty)
            const Text('Belum ada skill belajar yang dipilih.')
          else
            Wrap(
                spacing: 8,
                runSpacing: 8,
                children: user.learnSkillIds
                    .map((skill) => _SkillTag(
                        label: _prettySkill(skill),
                        color: AppColors.pineSoft,
                        dotColor: AppColors.pine))
                    .toList()),
          const SizedBox(height: 22),
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.ink, width: 1.35),
            ),
            child: Column(
              children: [
                ListTile(
                    leading: const Icon(Icons.school_outlined),
                    title: const Text('Tahun angkatan',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle:
                        Text(profile?.year?.toString() ?? 'Belum diatur')),
                const Divider(),
                ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceMuted,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.schedule_outlined,
                          size: 20, color: AppColors.pine),
                    ),
                    title: const Text('Ketersediaan',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(
                      user.availability.isEmpty
                          ? 'Belum diatur'
                          : user.availability
                              .map((slot) =>
                                  supportedAvailabilityLabels[slot] ?? slot)
                              .join(', '),
                    )),
                const Divider(),
                ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceMuted,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.laptop_mac_outlined,
                          size: 20, color: AppColors.pine),
                    ),
                    title: const Text('Mode belajar',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(switch (user.learningMode) {
                      'offline' => 'Tatap muka',
                      'flexible' => 'Fleksibel',
                      _ => 'Online',
                    })),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const _SectionHeading(title: 'Ulasan diterima'),
          const SizedBox(height: 8),
          if (reviewProvider?.state == ViewState.loading &&
              receivedReviews.isEmpty)
            const LinearProgressIndicator()
          else if (reviewProvider?.state == ViewState.error)
            Text(reviewProvider?.errorMessage ?? 'Ulasan gagal dimuat.')
          else if (receivedReviews.isEmpty)
            const Text('Belum ada ulasan untuk ditampilkan.')
          else
            ...receivedReviews.map((review) => Card(
                  child: ListTile(
                    leading: const Icon(Icons.star, color: AppColors.ochre),
                    title: Text('${review.rating} dari 5'),
                    subtitle: Text(
                      review.comment.isEmpty
                          ? 'Tanpa komentar'
                          : review.comment,
                    ),
                    trailing: Text(
                      DateFormat('d MMM yyyy', 'id_ID')
                          .format(review.createdAt.toLocal()),
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                )),
          const SizedBox(height: 16),
          Semantics(
            liveRegion: true,
            child: Text(
              photoStatus ??
                  'Foto profil kamera hanya disimpan di perangkat/browser ini; foto tidak diunggah.',
              style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
            ),
          ),
          if (photoError != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  photoError,
                  style: const TextStyle(color: AppColors.danger),
                ),
              ),
            ),
          const SizedBox(height: 10),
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
          const SizedBox(height: 14),
          if (profileProvider?.errorMessage != null)
            Semantics(
              liveRegion: true,
              child: Text(
                profileProvider!.errorMessage!,
                style: const TextStyle(color: AppColors.danger),
              ),
            ),
          if (profileProvider != null)
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ProfileEditScreen(uid: auth.user!.uid),
                ),
              ),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit profil'),
            ),
          const SizedBox(height: 10),
          Center(
              child: Text('Akun: ${auth.user!.email ?? auth.user!.uid}',
                  style: const TextStyle(
                      fontSize: 12.5, color: AppColors.inkMuted))),
          const SizedBox(height: 10),
          if (auth.errorMessage != null)
            Semantics(
              liveRegion: true,
              child: Text(
                auth.errorMessage!,
                style: const TextStyle(color: AppColors.danger),
              ),
            ),
          OutlinedButton.icon(
            onPressed: auth.state == ViewState.loading ? null : auth.logout,
            icon: const Icon(Icons.logout),
            label: auth.state == ViewState.loading
                ? const Text('Sedang keluar...')
                : const Text('Keluar'),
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
  const _SectionHeading({
    required this.title,
    this.eyebrow,
    this.action,
    this.actionIcon,
    this.onTap,
  });

  final String? eyebrow;
  final String title;
  final String? action;
  final IconData? actionIcon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (eyebrow != null) ...[
            Text(
              eyebrow!,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
                color: AppColors.inkMuted,
              ),
            ),
            const SizedBox(height: 2),
          ],
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: AppColors.ink,
                  ),
                ),
              ),
              if (action != null || actionIcon != null) ...[
                Container(
                  width: 1.2,
                  height: 18,
                  color: AppColors.ink.withValues(alpha: 0.35),
                ),
                if (action != null)
                  TextButton(
                    onPressed: onTap,
                    child:
                        Text(action!, style: const TextStyle(fontSize: 12.5)),
                  )
                else
                  IconButton(
                    onPressed: onTap,
                    tooltip: 'Lihat sesi',
                    icon: Icon(actionIcon, color: AppColors.ink, size: 22),
                    constraints:
                        const BoxConstraints(minWidth: 40, minHeight: 36),
                  ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Container(height: 1.2, color: AppColors.ink.withValues(alpha: 0.8)),
        ],
      );
}

LearningSession? _pickNearestSession(List<LearningSession> sessions) {
  final now = DateTime.now();
  final upcoming = sessions
      .where((session) =>
          (session.status == 'upcoming' || session.status == 'ongoing') &&
          !session.endAt.isBefore(now))
      .toList()
    ..sort((a, b) => a.startAt.compareTo(b.startAt));
  return upcoming.firstOrNull;
}

class _NearestSessionCard extends StatelessWidget {
  const _NearestSessionCard({
    required this.isGuest,
    required this.booking,
    required this.partnerName,
    required this.onOpenBooking,
    required this.onSignIn,
  });

  final bool isGuest;
  final SessionBookingDraft? booking;
  final String? partnerName;
  final VoidCallback onOpenBooking;
  final VoidCallback onSignIn;

  static const _shortMonths = [
    'JAN',
    'FEB',
    'MAR',
    'APR',
    'MEI',
    'JUN',
    'JUL',
    'AGU',
    'SEP',
    'OKT',
    'NOV',
    'DES',
  ];

  String _timeEyebrow(SessionBookingDraft b) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(b.date.year, b.date.month, b.date.day);
    final hh = b.startTime.hour.toString().padLeft(2, '0');
    final mm = b.startTime.minute.toString().padLeft(2, '0');
    if (target == today) return 'HARI INI · $hh.$mm';
    if (target == today.add(const Duration(days: 1))) {
      return 'BESOK · $hh.$mm';
    }
    return '${b.date.day} ${_shortMonths[b.date.month - 1]} · $hh.$mm';
  }

  @override
  Widget build(BuildContext context) {
    if (booking == null) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.ink, width: 1.3),
          boxShadow: [
            BoxShadow(
              color: AppColors.ink.withValues(alpha: 0.12),
              offset: const Offset(0, 3),
              blurRadius: 0,
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.ochre,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: AppColors.ink, width: 1.2),
              ),
              child: const Icon(
                Icons.event_available_outlined,
                color: Colors.white,
                size: 24,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'BELUM ADA SESI',
                    style: TextStyle(
                      color: AppColors.indigo,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.9,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    isGuest
                        ? 'Masuk untuk menjadwalkan sesi'
                        : 'Belum ada sesi terjadwal',
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isGuest
                        ? 'Terima permintaan SkillSwap lalu atur jadwal belajarmu.'
                        : 'Atur jadwal sesi dari tab Sesi setelah permintaan diterima.',
                    style: const TextStyle(
                      color: AppColors.inkMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            FilledButton(
              onPressed: isGuest ? onSignIn : onOpenBooking,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              child: Text(isGuest ? 'Masuk' : 'Jadwalkan'),
            ),
          ],
        ),
      );
    }

    final b = booking!;
    final durationMinutes = b.endTime.difference(b.startTime).inMinutes;
    final isOnline = b.mode == 'online';
    final monthLabel = _shortMonths[(b.date.month - 1).clamp(0, 11)];

    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onOpenBooking,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.ink, width: 1.4),
          boxShadow: [
            BoxShadow(
              color: AppColors.ink.withValues(alpha: 0.14),
              offset: const Offset(0, 3),
              blurRadius: 0,
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 58,
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.ochre,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${b.date.day}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      height: 1.05,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    monthLabel,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _timeEyebrow(b),
                    style: const TextStyle(
                      color: AppColors.indigo,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.9,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    _prettySkill(b.skillId),
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    partnerName?.isNotEmpty == true
                        ? 'bersama $partnerName'
                        : 'Sesi SkillSwap terjadwal',
                    style: const TextStyle(
                      color: AppColors.inkMuted,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      if (durationMinutes > 0)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.schedule_outlined,
                                size: 13, color: AppColors.inkMuted),
                            const SizedBox(width: 4),
                            Text(
                              '$durationMinutes menit',
                              style: const TextStyle(
                                color: AppColors.inkMuted,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isOnline
                                ? Icons.videocam_outlined
                                : Icons.place_outlined,
                            size: 13,
                            color: AppColors.inkMuted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isOnline ? 'Online' : 'Tatap muka',
                            style: const TextStyle(
                              color: AppColors.inkMuted,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.pineSoft,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: AppColors.indigo.withValues(alpha: 0.45),
                  width: 1.2,
                ),
              ),
              child: Icon(
                isOnline ? Icons.videocam_outlined : Icons.place_outlined,
                color: AppColors.indigo,
                size: 20,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SkillTag extends StatelessWidget {
  const _SkillTag({
    required this.label,
    required this.color,
    this.dotColor = AppColors.pine,
  });

  final String label;
  final Color color;
  final Color dotColor;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 7),
            Flexible(
              child: Text(label,
                  style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.ink,
                      fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: AppColors.pineSoft,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 17, color: AppColors.pine),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PendingRequestAlert extends StatelessWidget {
  const _PendingRequestAlert({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.ochreSoft,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFEBD3A9)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.ochre,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.notifications_active_outlined,
                  size: 18, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Kamu punya $count permintaan belajar baru menunggu konfirmasi.',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ochreInk,
                ),
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.ochreInk),
          ],
        ),
      ),
    );
  }
}

class _EditorialCanvasPainter extends CustomPainter {
  const _EditorialCanvasPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Crisp Swiss architectural dot-grid + sparse '+' crosshairs.
    final dotPaint = Paint()..color = AppColors.ink.withValues(alpha: 0.105);
    final crossPaint = Paint()
      ..color = AppColors.ink.withValues(alpha: 0.15)
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;

    const step = 26.0;
    var col = 0;
    for (double x = 16; x < size.width; x += step) {
      var row = 0;
      for (double y = 16; y < size.height; y += step) {
        if (col % 4 == 1 && row % 4 == 1) {
          canvas.drawLine(Offset(x - 3, y), Offset(x + 3, y), crossPaint);
          canvas.drawLine(Offset(x, y - 3), Offset(x, y + 3), crossPaint);
        } else {
          canvas.drawCircle(Offset(x, y), 1.1, dotPaint);
        }
        row++;
      }
      col++;
    }

    // 2. Subtle flat editorial corner color shapes (no blur).
    canvas.drawCircle(
      Offset(size.width - 28, 42),
      96,
      Paint()..color = AppColors.pineSoft.withValues(alpha: 0.55),
    );
    canvas.drawCircle(
      Offset(28, size.height - 32),
      110,
      Paint()..color = AppColors.ochreSoft.withValues(alpha: 0.55),
    );

    // 3. Orbital rings in top-right & bottom-left.
    final ringPaint = Paint()
      ..color = AppColors.ink.withValues(alpha: 0.085)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;
    final topRight = Offset(size.width - 42, 62);
    for (final r in [68.0, 122.0, 178.0]) {
      canvas.drawCircle(topRight, r, ringPaint);
    }

    final bottomLeft = Offset(38, size.height - 52);
    for (final r in [76.0, 134.0]) {
      canvas.drawCircle(bottomLeft, r, ringPaint);
    }

    // 4. Constellation lines & stars in top-right.
    final constLine = Paint()
      ..color = AppColors.indigo.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15;
    final c1 = Offset(size.width - 156, 36);
    final c2 = Offset(size.width - 96, 78);
    final c3 = Offset(size.width - 44, 48);
    final c4 = Offset(size.width - 68, 128);
    canvas.drawLine(c1, c2, constLine);
    canvas.drawLine(c2, c3, constLine);
    canvas.drawLine(c2, c4, constLine);

    _drawOutlinedStar(canvas, c2, 9.5, AppColors.lime, alpha: 0.9);
    _drawOutlinedStar(canvas, c1, 6.0, AppColors.ochre, alpha: 0.75);
    _drawOutlinedStar(canvas, c3, 7.0, AppColors.indigo, alpha: 0.7);
    canvas.drawCircle(c4, 3.8, Paint()..color = AppColors.ink.withValues(alpha: 0.28));

    // 5. Ringed mini planet + stars in bottom-left.
    final planetCenter = Offset(66, size.height - 92);
    canvas.drawCircle(
      planetCenter,
      11,
      Paint()..color = AppColors.lime.withValues(alpha: 0.8),
    );
    canvas.drawCircle(
      planetCenter,
      11,
      Paint()
        ..color = AppColors.ink.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );
    canvas.save();
    canvas.translate(planetCenter.dx, planetCenter.dy);
    canvas.rotate(-0.35);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 34, height: 10),
      Paint()
        ..color = AppColors.ink.withValues(alpha: 0.42)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25,
    );
    canvas.restore();

    _drawOutlinedStar(
      canvas,
      Offset(124, size.height - 54),
      7.5,
      AppColors.ochre,
      alpha: 0.8,
    );
    _drawOutlinedStar(
      canvas,
      Offset(36, size.height * 0.56),
      6.5,
      AppColors.indigo,
      alpha: 0.65,
    );

    // 6. Wide-screen editorial margin framing & geometric stamps.
    if (size.width >= 960) {
      final marginLine = Paint()
        ..color = AppColors.ink.withValues(alpha: 0.08)
        ..strokeWidth = 1.1;
      canvas.drawLine(const Offset(36, 0), Offset(36, size.height), marginLine);
      canvas.drawLine(
        Offset(size.width - 36, 0),
        Offset(size.width - 36, size.height),
        marginLine,
      );

      // Tilted lime badge in right margin mid-page.
      canvas.save();
      canvas.translate(size.width - 44, size.height * 0.46);
      canvas.rotate(0.22);
      final stampRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 22, height: 22),
        const Radius.circular(4),
      );
      canvas.drawRRect(
        stampRect.shift(const Offset(2.5, 2.5)),
        Paint()..color = AppColors.ink.withValues(alpha: 0.35),
      );
      canvas.drawRRect(
        stampRect,
        Paint()..color = AppColors.lime.withValues(alpha: 0.9),
      );
      canvas.drawRRect(
        stampRect,
        Paint()
          ..color = AppColors.ink.withValues(alpha: 0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
      canvas.restore();

      // Coral diamond in left margin upper-mid.
      canvas.save();
      canvas.translate(46, size.height * 0.32);
      canvas.rotate(0.785);
      final diamond = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 16, height: 16),
        const Radius.circular(2.5),
      );
      canvas.drawRRect(
        diamond,
        Paint()..color = AppColors.ochre.withValues(alpha: 0.7),
      );
      canvas.drawRRect(
        diamond,
        Paint()
          ..color = AppColors.ink.withValues(alpha: 0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
      canvas.restore();
    }
  }

  void _drawOutlinedStar(
    Canvas canvas,
    Offset center,
    double r,
    Color fill, {
    double alpha = 1.0,
  }) {
    final inner = r * 0.30;
    final path = Path()
      ..moveTo(center.dx, center.dy - r)
      ..lineTo(center.dx + inner, center.dy - inner)
      ..lineTo(center.dx + r, center.dy)
      ..lineTo(center.dx + inner, center.dy + inner)
      ..lineTo(center.dx, center.dy + r)
      ..lineTo(center.dx - inner, center.dy + inner)
      ..lineTo(center.dx - r, center.dy)
      ..lineTo(center.dx - inner, center.dy - inner)
      ..close();
    canvas.drawPath(path, Paint()..color = fill.withValues(alpha: alpha));
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.ink.withValues(alpha: 0.35 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _HeroBanner extends StatelessWidget {
  const _HeroBanner({required this.onExplore});

  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(6),
        boxShadow: const [
          BoxShadow(
            color: AppColors.lime,
            offset: Offset(4, 4),
            blurRadius: 0,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: CustomPaint(
          painter: _HeroGridPainter(),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final showGraphic = constraints.maxWidth >= 320;
                final isWide = constraints.maxWidth >= 520;
                return Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.auto_awesome,
                                  color: AppColors.lime, size: 14),
                              SizedBox(width: 6),
                              Text(
                                'PILIHAN UNTUKMU',
                                style: TextStyle(
                                  color: AppColors.lime,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Satu skill-mu bisa\nmembuka skill baru.',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              height: 1.15,
                              letterSpacing: -0.4,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 18),
                          FilledButton.icon(
                            onPressed: onExplore,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.lime,
                              foregroundColor: AppColors.ink,
                              minimumSize: const Size(0, 42),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            icon: const Icon(Icons.arrow_forward_rounded,
                                size: 17),
                            label: const Text('Temukan partner'),
                          ),
                        ],
                      ),
                    ),
                    if (showGraphic) ...[
                      SizedBox(width: isWide ? 20 : 10),
                      SizedBox(
                        width: isWide ? 210 : 124,
                        height: isWide ? 130 : 104,
                        child: CustomPaint(
                          painter: _AstronautSwapPainter(),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final orbitPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final center = Offset(size.width - 70, size.height * 0.5);
    for (final radius in [46.0, 86.0, 128.0]) {
      canvas.drawCircle(center, radius, orbitPaint);
    }

    // Crisp editorial stars & dots across the night-sky banner.
    final whiteDot = Paint()..color = Colors.white.withValues(alpha: 0.45);
    final dimDot = Paint()..color = Colors.white.withValues(alpha: 0.22);
    final limeStar = Paint()..color = AppColors.lime.withValues(alpha: 0.85);
    final whiteStar = Paint()..color = Colors.white.withValues(alpha: 0.72);
    final coralStar = Paint()..color = AppColors.ochre.withValues(alpha: 0.78);

    final dots = <Offset>[
      Offset(size.width * 0.26, 18),
      Offset(size.width * 0.44, 28),
      Offset(size.width * 0.56, 16),
      Offset(size.width * 0.62, size.height - 22),
      Offset(size.width * 0.36, size.height - 18),
      Offset(size.width * 0.74, 20),
      Offset(size.width - 24, 18),
      Offset(size.width - 18, size.height - 20),
      Offset(18, size.height - 16),
    ];
    for (var i = 0; i < dots.length; i++) {
      canvas.drawCircle(
          dots[i], i.isEven ? 1.7 : 1.1, i % 3 == 0 ? whiteDot : dimDot);
    }

    _drawFourPointStar(canvas, Offset(size.width * 0.34, 22), 5.5, limeStar);
    _drawFourPointStar(
        canvas, Offset(size.width * 0.51, size.height * 0.32), 4.5, whiteStar);
    _drawFourPointStar(
        canvas, Offset(size.width * 0.60, size.height - 32), 5.0, coralStar);
    _drawFourPointStar(
        canvas, Offset(size.width * 0.78, size.height - 18), 4.0, limeStar);
    _drawFourPointStar(canvas, Offset(size.width - 28, 34), 4.5, whiteStar);
  }

  void _drawFourPointStar(Canvas canvas, Offset center, double r, Paint paint) {
    final inner = r * 0.28;
    final path = Path()
      ..moveTo(center.dx, center.dy - r)
      ..lineTo(center.dx + inner, center.dy - inner)
      ..lineTo(center.dx + r, center.dy)
      ..lineTo(center.dx + inner, center.dy + inner)
      ..lineTo(center.dx, center.dy + r)
      ..lineTo(center.dx - inner, center.dy + inner)
      ..lineTo(center.dx - r, center.dy)
      ..lineTo(center.dx - inner, center.dy - inner)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _AstronautSwapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 210, size.height / 130);

    final outline = Paint()
      ..color = AppColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    final suitFill = Paint()..color = Colors.white;
    final packFill = Paint()..color = AppColors.surfaceMuted;
    final visorFill = Paint()..color = AppColors.ink;
    final limeFill = Paint()..color = AppColors.lime;
    final coralFill = Paint()..color = AppColors.ochre;
    final indigoFill = Paint()..color = AppColors.indigo;

    // 1. Exchange arcs between the two astronauts (top: star -> right, bottom: moon -> left).
    final topArcPaint = Paint()
      ..color = AppColors.lime
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    final topArc = Path()
      ..moveTo(76, 30)
      ..quadraticBezierTo(105, 10, 134, 30);
    canvas.drawPath(topArc, topArcPaint);
    _drawArrowHead(canvas, const Offset(134, 30), const Offset(126, 25),
        const Offset(129, 34), topArcPaint);

    final bottomArcPaint = Paint()
      ..color = AppColors.ochre
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    final bottomArc = Path()
      ..moveTo(134, 102)
      ..quadraticBezierTo(105, 122, 76, 102);
    canvas.drawPath(bottomArc, bottomArcPaint);
    _drawArrowHead(canvas, const Offset(76, 102), const Offset(84, 107),
        const Offset(81, 98), bottomArcPaint);

    // 2. Left Astronaut (tilted slightly, holding a bright Lime Star).
    canvas.save();
    canvas.translate(42, 72);
    canvas.rotate(-0.10);
    _drawAstronaut(
      canvas,
      facingRight: true,
      suitFill: suitFill,
      packFill: packFill,
      visorFill: visorFill,
      accentFill: coralFill,
      outline: outline,
    );
    canvas.restore();

    // Star held by Left Astronaut's extended hand.
    _drawFivePointStar(canvas, const Offset(85, 56), 12.5, limeFill, outline);

    // 3. Right Astronaut (tilted slightly, holding a Crescent Moon).
    canvas.save();
    canvas.translate(168, 66);
    canvas.rotate(0.10);
    _drawAstronaut(
      canvas,
      facingRight: false,
      suitFill: suitFill,
      packFill: packFill,
      visorFill: visorFill,
      accentFill: indigoFill,
      outline: outline,
    );
    canvas.restore();

    // Crescent Moon held by Right Astronaut's extended hand.
    _drawCrescentMoon(canvas, const Offset(125, 72), 12.0, coralFill, outline);

    // 4. Tiny crisp sparkles around the swap.
    final sparklePaint = Paint()..color = Colors.white.withValues(alpha: 0.9);
    _drawSparkle(canvas, const Offset(105, 42), 4.0, sparklePaint);
    _drawSparkle(canvas, const Offset(105, 90), 3.5, limeFill);

    canvas.restore();
  }

  void _drawAstronaut(
    Canvas canvas, {
    required bool facingRight,
    required Paint suitFill,
    required Paint packFill,
    required Paint visorFill,
    required Paint accentFill,
    required Paint outline,
  }) {
    final dir = facingRight ? 1.0 : -1.0;

    // Backpack.
    final packRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(-14 * dir, 4), width: 12, height: 26),
      const Radius.circular(4),
    );
    canvas.drawRRect(packRect, packFill);
    canvas.drawRRect(packRect, outline);

    // Legs.
    final leftLeg = RRect.fromRectAndRadius(
      Rect.fromLTWH(-10, 16, 8, 18),
      const Radius.circular(4),
    );
    final rightLeg = RRect.fromRectAndRadius(
      Rect.fromLTWH(2, 14, 8, 18),
      const Radius.circular(4),
    );
    canvas.drawRRect(leftLeg, suitFill);
    canvas.drawRRect(leftLeg, outline);
    canvas.drawRRect(rightLeg, suitFill);
    canvas.drawRRect(rightLeg, outline);

    // Torso.
    final torso = RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(0, 4), width: 24, height: 28),
      const Radius.circular(8),
    );
    canvas.drawRRect(torso, suitFill);
    canvas.drawRRect(torso, outline);

    // Chest control badge.
    final badge = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(2 * dir, 3), width: 10, height: 8),
      const Radius.circular(2),
    );
    canvas.drawRRect(badge, accentFill);
    canvas.drawRRect(badge, outline);

    // Extended arm reaching toward center.
    final armPath = Path()
      ..moveTo(9 * dir, -2)
      ..lineTo(31 * dir, -8)
      ..lineTo(33 * dir, -1)
      ..lineTo(10 * dir, 6)
      ..close();
    canvas.drawPath(armPath, suitFill);
    canvas.drawPath(armPath, outline);

    // Back arm.
    final backArm = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(-12 * dir, 6), width: 8, height: 15),
      const Radius.circular(4),
    );
    canvas.drawRRect(backArm, suitFill);
    canvas.drawRRect(backArm, outline);

    // Helmet.
    const headCenter = Offset(0, -18);
    canvas.drawCircle(headCenter, 15.5, suitFill);
    canvas.drawCircle(headCenter, 15.5, outline);

    // Visor.
    final visor = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(3.5 * dir, -18),
        width: 19,
        height: 14,
      ),
      const Radius.circular(7),
    );
    canvas.drawRRect(visor, visorFill);

    // Visor reflection highlight.
    final reflectionPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(1 * dir, -22),
      Offset(7 * dir, -21),
      reflectionPaint,
    );
  }

  void _drawFivePointStar(
    Canvas canvas,
    Offset center,
    double outerR,
    Paint fill,
    Paint outline,
  ) {
    final innerR = outerR * 0.45;
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final angle = -math.pi / 2 + i * math.pi / 5;
      final r = i.isEven ? outerR : innerR;
      final p = Offset(
        center.dx + math.cos(angle) * r,
        center.dy + math.sin(angle) * r,
      );
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    canvas.drawPath(path, fill);
    canvas.drawPath(path, outline);
  }

  void _drawCrescentMoon(
    Canvas canvas,
    Offset center,
    double radius,
    Paint fill,
    Paint outline,
  ) {
    final outerCircle = Path()
      ..addOval(Rect.fromCircle(center: center, radius: radius));
    final cutout = Path()
      ..addOval(Rect.fromCircle(
        center: Offset(center.dx - radius * 0.45, center.dy - radius * 0.2),
        radius: radius * 0.85,
      ));
    final crescent =
        Path.combine(PathOperation.difference, outerCircle, cutout);
    canvas.drawPath(crescent, fill);
    canvas.drawPath(crescent, outline);
  }

  void _drawArrowHead(
    Canvas canvas,
    Offset tip,
    Offset wingA,
    Offset wingB,
    Paint paint,
  ) {
    canvas.drawLine(tip, wingA, paint);
    canvas.drawLine(tip, wingB, paint);
  }

  void _drawSparkle(Canvas canvas, Offset center, double r, Paint paint) {
    final inner = r * 0.28;
    final path = Path()
      ..moveTo(center.dx, center.dy - r)
      ..lineTo(center.dx + inner, center.dy - inner)
      ..lineTo(center.dx + r, center.dy)
      ..lineTo(center.dx + inner, center.dy + inner)
      ..lineTo(center.dx, center.dy + r)
      ..lineTo(center.dx - inner, center.dy + inner)
      ..lineTo(center.dx - r, center.dy)
      ..lineTo(center.dx - inner, center.dy - inner)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _StatStrip extends StatelessWidget {
  const _StatStrip({
    required this.teachCount,
    required this.learnCount,
    required this.topPercent,
  });

  final int teachCount;
  final int learnCount;
  final int? topPercent;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.ink, width: 1.4),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(
              child: _StatCell(
                value: '$teachCount',
                label: 'Mengajar',
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: _StatCell(
                value: '$learnCount',
                label: 'Dipelajari',
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: _StatCell(
                value: topPercent == null ? '-' : '$topPercent%',
                label: 'Cocok terbaik',
                highlight: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({
    required this.value,
    required this.label,
    this.highlight = false,
  });

  final String value;
  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: TextStyle(
              color: highlight ? AppColors.pine : AppColors.ink,
              fontSize: 19,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.inkMuted,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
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
