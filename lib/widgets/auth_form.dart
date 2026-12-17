import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/validators.dart';

/// Renders the login and account creation fields and their UI status.
/// Authentication requests remain owned by AuthScreen/AuthService.
class AuthForm extends StatelessWidget {
  const AuthForm({
    required this.formKey,
    required this.nameController,
    required this.emailController,
    required this.passwordController,
    required this.isRegister,
    required this.isLoading,
    required this.onSubmit,
    required this.onToggleMode,
    required this.onResetPassword,
    this.onGoogleSignIn,
    this.errorMessage,
    super.key,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController nameController;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final bool isRegister;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback onSubmit;
  final VoidCallback? onGoogleSignIn;
  final VoidCallback onToggleMode;
  final VoidCallback onResetPassword;

  @override
  Widget build(BuildContext context) => Form(
        key: formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.ink, width: 1.5),
                boxShadow: const [
                  BoxShadow(
                    color: AppColors.lime,
                    offset: Offset(5, 5),
                    blurRadius: 0,
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppColors.lime,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.ink, width: 1.4),
                          boxShadow: const [
                            BoxShadow(
                              color: AppColors.ochre,
                              offset: Offset(2.5, 2.5),
                              blurRadius: 0,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.swap_horiz_rounded,
                          color: AppColors.ink,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'SKILLSWAP',
                              style: TextStyle(
                                color: AppColors.ink,
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.3,
                              ),
                            ),
                            Text(
                              'Peer Learning Kampus',
                              style: TextStyle(
                                color: AppColors.inkMuted,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.ochreSoft,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: AppColors.ochre, width: 1),
                        ),
                        child: const Text(
                          'SWAP',
                          style: TextStyle(
                            color: AppColors.ochreInk,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isRegister ? 'Buat akun baru' : 'Selamat datang kembali',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          color: AppColors.ink,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isRegister
                        ? 'Mulai temukan teman belajar yang cocok.'
                        : 'Masuk untuk melanjutkan perjalanan belajar.',
                    style: const TextStyle(
                      color: AppColors.inkMuted,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    height: 1.2,
                    color: AppColors.ink.withValues(alpha: 0.14),
                  ),
                  const SizedBox(height: 16),
                  if (isRegister) ...[
                    _buildNameField(),
                    const SizedBox(height: 14),
                  ],
                  _buildEmailField(),
                  const SizedBox(height: 14),
                  _buildPasswordField(),
                  if (errorMessage != null) ...[
                    const SizedBox(height: 14),
                    Semantics(
                      liveRegion: true,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFE9E7),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFF1C0BC)),
                        ),
                        child: Text(
                          errorMessage!,
                          style: const TextStyle(
                            color: AppColors.danger,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  _buildSubmitButton(),
                  if (onGoogleSignIn != null) ...[
                    const SizedBox(height: 14),
                    const Row(
                      children: [
                        Expanded(child: Divider()),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            'atau',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.inkMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Expanded(child: Divider()),
                      ],
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: isLoading ? null : onGoogleSignIn,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                        foregroundColor: AppColors.ink,
                        side:
                            const BorderSide(color: AppColors.ink, width: 1.3),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      icon: const Icon(Icons.g_mobiledata_rounded, size: 26),
                      label: const Text('Masuk dengan Google'),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      TextButton(
                        onPressed: isLoading ? null : onToggleMode,
                        child: Text(
                          isRegister
                              ? 'Sudah punya akun? Masuk'
                              : 'Belum punya akun? Daftar',
                        ),
                      ),
                      if (!isRegister)
                        TextButton(
                          onPressed: isLoading ? null : onResetPassword,
                          child: const Text('Lupa kata sandi?'),
                        ),
                    ],
                  ),
                  if (isLoading)
                    Semantics(
                      liveRegion: true,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          isRegister
                              ? 'Sedang membuat akun...'
                              : 'Sedang memproses permintaan autentikasi.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );

  InputDecoration _fieldDecoration({
    required String label,
    required IconData icon,
  }) =>
      InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 19, color: AppColors.inkMuted),
        filled: true,
        fillColor: AppColors.canvas,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: AppColors.ink, width: 1.3),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: AppColors.ink, width: 1.3),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: AppColors.indigo, width: 1.8),
        ),
      );

  Widget _buildNameField() => TextFormField(
        controller: nameController,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.name],
        decoration: _fieldDecoration(
          label: 'Nama lengkap',
          icon: Icons.person_outline_rounded,
        ),
        validator: validateName,
      );

  Widget _buildEmailField() => TextFormField(
        controller: emailController,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.email],
        decoration: _fieldDecoration(
          label: 'Email',
          icon: Icons.mail_outline_rounded,
        ),
        validator: validateEmail,
      );

  Widget _buildPasswordField() => TextFormField(
        controller: passwordController,
        obscureText: true,
        textInputAction: TextInputAction.done,
        autofillHints: [
          isRegister ? AutofillHints.newPassword : AutofillHints.password,
        ],
        onFieldSubmitted: isLoading ? null : (_) => onSubmit(),
        decoration: _fieldDecoration(
          label: 'Kata sandi',
          icon: Icons.lock_outline_rounded,
        ),
        validator: validatePassword,
      );

  Widget _buildSubmitButton() => FilledButton(
        onPressed: isLoading ? null : onSubmit,
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(46),
          backgroundColor: AppColors.lime,
          foregroundColor: AppColors.ink,
          side: const BorderSide(color: AppColors.ink, width: 1.4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        child: isLoading
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 10),
                  Text(isRegister ? 'Mendaftarkan akun...' : 'Sedang masuk...'),
                ],
              )
            : Text(isRegister ? 'Daftar' : 'Masuk'),
      );
}
