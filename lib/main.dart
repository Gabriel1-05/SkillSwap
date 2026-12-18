/// ============================================================
/// MAIN.DART — Entry Point Aplikasi SkillSwap
/// ============================================================
/// Perubahan untuk Local Data & Persistence:
///   - Inisialisasi SharedPreferences sebelum runApp
///   - Mengganti InMemorySkillSwapRepository dengan
///     LocalSkillSwapRepository agar data di-persist ke
///     shared_preferences
///   - Menambahkan LocalDataProvider ke MultiProvider
/// ============================================================
library;

import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:firebase_core/firebase_core.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_options.dart';
import 'core/logging/app_logger.dart';
import 'core/theme/app_theme.dart';
import 'models/profile_details.dart';
import 'models/workflow_models.dart';
import 'providers/booking_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/chat_provider.dart';
import 'providers/discover_provider.dart';
import 'providers/local_data_provider.dart';
import 'providers/profile_photo_provider.dart';
import 'providers/profile_provider.dart';
import 'providers/review_provider.dart';
import 'providers/request_provider.dart';
import 'providers/sent_request_provider.dart';
import 'screens/authenticated_gate.dart';
import 'screens/auth_screen.dart';
import 'services/local_skill_swap_repository.dart';
import 'services/local_storage_service.dart';
import 'services/profile_photo_service.dart';
import 'services/profile_repository.dart';
import 'services/discovery_repository.dart';
import 'services/skill_swap_request_api.dart';
import 'services/chat_repository.dart';
import 'services/review_repository.dart';
import 'services/session_repository.dart';

/// Entry point: menunggu SharedPreferences siap, lalu baru runApp.
void main() {
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      _installRuntimeLogging();
      AppLogger.info('app.bootstrap.started');

      try {
        await initializeDateFormatting('id_ID', null);
        if (kIsWeb) {
          await Firebase.initializeApp(
            options: DefaultFirebaseOptions.currentPlatform,
          );
        } else if (Firebase.apps.isEmpty) {
          try {
            await Firebase.initializeApp();
          } catch (_) {
            if (DefaultFirebaseOptions.hasCompileTimeConfig) {
              await Firebase.initializeApp(
                options: DefaultFirebaseOptions.currentPlatform,
              );
            } else {
              rethrow;
            }
          }
        }

        // Inisialisasi shared_preferences — local storage
        final prefs = await SharedPreferences.getInstance();
        final storage = LocalStorageService(prefs);
        String? currentUid() => FirebaseAuth.instance.currentUser?.uid;
        final repository = LocalSkillSwapRepository(
          storage,
          currentUserId: currentUid,
        );
        await repository.initialize();
        final requestApi = SkillSwapRequestApi(
          FirestoreSkillSwapRequestDataSource(FirebaseFirestore.instance),
        );
        final discoveryRepository =
            FirestoreDiscoveryRepository(FirebaseFirestore.instance);
        final profileRepository = FirestoreProfileRepository(
          dataSource: FirestoreProfileDataSource(FirebaseFirestore.instance),
          identity: FirebaseProfileIdentity(FirebaseAuth.instance),
        );

        AppLogger.info('app.bootstrap.completed');
        runApp(
          MultiProvider(
            providers: [
              // Repository yang sekarang pakai local storage
              Provider<LocalSkillSwapRepository>(
                create: (_) => repository,
              ),
              Provider<LocalStorageService>.value(value: storage),
              ChangeNotifierProvider(
                create: (_) => DiscoverProvider(
                  repository: discoveryRepository,
                ),
              ),
              ChangeNotifierProvider(
                create: (_) => ProfilePhotoProvider(
                  storage: storage,
                  picker: CameraProfilePhotoPicker(),
                ),
              ),
              ChangeNotifierProvider(
                create: (_) => AuthProvider()..initialize(),
              ),
              ChangeNotifierProvider(
                create: (_) => ChatProvider(
                  repository: FirestoreChatRepository(FirebaseFirestore.instance),
                ),
              ),
              ChangeNotifierProvider(
                create: (_) => ReviewProvider(
                  repository:
                      FirestoreReviewRepository(FirebaseFirestore.instance),
                ),
              ),
              ChangeNotifierProvider(
                create: (_) => ProfileProvider(
                  repository: profileRepository,
                  currentUid: currentUid,
                ),
              ),
              ChangeNotifierProvider(
                create: (context) => RequestProvider(
                  repository: context.read<LocalSkillSwapRepository>(),
                  requestApi: requestApi,
                  candidateLoader: () async =>
                      (await discoveryRepository.loadCandidates(
                    excludingUid: currentUid(),
                    requiredSkills: context
                        .read<DiscoverProvider>()
                        .currentUser
                        .learnSkillIds,
                  ))
                          .map((user) => RequestCandidate(
                                id: user.id,
                                name: user.name,
                                teachSkillIds: user.teachSkillIds,
                              ))
                          .toList(growable: false),
                ),
              ),
              ChangeNotifierProvider(
                create: (_) => SentRequestProvider(api: requestApi),
              ),
              ChangeNotifierProvider(
                create: (context) => BookingProvider(
                  repository: context.read<LocalSkillSwapRepository>(),
                  sessionRepository:
                      FirestoreSessionRepository(FirebaseFirestore.instance),
                  acceptedSwapsLoader: () => _loadAcceptedSwapsFromFirestore(
                    uid: currentUid(),
                    requestApi: requestApi,
                    firestore: FirebaseFirestore.instance,
                  ),
                ),
              ),
              // Provider baru untuk mengelola data lokal (CRUD)
              ChangeNotifierProvider(
                create: (context) => LocalDataProvider(
                  repository: context.read<LocalSkillSwapRepository>(),
                  currentUserId: currentUid,
                ),
              ),
            ],
            child: const SkillSwapApp(),
          ),
        );
      } catch (error, stackTrace) {
        AppLogger.error(
          'app.bootstrap.failed',
          error: error,
          stackTrace: stackTrace,
        );
        runApp(_BootstrapErrorApp(message: error.toString()));
      }
    },
    (error, stackTrace) => AppLogger.error(
      'runtime.unhandled',
      error: error,
      stackTrace: stackTrace,
    ),
  );
}

Future<List<AcceptedSkillSwap>> _loadAcceptedSwapsFromFirestore({
  required String? uid,
  required SkillSwapRequestApi requestApi,
  required FirebaseFirestore firestore,
}) async {
  if (uid == null || uid.trim().isEmpty) return const [];
  final results = await Future.wait([
    requestApi.getSentRequests(uid),
    requestApi.getIncomingRequests(uid),
  ]);
  final accepted = [...results[0], ...results[1]]
      .where((record) => record.status == 'accepted')
      .toList(growable: false);
  if (accepted.isEmpty) return const [];

  final partnerIds = accepted
      .expand((r) => [r.senderId, r.receiverId].where((id) => id != uid))
      .toSet();
  final partnerNames = <String, String>{};
  await Future.wait(partnerIds.map((partnerId) async {
    try {
      final doc =
          await firestore.collection('public_profiles').doc(partnerId).get();
      final name = doc.data()?['name'];
      if (name is String && name.trim().isNotEmpty) {
        partnerNames[partnerId] = name.trim();
      }
    } catch (_) {}
  }));

  return accepted.expand((record) {
    final directions = [
      (
        skillId: record.teachSkillId,
        teacherId: record.senderId,
        learnerId: record.receiverId,
      ),
      (
        skillId: record.learnSkillId,
        teacherId: record.receiverId,
        learnerId: record.senderId,
      ),
    ];
    return directions.map((direction) {
      final partnerId = direction.teacherId == uid
          ? direction.learnerId
          : direction.teacherId;
      final sessionId = '${record.id}__${direction.skillId}';
      return AcceptedSkillSwap(
        id: sessionId,
        requestId: record.id,
        partnerName: partnerNames[partnerId] ?? 'Teman Belajar',
        skillId: direction.skillId,
        skillName: supportedSkillLabels[direction.skillId] ?? direction.skillId,
        teacherId: direction.teacherId,
        learnerId: direction.learnerId,
      );
    });
  }).toList(growable: false);
}

void _installRuntimeLogging() {
  FlutterError.onError = (details) {
    if (kDebugMode) FlutterError.presentError(details);
    AppLogger.error(
      'flutter.framework.error',
      error: details.exception,
      stackTrace: details.stack,
    );
  };

  PlatformDispatcher.instance.onError = (error, stackTrace) {
    AppLogger.error(
      'flutter.platform.error',
      error: error,
      stackTrace: stackTrace,
    );
    return true;
  };
}

class _BootstrapErrorApp extends StatelessWidget {
  const _BootstrapErrorApp({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline_rounded,
                    size: 48, color: AppColors.danger),
                const SizedBox(height: 12),
                const Text(
                  'Gagal memulai aplikasi',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SkillSwapApp extends StatelessWidget {
  const SkillSwapApp({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return MaterialApp(
      title: 'SkillSwap',
      debugShowCheckedModeBanner: false,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
      theme: AppTheme.light(),
      home: auth.user == null
          ? const AuthScreen()
          : AuthenticatedGate(
              key: ValueKey(auth.user!.uid),
              uid: auth.user!.uid,
            ),
    );
  }
}
