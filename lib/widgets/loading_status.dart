import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

class LoadingStatus extends StatefulWidget {
  const LoadingStatus({required this.message, super.key});

  final String message;

  @override
  State<LoadingStatus> createState() => _LoadingStatusState();
}

class _LoadingStatusState extends State<LoadingStatus>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
        child: Semantics(
          liveRegion: true,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 320),
              decoration: BoxDecoration(
                color: AppColors.ink,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.ink, width: 1.4),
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
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _SpaceTwinklePainter(animation: _controller),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 26,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const ExcludeSemantics(
                            child: SizedBox(
                              width: 30,
                              height: 30,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.8,
                                color: AppColors.lime,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            widget.message,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

class _SpaceTwinklePainter extends CustomPainter {
  _SpaceTwinklePainter({required this.animation}) : super(repaint: animation);

  final Animation<double> animation;

  static const _stars =
      <({double x, double y, double r, double phase, int colorIndex})>[
    (x: 0.12, y: 0.22, r: 3.8, phase: 0.0, colorIndex: 1),
    (x: 0.24, y: 0.78, r: 2.0, phase: 1.1, colorIndex: 0),
    (x: 0.36, y: 0.18, r: 1.6, phase: 2.3, colorIndex: 0),
    (x: 0.72, y: 0.20, r: 3.4, phase: 0.7, colorIndex: 2),
    (x: 0.86, y: 0.34, r: 1.8, phase: 1.9, colorIndex: 0),
    (x: 0.16, y: 0.56, r: 1.6, phase: 3.1, colorIndex: 0),
    (x: 0.82, y: 0.76, r: 3.6, phase: 2.6, colorIndex: 1),
    (x: 0.64, y: 0.84, r: 1.7, phase: 0.4, colorIndex: 0),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final orbitPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    final center = Offset(size.width * 0.5, size.height * 0.44);
    canvas.drawCircle(center, 44, orbitPaint);
    canvas.drawCircle(center, 78, orbitPaint);

    final t = animation.value * 2 * math.pi;
    for (final s in _stars) {
      final alpha = 0.28 + 0.65 * (0.5 + 0.5 * math.sin(t + s.phase));
      final color = switch (s.colorIndex) {
        1 => AppColors.lime.withValues(alpha: alpha),
        2 => AppColors.ochre.withValues(alpha: alpha),
        _ => Colors.white.withValues(alpha: alpha),
      };
      final paint = Paint()..color = color;
      final pos = Offset(size.width * s.x, size.height * s.y);
      if (s.r >= 3.0) {
        final inner = s.r * 0.3;
        final path = Path()
          ..moveTo(pos.dx, pos.dy - s.r)
          ..lineTo(pos.dx + inner, pos.dy - inner)
          ..lineTo(pos.dx + s.r, pos.dy)
          ..lineTo(pos.dx + inner, pos.dy + inner)
          ..lineTo(pos.dx, pos.dy + s.r)
          ..lineTo(pos.dx - inner, pos.dy + inner)
          ..lineTo(pos.dx - s.r, pos.dy)
          ..lineTo(pos.dx - inner, pos.dy - inner)
          ..close();
        canvas.drawPath(path, paint);
      } else {
        canvas.drawCircle(pos, s.r, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SpaceTwinklePainter oldDelegate) => false;
}
