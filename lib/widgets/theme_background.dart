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
  late final AnimationController _ctrl = AnimationController(
      vsync: this, animationBehavior: AnimationBehavior.preserve, duration: const Duration(seconds: 14))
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
    canvas.save();
    canvas.clipRect(rect);
    switch (theme) {
      case BgTheme.midnight:
        _midnight(canvas, rect);
      case BgTheme.aurora:
        _aurora(canvas, rect);
      case BgTheme.wood:
        _wood(canvas, rect);
      case BgTheme.sakura:
        _sakura(canvas, rect);
      case BgTheme.sunset:
        _sunset(canvas, rect);
      case BgTheme.galaxy:
        _galaxy(canvas, rect);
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
    canvas.restore();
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

  void _glow(Canvas canvas, Offset c, double r, Color color, double blur) {
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = color
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
    );
  }

  // 11차: 벚꽃 정원. 분홍빛 하늘, 가지 실루엣, 흩날리는 꽃잎
  void _sakura(Canvas canvas, Rect rect) {
    final w = rect.width, h = rect.height;
    final a = t * 2 * math.pi;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF3B1530), Color(0xFF5B2148), Color(0xFF3A1838), Color(0xFF1E0E24)],
          stops: [0, 0.35, 0.7, 1],
        ).createShader(rect),
    );
    _glow(canvas, Offset(w * 0.8, h * 0.12), w * 0.22, const Color(0xFFFFE4F1).withValues(alpha: 0.35), 40);
    _glow(canvas, Offset(w * (0.25 + 0.04 * math.sin(a)), h * 0.3), w * 0.4,
        const Color(0xFFF472B6).withValues(alpha: 0.18), 80);
    // 위쪽 가지 실루엣과 꽃송이
    final branch = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF1A0A16).withValues(alpha: 0.85);
    void limb(Offset s, Offset c, Offset e, double width) {
      branch.strokeWidth = width;
      canvas.drawPath(
          Path()
            ..moveTo(s.dx, s.dy)
            ..quadraticBezierTo(c.dx, c.dy, e.dx, e.dy),
          branch);
    }

    limb(Offset(-10, h * 0.05), Offset(w * 0.25, h * 0.02), Offset(w * 0.48, h * 0.1), 9);
    limb(Offset(w * 0.2, h * 0.04), Offset(w * 0.28, h * 0.1), Offset(w * 0.32, h * 0.17), 4);
    limb(Offset(w + 10, h * 0.16), Offset(w * 0.82, h * 0.13), Offset(w * 0.66, h * 0.2), 7);
    final r = math.Random(11);
    final blossoms = [
      for (int i = 0; i < 26; i++)
        i < 15
            ? Offset(r.nextDouble() * w * 0.5, h * (0.01 + r.nextDouble() * 0.15))
            : Offset(w * (0.62 + r.nextDouble() * 0.38), h * (0.1 + r.nextDouble() * 0.12)),
    ];
    for (int i = 0; i < blossoms.length; i++) {
      final c = blossoms[i];
      final s = 5 + r.nextDouble() * 6;
      _glow(canvas, c, s * 1.6, const Color(0xFFF9A8D4).withValues(alpha: 0.25), 6);
      for (int k = 0; k < 5; k++) {
        final pa = k * 2 * math.pi / 5 + i;
        canvas.drawCircle(c + Offset.fromDirection(pa, s * 0.5), s * 0.45,
            Paint()..color = (i.isEven ? const Color(0xFFFBCFE8) : const Color(0xFFF9A8D4)).withValues(alpha: 0.9));
      }
      canvas.drawCircle(c, s * 0.22, Paint()..color = const Color(0xFFFDE68A).withValues(alpha: 0.9));
    }
    // 흩날리는 꽃잎
    for (int i = 0; i < 34; i++) {
      final sx = r.nextDouble();
      final speed = 0.6 + r.nextDouble() * 0.8;
      final y = ((t * speed + r.nextDouble()) % 1.0) * (h + 40) - 20;
      final x = (sx * w + math.sin(t * 2 * math.pi * 2 + i) * 24 + y * 0.15) % (w + 20) - 10;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(t * 2 * math.pi * (i.isEven ? 2 : -2) + i);
      final sz = 3.0 + r.nextDouble() * 3;
      final petal = Path()
        ..moveTo(0, -sz)
        ..quadraticBezierTo(sz * 0.8, -sz * 0.3, 0, sz)
        ..quadraticBezierTo(-sz * 0.8, -sz * 0.3, 0, -sz)
        ..close();
      canvas.drawPath(petal, Paint()..color = const Color(0xFFFBCFE8).withValues(alpha: 0.75));
      canvas.restore();
    }
    // 바닥 풀밭의 은은한 분홍빛
    _glow(canvas, Offset(w * 0.5, h * 1.02), w * 0.7, const Color(0xFFEC4899).withValues(alpha: 0.18), 80);
  }

  // 11차: 노을 바닷가. 주황빛 하늘, 지는 해, 반짝이는 바다
  void _sunset(Canvas canvas, Rect rect) {
    final w = rect.width, h = rect.height;
    final horizon = h * 0.62;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, horizon),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2A1240), Color(0xFF6B2150), Color(0xFFC2410C), Color(0xFFF59E0B)],
          stops: [0, 0.4, 0.8, 1],
        ).createShader(Rect.fromLTWH(0, 0, w, horizon)),
    );
    // 지는 해
    final sun = Offset(w * 0.5, horizon - h * 0.02);
    _glow(canvas, sun, w * 0.35, const Color(0xFFFDBA74).withValues(alpha: 0.45), 60);
    canvas.drawCircle(
      sun,
      w * 0.13,
      Paint()
        ..shader = const RadialGradient(colors: [Color(0xFFFFF7ED), Color(0xFFFDBA74), Color(0xFFF97316)])
            .createShader(Rect.fromCircle(center: sun, radius: w * 0.13)),
    );
    // 흘러가는 구름
    final cloud = Paint()..color = const Color(0xFF7C2D52).withValues(alpha: 0.55);
    for (final (y, size, speed, off) in [(0.16, 1.0, 0.5, 0.0), (0.28, 0.75, 0.8, 0.4), (0.42, 0.6, 1.1, 0.75)]) {
      final x = ((t * speed + off) % 1.0) * (w + 240) - 120;
      final c = Offset(x, h * y);
      for (final (dx, dy, rr) in [(-34.0, 4.0, 18.0), (-10.0, -6.0, 24.0), (18.0, 0.0, 20.0), (40.0, 6.0, 14.0)]) {
        canvas.drawOval(
            Rect.fromCenter(center: c + Offset(dx * size, dy * size), width: rr * 2.4 * size, height: rr * 1.3 * size),
            cloud);
      }
    }
    // 바다
    canvas.drawRect(
      Rect.fromLTWH(0, horizon, w, h - horizon),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF7C2D12), Color(0xFF3B1A3A), Color(0xFF140B24)],
        ).createShader(Rect.fromLTWH(0, horizon, w, h - horizon)),
    );
    // 해 아래 반짝이는 물결 띠
    final r = math.Random(5);
    for (int i = 0; i < 40; i++) {
      final depth = r.nextDouble();
      final y = horizon + 4 + depth * depth * (h - horizon) * 0.9;
      final spread = 0.06 + depth * 0.28;
      final x = w * (0.5 + (r.nextDouble() - 0.5) * 2 * spread);
      final tw = 0.5 + 0.5 * math.sin(t * 2 * math.pi * 4 + i * 1.7);
      final len = 6 + depth * 26;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(x, y), width: len, height: 1.6 + depth * 1.6), const Radius.circular(2)),
        Paint()..color = const Color(0xFFFED7AA).withValues(alpha: 0.15 + 0.5 * tw * (1 - depth * 0.5)),
      );
    }
    // 수평선 빛
    canvas.drawRect(
        Rect.fromLTWH(0, horizon - 1, w, 2), Paint()..color = const Color(0xFFFFEDD5).withValues(alpha: 0.5));
  }

  // 11차: 은하수 밤하늘. 깊은 보랏빛, 은하수 띠, 별똥별
  void _galaxy(Canvas canvas, Rect rect) {
    final w = rect.width, h = rect.height;
    final a = t * 2 * math.pi;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0B0626), Color(0xFF1A0F3D), Color(0xFF0A1433), Color(0xFF050314)],
        ).createShader(rect),
    );
    // 대각선으로 흐르는 은하수 띠
    canvas.save();
    canvas.translate(w / 2, h / 2);
    canvas.rotate(-0.6);
    for (final (dy, c, rr, al) in [
      (0.0, const Color(0xFF7C3AED), 0.30, 0.30),
      (-0.05, const Color(0xFF22D3EE), 0.18, 0.18),
      (0.06, const Color(0xFFF472B6), 0.16, 0.16),
    ]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(0, h * dy), width: h * 1.6, height: w * rr * (1 + 0.05 * math.sin(a))),
        Paint()
          ..color = c.withValues(alpha: al)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 50),
      );
    }
    final r = math.Random(23);
    for (int i = 0; i < 160; i++) {
      final x = (r.nextDouble() - 0.5) * h * 1.6;
      final g = (r.nextDouble() + r.nextDouble() + r.nextDouble()) / 3 - 0.5;
      final y = g * w * 0.5;
      final tw = 0.4 + 0.6 * (0.5 + 0.5 * math.sin(a * 3 + i));
      canvas.drawCircle(
          Offset(x, y), r.nextDouble() * 1.1 + 0.3, Paint()..color = Colors.white.withValues(alpha: 0.7 * tw));
    }
    canvas.restore();
    // 흩어진 큰 별
    final r2 = math.Random(77);
    for (int i = 0; i < 40; i++) {
      final p = Offset(r2.nextDouble() * w, r2.nextDouble() * h);
      final tw = 0.5 + 0.5 * math.sin(a * 4 + i * 2.1);
      final sz = r2.nextDouble() * 1.5 + 0.6;
      canvas.drawCircle(p, sz, Paint()..color = Colors.white.withValues(alpha: 0.5 + 0.5 * tw));
      if (sz > 1.6) {
        _glow(canvas, p, sz * 4, const Color(0xFFC4B5FD).withValues(alpha: 0.35 * tw), 4);
      }
    }
    // 가끔 지나가는 별똥별 (주기마다 두 번)
    for (int k = 0; k < 2; k++) {
      final u = (t * 2 + k * 0.5) % 1.0;
      if (u > 0.18) continue;
      final p = u / 0.18;
      final start = Offset(w * (0.2 + 0.5 * k), h * (0.08 + 0.12 * k));
      final head = start + Offset(w * 0.45, h * 0.18) * p;
      final tail = head - Offset(w * 0.12, h * 0.05);
      canvas.drawLine(
        tail,
        head,
        Paint()
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..shader = LinearGradient(colors: [Colors.transparent, Colors.white.withValues(alpha: 0.9 * (1 - p))])
              .createShader(Rect.fromPoints(tail, head)),
      );
    }
    _glow(canvas, Offset(w * 0.5, h * 1.05), w * 0.6, const Color(0xFF6D28D9).withValues(alpha: 0.25), 80);
  }

  @override
  bool shouldRepaint(covariant BackgroundPainter old) => old.t != t || old.theme != theme;
}
