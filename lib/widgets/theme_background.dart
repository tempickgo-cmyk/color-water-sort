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
    final w = rect.width, h = rect.height;
    final a = t * 2 * math.pi;
    // 깊이감 있는 다크 인디고 → 미드나잇 그라데이션
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1E1B4B), Color(0xFF141A45), Color(0xFF0B1030), Color(0xFF05081A)],
          stops: [0, 0.35, 0.7, 1],
        ).createShader(rect),
    );
    // 천천히 떠다니는 빛 번짐(Glow)
    void glow(Color c, double x, double y, double radius, double blur) {
      canvas.drawCircle(
        Offset(w * x, h * y),
        radius,
        Paint()
          ..color = c
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
      );
    }

    glow(const Color(0xFF6366F1).withValues(alpha: 0.30), 0.18 + 0.05 * math.sin(a), 0.16, w * 0.32, 70);
    glow(const Color(0xFF8B5CF6).withValues(alpha: 0.24), 0.86 + 0.04 * math.cos(a), 0.30, w * 0.30, 70);
    glow(const Color(0xFF22D3EE).withValues(alpha: 0.12), 0.5 + 0.08 * math.sin(a * 1.4), 0.62, w * 0.38, 90);
    // 위에서 내려오는 은은한 조명 줄기
    final ray = Paint()
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24)
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [const Color(0xFFC7D2FE).withValues(alpha: 0.16), Colors.transparent],
      ).createShader(Rect.fromLTWH(0, 0, w, h * 0.75));
    for (final (x, spread) in [(0.36, 0.10), (0.52, 0.14), (0.68, 0.09)]) {
      final sway = 0.015 * math.sin(a + x * 9);
      canvas.drawPath(
        Path()
          ..moveTo(w * (x - 0.03 + sway), -10)
          ..lineTo(w * (x + 0.03 + sway), -10)
          ..lineTo(w * (x + spread + sway * 3), h * 0.75)
          ..lineTo(w * (x - spread + sway * 3), h * 0.75)
          ..close(),
        ray,
      );
    }
    // 반짝이는 별
    final r = math.Random(42);
    for (int i = 0; i < 80; i++) {
      final p = Offset(r.nextDouble() * w, r.nextDouble() * h * 0.85);
      final twinkle = 0.3 + 0.7 * (0.5 + 0.5 * math.sin((t * 2 * math.pi * 3) + i));
      final size = r.nextDouble() * 1.4 + 0.3;
      canvas.drawCircle(p, size, Paint()..color = Colors.white.withValues(alpha: 0.6 * twinkle));
      if (size > 1.4) {
        canvas.drawCircle(
          p,
          size * 3,
          Paint()
            ..color = const Color(0xFFA5B4FC).withValues(alpha: 0.25 * twinkle)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
      }
    }
    // 아래쪽 지평선 빛
    glow(const Color(0xFF4F46E5).withValues(alpha: 0.22), 0.5, 1.05, w * 0.7, 80);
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
