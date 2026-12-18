import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../models/profile_details.dart';
import '../providers/auth_provider.dart';
import '../providers/profile_provider.dart';
import '../widgets/loading_status.dart';
import '../widgets/profile_form.dart';
import 'app_shell.dart';

/// Loads the signed-in user's profile and keeps incomplete accounts in setup.
class AuthenticatedGate extends StatefulWidget {
  const AuthenticatedGate({required this.uid, super.key});

  final String uid;

  @override
  State<AuthenticatedGate> createState() => _AuthenticatedGateState();
}

class _AuthenticatedGateState extends State<AuthenticatedGate> {
  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void didUpdateWidget(covariant AuthenticatedGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid) _loadProfile();
  }

  void _loadProfile() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(context.read<ProfileProvider>().loadCurrentProfile(widget.uid));
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProfileProvider>();
    final profile = provider.profileForUser(widget.uid);
    if (profile == null && provider.errorMessage != null) {
      return Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(provider.errorMessage!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: provider.isLoading
                        ? null
                        : () => unawaited(provider.loadCurrentProfile(
                              widget.uid,
                              force: true,
                            )),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Coba lagi'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    if (profile == null) {
      return const Scaffold(
        body: LoadingStatus(message: 'Memuat profil akun...'),
      );
    }
    if (profile.isComplete) return const AppShell();
    return _CompleteProfileScreen(
      uid: widget.uid,
      profile: profile,
    );
  }
}

class _CompleteProfileScreen extends StatelessWidget {
  const _CompleteProfileScreen({required this.uid, required this.profile});

  final String uid;
  final ProfileDetails profile;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProfileProvider>();
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Lengkapi profil'),
        actions: [
          TextButton.icon(
            onPressed: provider.isSaving
                ? null
                : () => unawaited(context.read<AuthProvider>().logout()),
            icon: const Icon(Icons.logout),
            label: const Text('Keluar'),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              children: [
                Container(
                  margin: const EdgeInsets.fromLTRB(22, 12, 22, 4),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.ink,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: const [
                      BoxShadow(
                        color: AppColors.lime,
                        offset: Offset(3, 3),
                        blurRadius: 0,
                      ),
                    ],
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.auto_awesome, color: AppColors.lime, size: 18),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Isi data kampus, skill, dan waktu tersedia sebelum mulai mencari partner.',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ProfileForm(
                    key: ValueKey('$uid-${profile.hashCode}'),
                    initialProfile: profile,
                    isSaving: provider.isSaving,
                    errorMessage: provider.errorMessage,
                    statusMessage: provider.statusMessage,
                    onSave: (details) => context
                        .read<ProfileProvider>()
                        .saveCurrentProfile(uid, details),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
