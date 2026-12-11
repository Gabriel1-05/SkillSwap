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
              padding: const EdgeInsets.all(24),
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
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.pine,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.swap_horiz_rounded,
                          color: Color(0xFFFFD58A),
                          size: 24,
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
                                color: AppColors.pine,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.2,
                              ),
                            ),
                            Text(
                              'Peer Learning Kampus',
                              style: TextStyle(
                                color: AppColors.inkMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Text(
                    isRegister ? 'Buat akun baru' : 'Selamat datang kembali',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isRegister
                        ? 'Mulai temukan teman belajar yang cocok.'
                        : 'Masuk untuk melanjutkan perjalanan belajar.',
                  ),
                  const SizedBox(height: 24),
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
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: isLoading ? null : onGoogleSignIn,
                      icon: const Icon(Icons.g_mobiledata_rounded, size: 26),
                      label: const Text('Masuk dengan Google'),
                    ),
                  ],
                  const SizedBox(height: 10),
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

  Widget _buildNameField() => TextFormField(
        controller: nameController,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.name],
        decoration: const InputDecoration(
          labelText: 'Nama lengkap',
          border: OutlineInputBorder(),
        ),
        validator: validateName,
      );

  Widget _buildEmailField() => TextFormField(
        controller: emailController,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.email],
        decoration: const InputDecoration(
          labelText: 'Email',
          border: OutlineInputBorder(),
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
        decoration: const InputDecoration(
          labelText: 'Kata sandi',
          border: OutlineInputBorder(),
        ),
        validator: validatePassword,
      );

  Widget _buildSubmitButton() => FilledButton(
        onPressed: isLoading ? null : onSubmit,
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
