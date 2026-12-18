import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/validators.dart';
import '../models/view_state.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_form.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isRegister = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final wasRegistering = _isRegister;
    final success = wasRegistering
        ? await auth.register(
            _emailController.text,
            _passwordController.text,
            displayName: _nameController.text,
          )
        : await auth.login(_emailController.text, _passwordController.text);
    if (!mounted) return;
    if (success && wasRegistering) {
      _passwordController.clear();
      setState(() => _isRegister = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Akun berhasil dibuat. Silakan login.'),
      ));
      return;
    }
    if (success && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _loginWithGoogle() async {
    final success = await context.read<AuthProvider>().loginWithGoogle();
    if (!mounted) return;
    if (success && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final isLoading = auth.state == ViewState.loading;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: AppColors.ink,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: AppColors.ink,
        extendBodyBehindAppBar: true,
        appBar: Navigator.of(context).canPop()
            ? AppBar(
                backgroundColor: Colors.transparent,
                foregroundColor: Colors.white,
                elevation: 0,
              )
            : null,
        body: Stack(
          children: [
            const Positioned.fill(child: _SpaceBackdrop()),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: SizedBox.expand(
                    child: AuthForm(
                      formKey: _formKey,
                      nameController: _nameController,
                      emailController: _emailController,
                      passwordController: _passwordController,
                      isRegister: _isRegister,
                      isLoading: isLoading,
                      errorMessage: auth.errorMessage,
                      onSubmit: _submit,
                      onGoogleSignIn: _loginWithGoogle,
                      onToggleMode: () =>
                          setState(() => _isRegister = !_isRegister),
                      onResetPassword: _resetPassword,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _resetPassword() async {
    if (validateEmail(_emailController.text) != null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Isi email yang valid terlebih dahulu.')));
      return;
    }
    final success = await context
        .read<AuthProvider>()
        .sendPasswordReset(_emailController.text);
    if (!mounted) return;
    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Email reset kata sandi sudah dikirim.')));
    }
  }
}

class _SpaceBackdrop extends StatefulWidget {
  const _SpaceBackdrop();

  @override
  State<_SpaceBackdrop> createState() => _SpaceBackdropState();
}

class _SpaceBackdropState extends State<_SpaceBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    );
    final isTestBinding =
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    if (!isTestBinding) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.25),
            radius: 1.15,
            colors: [
              Color(0xFF162A40),
              AppColors.ink,
              Color(0xFF070F18),
            ],
          ),
        ),
        child: CustomPaint(
          painter: _SpaceBackdropPainter(animation: _controller),
        ),
      ),
    );
  }
}

class _SpaceBackdropPainter extends CustomPainter {
  _SpaceBackdropPainter({required this.animation}) : super(repaint: animation);

  final Animation<double> animation;

  static const _stars =
      <({double x, double y, double r, double phase, int color})>[
    (x: 0.08, y: 0.12, r: 4.5, phase: 0.0, color: 1),
    (x: 0.16, y: 0.26, r: 1.8, phase: 1.1, color: 0),
    (x: 0.24, y: 0.09, r: 2.2, phase: 2.2, color: 0),
    (x: 0.36, y: 0.17, r: 4.0, phase: 0.6, color: 2),
    (x: 0.48, y: 0.07, r: 1.5, phase: 1.8, color: 0),
    (x: 0.62, y: 0.14, r: 4.2, phase: 2.8, color: 0),
    (x: 0.76, y: 0.10, r: 1.9, phase: 0.9, color: 1),
    (x: 0.88, y: 0.20, r: 4.6, phase: 1.5, color: 1),
    (x: 0.93, y: 0.34, r: 1.6, phase: 2.5, color: 0),
    (x: 0.06, y: 0.48, r: 1.7, phase: 1.9, color: 0),
    (x: 0.13, y: 0.68, r: 4.4, phase: 0.4, color: 2),
    (x: 0.21, y: 0.84, r: 2.0, phase: 2.9, color: 0),
    (x: 0.33, y: 0.91, r: 1.6, phase: 1.3, color: 0),
    (x: 0.69, y: 0.88, r: 4.2, phase: 2.1, color: 1),
    (x: 0.82, y: 0.78, r: 2.1, phase: 0.7, color: 0),
    (x: 0.91, y: 0.64, r: 4.0, phase: 1.7, color: 2),
    (x: 0.86, y: 0.90, r: 1.8, phase: 3.0, color: 0),
    (x: 0.11, y: 0.88, r: 3.8, phase: 2.4, color: 1),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final orbitPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final center = Offset(size.width * 0.5, size.height * 0.48);
    final baseRadius = math.min(size.width, size.height) * 0.34;
    canvas.drawCircle(center, baseRadius, orbitPaint);
    canvas.drawCircle(center, baseRadius * 1.45, orbitPaint);
    canvas.drawCircle(center, baseRadius * 1.95, orbitPaint);

    final t = animation.value * 2 * math.pi;
    for (final s in _stars) {
      final twinkle = 0.5 + 0.5 * math.sin(t + s.phase);
      final alpha = 0.25 + 0.7 * twinkle;
      final base = switch (s.color) {
        1 => AppColors.lime,
        2 => AppColors.ochre,
        _ => Colors.white,
      };
      final paint = Paint()..color = base.withValues(alpha: alpha);
      final pos = Offset(size.width * s.x, size.height * s.y);
      if (s.r >= 3.5) {
        final r = s.r * (0.85 + 0.25 * twinkle);
        final inner = r * 0.28;
        final path = Path()
          ..moveTo(pos.dx, pos.dy - r)
          ..lineTo(pos.dx + inner, pos.dy - inner)
          ..lineTo(pos.dx + r, pos.dy)
          ..lineTo(pos.dx + inner, pos.dy + inner)
          ..lineTo(pos.dx, pos.dy + r)
          ..lineTo(pos.dx - inner, pos.dy + inner)
          ..lineTo(pos.dx - r, pos.dy)
          ..lineTo(pos.dx - inner, pos.dy - inner)
          ..close();
        canvas.drawPath(path, paint);
      } else {
        canvas.drawCircle(pos, s.r * (0.85 + 0.25 * twinkle), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SpaceBackdropPainter oldDelegate) => false;
}
