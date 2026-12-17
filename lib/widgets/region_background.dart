import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/world.dart';

/// 월드 맵 지역 배경 (바다 거품, 숲 반딧불, 사막 해와 모래 언덕, 눈송이, 우주 행성)
class RegionBackground extends StatefulWidget {
  final Region region;
  final Widget child;
  const RegionBackground({super.key, required this.region, required this.child});

  @override
  State<RegionBackground> createState() => _RegionBackgroundState();
}

class _RegionBackgroundState extends State<RegionBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 16))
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
            builder: (context, _) => CustomPaint(painter: RegionPainter(widget.region, _ctrl.value)),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class RegionPainter extends CustomPainter {
  final Region region;
  final double t; // 0..1 반복
  RegionPainter(this.region, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [region.top, Color.lerp(region.top, region.bottom, 0.55)!, region.bottom],
        ).createShader(rect),
    );
    switch (region) {
      case Region.ocean:
        _ocean(canvas, size);
      case Region.forest:
        _forest(canvas, size);
      case Region.desert:
        _desert(canvas, size);
      case Region.snow:
        _snow(canvas, size);
      case Region.space:
        _space(canvas, size);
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

  double get _a => t * 2 * math.pi;

  void _glow(Canvas c, Offset p, double r, Color color, double blur) => c.drawCircle(
      p,
      r,
      Paint()
        ..color = color
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur));

  void _ocean(Canvas canvas, Size s) {
    // 위에서 비치는 햇살 줄기
    final ray = Paint()
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20)
      ..color = const Color(0xFFBAE6FD).withValues(alpha: 0.10);
    for (final x in [0.2, 0.45, 0.7, 0.9]) {
      final sway = 0.03 * math.sin(_a + x * 7);
      canvas.drawPath(
        Path()
          ..moveTo(s.width * (x - 0.03), -10)
          ..lineTo(s.width * (x + 0.03), -10)
          ..lineTo(s.width * (x + 0.12 + sway), s.height * 0.8)
          ..lineTo(s.width * (x - 0.08 + sway), s.height * 0.8)
          ..close(),
        ray,
      );
    }
    // 올라가는 거품
    final r = math.Random(11);
    final bubble = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (int i = 0; i < 34; i++) {
      final x0 = r.nextDouble();
      final speed = 0.5 + r.nextDouble();
      final phase = r.nextDouble();
      final y = 1.1 - ((t * speed + phase) % 1.0) * 1.2;
      final x = x0 + 0.015 * math.sin(_a * 3 + i);
      final rad = 2 + r.nextDouble() * 5;
      bubble.color = Colors.white.withValues(alpha: 0.25 + 0.2 * r.nextDouble());
      canvas.drawCircle(Offset(x * s.width, y * s.height), rad, bubble);
    }
    // 바닥 모래와 해초
    final sand = Path()..moveTo(0, s.height);
    for (double x = 0; x <= s.width; x += 10) {
      sand.lineTo(x, s.height * 0.93 + 8 * math.sin(x / 50));
    }
    sand
      ..lineTo(s.width, s.height)
      ..close();
    canvas.drawPath(sand, Paint()..color = const Color(0xFF0E3B52).withValues(alpha: 0.9));
    final weed = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF14B8A6).withValues(alpha: 0.35);
    for (final x in [0.06, 0.13, 0.85, 0.93]) {
      final p = Path()..moveTo(x * s.width, s.height);
      for (int k = 1; k <= 6; k++) {
        p.lineTo(x * s.width + 8 * math.sin(_a + k * 0.8 + x * 10), s.height - k * 22);
      }
      canvas.drawPath(p, weed);
    }
  }

  void _forest(Canvas canvas, Size s) {
    _glow(canvas, Offset(s.width * 0.5, s.height * 0.12), s.width * 0.5,
        const Color(0xFF86EFAC).withValues(alpha: 0.12), 80);
    // 겹친 나무 실루엣
    for (int layer = 0; layer < 3; layer++) {
      final r = math.Random(5 + layer);
      final base = s.height * (0.78 + layer * 0.08);
      final color = Color.lerp(const Color(0xFF166534), const Color(0xFF021A0D), layer / 2)!.withValues(alpha: 0.85);
      final paint = Paint()..color = color;
      for (double x = -20; x < s.width + 40; x += 38 + r.nextDouble() * 22) {
        final h = 90 + r.nextDouble() * 90 - layer * 10;
        final w = 34 + r.nextDouble() * 20;
        canvas.drawPath(
          Path()
            ..moveTo(x, base)
            ..lineTo(x + w / 2, base - h)
            ..lineTo(x + w, base)
            ..close(),
          paint,
        );
      }
      canvas.drawRect(Rect.fromLTWH(0, base - 1, s.width, s.height - base + 1), paint);
    }
    // 반딧불
    final r = math.Random(23);
    for (int i = 0; i < 26; i++) {
      final cx = r.nextDouble(), cy = 0.25 + r.nextDouble() * 0.6;
      final ph = r.nextDouble() * 6;
      final p = Offset(
        (cx + 0.03 * math.sin(_a * 2 + ph)) * s.width,
        (cy + 0.02 * math.cos(_a * 3 + ph)) * s.height,
      );
      final blink = 0.4 + 0.6 * (0.5 + 0.5 * math.sin(_a * 5 + ph));
      _glow(canvas, p, 7, const Color(0xFFFDE047).withValues(alpha: 0.35 * blink), 6);
      canvas.drawCircle(p, 1.8, Paint()..color = const Color(0xFFFEF9C3).withValues(alpha: blink));
    }
  }

  void _desert(Canvas canvas, Size s) {
    // 해와 열기
    final sun = Offset(s.width * 0.72, s.height * 0.18);
    _glow(canvas, sun, 90, const Color(0xFFFDE68A).withValues(alpha: 0.35), 50);
    canvas.drawCircle(sun, 34 + 2 * math.sin(_a * 2), Paint()..color = const Color(0xFFFFE08A).withValues(alpha: 0.9));
    // 모래 언덕 세 겹
    final colors = [const Color(0xFFB45309), const Color(0xFF92400E), const Color(0xFF6B2A0A)];
    for (int k = 0; k < 3; k++) {
      final base = s.height * (0.7 + k * 0.1);
      final p = Path()..moveTo(0, s.height);
      for (double x = 0; x <= s.width; x += 8) {
        p.lineTo(x, base + 22 * math.sin(x / (120 + k * 30) + k * 1.7 + _a * 0.2));
      }
      p
        ..lineTo(s.width, s.height)
        ..close();
      canvas.drawPath(p, Paint()..color = colors[k].withValues(alpha: 0.85));
    }
    // 날리는 모래 알갱이
    final r = math.Random(31);
    for (int i = 0; i < 40; i++) {
      final y = r.nextDouble() * s.height;
      final x = ((r.nextDouble() + t * (0.6 + r.nextDouble())) % 1.0) * s.width;
      canvas.drawCircle(Offset(x, y), 1.2, Paint()..color = const Color(0xFFFDE68A).withValues(alpha: 0.35));
    }
  }

  void _snow(Canvas canvas, Size s) {
    // 오로라 띠
    for (int k = 0; k < 2; k++) {
      final p = Path();
      for (double x = 0; x <= s.width; x += 10) {
        final y = s.height * (0.18 + k * 0.08) + 18 * math.sin(x / 70 + _a + k);
        if (x == 0) {
          p.moveTo(x, y);
        } else {
          p.lineTo(x, y);
        }
      }
      canvas.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 26
          ..color = (k == 0 ? const Color(0xFF5EEAD4) : const Color(0xFFA5B4FC)).withValues(alpha: 0.18)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
      );
    }
    // 눈 덮인 산
    final mount = Paint()..color = const Color(0xFFE2E8F0).withValues(alpha: 0.22);
    final m = Path()
      ..moveTo(0, s.height * 0.86)
      ..lineTo(s.width * 0.22, s.height * 0.68)
      ..lineTo(s.width * 0.42, s.height * 0.84)
      ..lineTo(s.width * 0.66, s.height * 0.62)
      ..lineTo(s.width, s.height * 0.86)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    canvas.drawPath(m, mount);
    // 내리는 눈
    final r = math.Random(17);
    for (int i = 0; i < 60; i++) {
      final speed = 0.4 + r.nextDouble() * 0.8;
      final y = ((r.nextDouble() + t * speed) % 1.0) * s.height;
      final x = r.nextDouble() * s.width + 10 * math.sin(_a * 2 + i);
      canvas.drawCircle(Offset(x, y), 1 + r.nextDouble() * 2.2, Paint()..color = Colors.white.withValues(alpha: 0.7));
    }
  }

  void _space(Canvas canvas, Size s) {
    // 별
    final r = math.Random(42);
    for (int i = 0; i < 110; i++) {
      final p = Offset(r.nextDouble() * s.width, r.nextDouble() * s.height);
      final tw = 0.3 + 0.7 * (0.5 + 0.5 * math.sin(_a * 3 + i));
      canvas.drawCircle(p, r.nextDouble() * 1.4 + 0.3, Paint()..color = Colors.white.withValues(alpha: 0.7 * tw));
    }
    // 성운
    _glow(canvas, Offset(s.width * 0.25, s.height * 0.3), s.width * 0.35,
        const Color(0xFFC026D3).withValues(alpha: 0.18), 80);
    _glow(canvas, Offset(s.width * 0.8, s.height * 0.65), s.width * 0.3, const Color(0xFF2563EB).withValues(alpha: 0.2),
        80);
    // 고리 행성
    final planet = Offset(s.width * 0.82, s.height * 0.16 + 6 * math.sin(_a));
    canvas.drawCircle(
      planet,
      30,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.4, -0.4),
          colors: [Color(0xFFFBCFE8), Color(0xFFA855F7), Color(0xFF4C1D95)],
        ).createShader(Rect.fromCircle(center: planet, radius: 30)),
    );
    canvas.save();
    canvas.translate(planet.dx, planet.dy);
    canvas.rotate(-0.35);
    canvas.drawOval(
      const Rect.fromLTWH(-52, -9, 104, 18),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFFFDE68A).withValues(alpha: 0.7),
    );
    canvas.restore();
    // 작은 달
    final moon = Offset(s.width * (0.12 + 0.04 * math.cos(_a)), s.height * 0.82);
    canvas.drawCircle(moon, 14, Paint()..color = const Color(0xFF94A3B8).withValues(alpha: 0.7));
    // 별똥별
    final st = (t * 3) % 1.0;
    if (st < 0.25) {
      final k = st / 0.25;
      final a = Offset(s.width * (0.1 + 0.6 * k), s.height * (0.05 + 0.2 * k));
      canvas.drawLine(
        a,
        a - const Offset(40, 14),
        Paint()
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..shader = LinearGradient(colors: [Colors.white, Colors.white.withValues(alpha: 0)])
              .createShader(Rect.fromPoints(a, a - const Offset(40, 14))),
      );
    }
  }

  @override
  bool shouldRepaint(covariant RegionPainter old) => old.t != t || old.region != region;
}
