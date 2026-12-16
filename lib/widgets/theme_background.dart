import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/cosmetics.dart';

/// 배경 테마 (딥 미드나잇 / 몽환적 오로라 / 따뜻한 우드 테이블)
class ThemeBackground extends StatefulWidget {
  final BgTheme theme;
  final Widget child;
  const ThemeBackground({super.key, required this.theme, required this.child});

  @override
  State<ThemeBackground> createState() => _ThemeBackgroundState();
}

class _ThemeBackgroundState extends State<ThemeBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 14))
    ..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (context, _) => CustomPaint(painter: BackgroundPainter(widget.theme, _ctrl.value)),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class BackgroundPainter extends CustomPainter {
  final BgTheme theme;
  final double t; // 0..1 반복
  BackgroundPainter(this.theme, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    switch (theme) {
      case BgTheme.midnight:
        _midnight(canvas, rect);
      case BgTheme.aurora:
        _aurora(canvas, rect);
      case BgTheme.wood:
        _wood(canvas, rect);
    }
    // 가장자리 비네팅
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          radius: 0.95,
          colors: [Colors.transparent, Colors.black.withValues(alpha: 0.45)],
          stops: const [0.6, 1],
        ).createShader(rect),
    );
  }

  void _midnight(Canvas canvas, Rect rect) {
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0B1026), Color(0xFF111A3D), Color(0xFF0A0F24)],
        ).createShader(rect),
    );
    final r = math.Random(42);
    for (int i = 0; i < 70; i++) {
      final p = Offset(r.nextDouble() * rect.width, r.nextDouble() * rect.height);
      final twinkle = 0.35 + 0.65 * (0.5 + 0.5 * math.sin((t * 2 * math.pi * 3) + i));
      canvas.drawCircle(
        p,
        r.nextDouble() * 1.3 + 0.3,
        Paint()..color = Colors.white.withValues(alpha: 0.55 * twinkle),
      );
    }
    canvas.drawCircle(
      Offset(rect.width * 0.82, rect.height * 0.12),
      70,
      Paint()
        ..color = const Color(0xFF6366F1).withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 50),
    );
  }

  void _aurora(Canvas canvas, Rect rect) {
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1A0B3D), Color(0xFF2B0F57), Color(0xFF0B2545)],
        ).createShader(rect),
    );
    final a = t * 2 * math.pi;
    void blob(Color c, double x, double y, double radius) {
      canvas.drawCircle(
        Offset(rect.width * x, rect.height * y),
        radius,
        Paint()
          ..color = c
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 70),
      );
    }

    blob(const Color(0xFF22D3EE).withValues(alpha: 0.35), 0.25 + 0.08 * math.sin(a), 0.22, 150);
    blob(const Color(0xFFA855F7).withValues(alpha: 0.35), 0.78 + 0.06 * math.cos(a), 0.35, 170);
    blob(const Color(0xFF34D399).withValues(alpha: 0.28), 0.45 + 0.1 * math.cos(a * 1.3), 0.7, 160);
    blob(const Color(0xFFF472B6).withValues(alpha: 0.2), 0.15, 0.9 + 0.03 * math.sin(a), 140);
  }

  void _wood(Canvas canvas, Rect rect) {
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF4A2C17), Color(0xFF6B3F21), Color(0xFF51301A)],
        ).createShader(rect),
    );
    // 나뭇결
    final grain = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final r = math.Random(7);
    for (double y = -20; y < rect.height + 20; y += 9) {
      final path = Path();
      final phase = r.nextDouble() * 6;
      final amp = 2 + r.nextDouble() * 5;
      for (double x = 0; x <= rect.width; x += 8) {
        final yy = y + math.sin(x / 60 + phase) * amp + math.sin(x / 17 + phase * 2) * 0.8;
        if (x == 0) {
          path.moveTo(x, yy);
        } else {
          path.lineTo(x, yy);
        }
      }
      grain.color = (r.nextBool() ? const Color(0xFF2E1A0D) : const Color(0xFF8A5530))
          .withValues(alpha: 0.18 + r.nextDouble() * 0.15);
      canvas.drawPath(path, grain);
    }
    // 판자 이음새
    final seam = Paint()..color = Colors.black.withValues(alpha: 0.25);
    for (double y = rect.height * 0.33; y < rect.height; y += rect.height * 0.33) {
      canvas.drawRect(Rect.fromLTWH(0, y, rect.width, 2), seam);
    }
    // 따뜻한 조명
    canvas.drawCircle(
      Offset(rect.width * 0.5, rect.height * 0.35),
      rect.width * 0.7,
      Paint()
        ..color = const Color(0xFFFFB74D).withValues(alpha: 0.16)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 90),
    );
  }

  @override
  bool shouldRepaint(covariant BackgroundPainter old) => old.t != t || old.theme != theme;
}
