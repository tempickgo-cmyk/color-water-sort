import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/world.dart';

/// 월드 맵 지역 배경 (7차: 겹겹이 움직이는 시차 배경)
/// 바다: 빛줄기·산호·물고기 떼 / 숲: 잎사귀 차양·햇살·떨어지는 잎 / 사막: 노을·겹친 모래 언덕·선인장
/// 눈: 오로라 커튼·눈 덮인 산과 전나무·세 겹 눈송이 / 우주: 성운·고리 행성·푸른 행성·별 세 겹
///
/// 큰 그림은 화면 위·아래와 양옆에 두고, 병이 놓이는 가운데는 조용하고 살짝 어둡게 해서
/// 병과 물 색이 먼저 보이게 합니다.
class RegionBackground extends StatefulWidget {
  final Region region;
  final Widget child;
  const RegionBackground({super.key, required this.region, required this.child});

  @override
  State<RegionBackground> createState() => _RegionBackgroundState();
}

class _RegionBackgroundState extends State<RegionBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
      vsync: this, animationBehavior: AnimationBehavior.preserve, duration: const Duration(seconds: 24))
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

  double get _a => t * 2 * math.pi;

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
    // 병이 놓이는 가운데는 살짝 어둡고 조용하게
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, 0.05),
          radius: 0.62,
          colors: [Colors.black.withValues(alpha: 0.24), Colors.black.withValues(alpha: 0)],
        ).createShader(rect),
    );
    // 가장자리 비네팅
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          radius: 0.95,
          colors: [Colors.transparent, Colors.black.withValues(alpha: 0.42)],
          stops: const [0.62, 1],
        ).createShader(rect),
    );
  }

  void _glow(Canvas c, Offset p, double r, Color color, double blur) => c.drawCircle(
      p,
      r,
      Paint()
        ..color = color
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur));

  /// 화면 폭보다 넓게 돌아가는 x (시차 스크롤)
  double _wrapX(double base, double speed, double w, {double margin = 60}) =>
      ((base + t * speed) % 1.0) * (w + margin * 2) - margin;

  // ───────────────────────── 바다 ─────────────────────────

  void _ocean(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    // 수면 물결 무늬 (위)
    final surf = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = const Color(0xFFBAE6FD).withValues(alpha: 0.16);
    for (int k = 0; k < 5; k++) {
      final p = Path();
      final y0 = h * (0.1 + k * 0.03);
      for (double x = 0; x <= w; x += 6) {
        final y = y0 + 4 * math.sin(x / (26 + k * 5) + _a * (1 + k * 0.3) + k);
        x == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
      }
      canvas.drawPath(p, surf);
    }
    // 부채꼴 빛줄기
    final ray = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18);
    for (int i = 0; i < 6; i++) {
      final x = 0.08 + i * 0.17;
      final sway = 0.04 * math.sin(_a + i * 1.3);
      final alpha = 0.08 + 0.07 * (0.5 + 0.5 * math.sin(_a * 2 + i * 2.1));
      ray.color = const Color(0xFFE0F2FE).withValues(alpha: alpha);
      canvas.drawPath(
        Path()
          ..moveTo(w * (x - 0.02), -10)
          ..lineTo(w * (x + 0.03), -10)
          ..lineTo(w * (x + 0.16 + sway), h * 0.75)
          ..lineTo(w * (x - 0.04 + sway), h * 0.75)
          ..close(),
        ray,
      );
    }
    // 물고기 떼 (먼 것은 위, 가까운 것은 아래)
    _fishSchool(canvas, Offset(_wrapX(0.1, 0.5, w, margin: 120), h * 0.29), 14, 5.5,
        const Color(0xFF7DD3FC).withValues(alpha: 0.28),
        seed: 3);
    _fishSchool(canvas, Offset(w - _wrapX(0.55, 0.35, w, margin: 120), h * 0.78), 9, 7,
        const Color(0xFF0C4A6E).withValues(alpha: 0.55),
        seed: 9, left: true);
    // 모래 바닥
    final sand = Path()..moveTo(0, h);
    for (double x = 0; x <= w; x += 10) {
      sand.lineTo(x, h * 0.855 + 7 * math.sin(x / 46));
    }
    sand
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(
      sand,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [const Color(0xFF155E75).withValues(alpha: 0.9), const Color(0xFF083344)],
        ).createShader(Rect.fromLTWH(0, h * 0.84, w, h * 0.16)),
    );
    // 산호 (아래 양 끝)
    _coral(canvas, Offset(w * 0.06, h * 0.88), 96, const Color(0xFFF472B6), 1);
    _coral(canvas, Offset(w * 0.2, h * 0.885), 60, const Color(0xFFFB923C), 2);
    _coral(canvas, Offset(w * 0.92, h * 0.88), 100, const Color(0xFFA78BFA), 3);
    _coral(canvas, Offset(w * 0.79, h * 0.89), 56, const Color(0xFFF472B6), 4);
    for (final (x, r, c) in [(0.28, 16.0, const Color(0xFFFDBA74)), (0.7, 20.0, const Color(0xFF5EEAD4))]) {
      final o = Offset(w * x, h * 0.875);
      canvas.drawArc(
          Rect.fromCircle(center: o, radius: r), math.pi, math.pi, true, Paint()..color = c.withValues(alpha: 0.45));
      canvas.drawArc(
          Rect.fromCircle(center: o, radius: r * 0.6),
          math.pi,
          math.pi,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = Colors.white.withValues(alpha: 0.2));
    }
    // 해초
    final weed = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF2DD4BF).withValues(alpha: 0.4);
    for (final x in [0.02, 0.12, 0.24, 0.76, 0.86, 0.97]) {
      final p = Path()..moveTo(x * w, h * 0.9);
      for (int k = 1; k <= 7; k++) {
        p.lineTo(x * w + 9 * math.sin(_a * 1.5 + k * 0.7 + x * 10), h * 0.9 - k * 17);
      }
      canvas.drawPath(p, weed);
    }
    // 위쪽을 지나가는 큰 물고기
    final fx = _wrapX(0.3, 1, w, margin: 80);
    _fish(
        canvas, Offset(fx, h * 0.31 + 6 * math.sin(_a * 4)), 15, const Color(0xFFFDE68A).withValues(alpha: 0.5), false);
    // 올라가는 거품
    final r = math.Random(11);
    final bubble = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    for (int i = 0; i < 26; i++) {
      final x0 = r.nextDouble();
      final speed = 1 + r.nextDouble() * 1.5;
      final phase = r.nextDouble();
      final y = 1.1 - ((t * speed + phase) % 1.0) * 1.2;
      final x = x0 + 0.015 * math.sin(_a * 3 + i);
      final rad = 1.5 + r.nextDouble() * 4;
      bubble.color = Colors.white.withValues(alpha: 0.18 + 0.2 * r.nextDouble());
      canvas.drawCircle(Offset(x * w, y * h), rad, bubble);
    }
  }

  void _coral(Canvas canvas, Offset base, double size, Color color, int seed) {
    final r = math.Random(seed);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.55);
    final tip = Paint()..color = Color.lerp(color, Colors.white, 0.4)!.withValues(alpha: 0.6);
    void branch(Offset from, double angle, double len, double width, int depth) {
      final sway = 0.05 * math.sin(_a * 1.2 + seed + depth);
      final to = from + Offset(math.cos(angle + sway), math.sin(angle + sway)) * len;
      paint.strokeWidth = width;
      canvas.drawLine(from, to, paint);
      if (depth == 0) {
        canvas.drawCircle(to, width * 0.8, tip);
        return;
      }
      branch(to, angle - 0.45 - r.nextDouble() * 0.25, len * 0.72, width * 0.72, depth - 1);
      branch(to, angle + 0.4 + r.nextDouble() * 0.25, len * 0.68, width * 0.72, depth - 1);
    }

    branch(base, -math.pi / 2, size * 0.42, size * 0.13, 3);
  }

  void _fishSchool(Canvas canvas, Offset center, int count, double size, Color color,
      {required int seed, bool left = false}) {
    final r = math.Random(seed);
    for (int i = 0; i < count; i++) {
      final o = center +
          Offset((r.nextDouble() - 0.5) * size * 18, (r.nextDouble() - 0.5) * size * 7 + 2 * math.sin(_a * 5 + i));
      _fish(canvas, o, size * (0.75 + 0.5 * r.nextDouble()), color, left);
    }
  }

  void _fish(Canvas canvas, Offset c, double size, Color color, bool left) {
    final d = left ? -1.0 : 1.0;
    final body = Path()
      ..moveTo(c.dx + d * size, c.dy)
      ..quadraticBezierTo(c.dx, c.dy - size * 0.55, c.dx - d * size * 0.7, c.dy)
      ..quadraticBezierTo(c.dx, c.dy + size * 0.55, c.dx + d * size, c.dy)
      ..close()
      ..moveTo(c.dx - d * size * 0.6, c.dy)
      ..lineTo(c.dx - d * size * 1.2, c.dy - size * 0.4)
      ..lineTo(c.dx - d * size * 1.2, c.dy + size * 0.4)
      ..close();
    canvas.drawPath(body, Paint()..color = color);
  }

  // ───────────────────────── 숲 ─────────────────────────

  void _forest(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    // 왼쪽 위에서 비스듬히 들어오는 햇살
    _glow(canvas, Offset(w * 0.15, h * 0.02), w * 0.45, const Color(0xFFFEF9C3).withValues(alpha: 0.16), 70);
    for (int i = 0; i < 5; i++) {
      final alpha = 0.07 + 0.07 * (0.5 + 0.5 * math.sin(_a * 2 + i * 1.7));
      canvas.drawPath(
        Path()
          ..moveTo(w * (0.02 + i * 0.1), -10)
          ..lineTo(w * (0.08 + i * 0.1), -10)
          ..lineTo(w * (0.62 + i * 0.12), h * 0.85)
          ..lineTo(w * (0.5 + i * 0.12), h * 0.85)
          ..close(),
        Paint()
          ..color = const Color(0xFFFEF08A).withValues(alpha: alpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
      );
    }
    // 겹친 언덕과 안개 (아래)
    for (int layer = 0; layer < 3; layer++) {
      final base = h * (0.74 + layer * 0.055);
      final shift = t * (20 + layer * 30);
      final p = Path()..moveTo(0, h);
      for (double x = 0; x <= w; x += 8) {
        p.lineTo(
            x, base - 18 * math.sin((x + shift) / (70 - layer * 12) + layer * 2) - 10 * math.sin((x + shift) / 23));
      }
      p
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(
          p,
          Paint()
            ..color = Color.lerp(const Color(0xFF166534), const Color(0xFF021A0D), layer / 2)!
                .withValues(alpha: 0.75 + layer * 0.1));
      if (layer == 0) {
        final fog = Rect.fromLTWH(0, base - 30, w, 40);
        canvas.drawRect(
          fog,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [const Color(0xFFD9F99D).withValues(alpha: 0), const Color(0xFFD9F99D).withValues(alpha: 0.10)],
            ).createShader(fog),
        );
      }
    }
    // 양옆 나무 기둥
    for (final (x, wd) in [(0.0, 26.0), (0.94, 30.0)]) {
      final r = Rect.fromLTWH(w * x - 6, 0, wd, h);
      canvas.drawRect(
        r,
        Paint()
          ..shader =
              const LinearGradient(colors: [Color(0xFF1C1307), Color(0xFF3F2A12), Color(0xFF1C1307)]).createShader(r),
      );
    }
    // 위쪽 잎사귀 차양
    final r = math.Random(5);
    for (int i = 0; i < 34; i++) {
      final edge = i.isEven;
      final x = edge ? r.nextDouble() * w * 0.16 : w - r.nextDouble() * w * 0.16;
      final y = r.nextDouble() * h * 0.06 + h * (0.24 + 0.02 * math.sin(r.nextDouble() * 6));
      final sz = 10 + r.nextDouble() * 14;
      final ang = r.nextDouble() * math.pi + 0.15 * math.sin(_a * 2 + i);
      final shade = Color.lerp(const Color(0xFF15803D), const Color(0xFF052E16), r.nextDouble())!;
      _leaf(canvas, Offset(x, y), sz, ang, shade.withValues(alpha: 0.9));
    }
    // 떨어지는 잎
    final f = math.Random(77);
    for (int i = 0; i < 9; i++) {
      final speed = 0.6 + f.nextDouble() * 0.6;
      final ph = f.nextDouble();
      final y = ((t * speed + ph) % 1.0) * h * 1.1 - 20;
      final x = f.nextDouble() * w + 30 * math.sin(_a * 2 + i * 1.7);
      final c = [const Color(0xFF86EFAC), const Color(0xFFFDE047), const Color(0xFFFB923C)][i % 3];
      _leaf(canvas, Offset(x, y), 8 + f.nextDouble() * 4, _a * 3 + i, c.withValues(alpha: 0.55));
    }
    // 반딧불
    final g = math.Random(23);
    for (int i = 0; i < 22; i++) {
      final cx = g.nextDouble(), cy = 0.3 + g.nextDouble() * 0.6;
      final ph = g.nextDouble() * 6;
      final p = Offset((cx + 0.03 * math.sin(_a * 2 + ph)) * w, (cy + 0.02 * math.cos(_a * 3 + ph)) * h);
      final blink = 0.3 + 0.7 * (0.5 + 0.5 * math.sin(_a * 5 + ph));
      _glow(canvas, p, 6, const Color(0xFFFDE047).withValues(alpha: 0.32 * blink), 6);
      canvas.drawCircle(p, 1.6, Paint()..color = const Color(0xFFFEF9C3).withValues(alpha: blink));
    }
    // 아래 양쪽 고사리
    for (final (x, flip) in [(0.08, 1.0), (0.92, -1.0)]) {
      for (int k = 0; k < 5; k++) {
        final base = Offset(w * x, h * 0.89);
        final ang = -math.pi / 2 + flip * (-0.9 + k * 0.32) + 0.05 * math.sin(_a * 2 + k);
        final tip = base + Offset(math.cos(ang), math.sin(ang)) * (70 + k * 6.0);
        canvas.drawLine(
            base,
            tip,
            Paint()
              ..strokeWidth = 2
              ..color = const Color(0xFF4ADE80).withValues(alpha: 0.4));
        for (double u = 0.2; u < 1; u += 0.12) {
          final p = Offset.lerp(base, tip, u)!;
          _leaf(canvas, p, 7 * (1.1 - u), ang + 1.2, const Color(0xFF22C55E).withValues(alpha: 0.45));
          _leaf(canvas, p, 7 * (1.1 - u), ang - 1.2, const Color(0xFF16A34A).withValues(alpha: 0.45));
        }
      }
    }
  }

  void _leaf(Canvas canvas, Offset c, double size, double angle, Color color) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(angle);
    final p = Path()
      ..moveTo(0, -size)
      ..quadraticBezierTo(size * 0.6, 0, 0, size)
      ..quadraticBezierTo(-size * 0.6, 0, 0, -size)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
    canvas.restore();
  }

  // ───────────────────────── 사막 ─────────────────────────

  void _desert(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    // 노을 하늘
    final sky = Rect.fromLTWH(0, 0, w, h * 0.9);
    canvas.drawRect(
      sky,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF3B0764).withValues(alpha: 0.75),
            const Color(0xFF9D174D).withValues(alpha: 0.45),
            const Color(0xFFF97316).withValues(alpha: 0.45),
            const Color(0xFFFDE68A).withValues(alpha: 0.4),
          ],
          stops: const [0, 0.35, 0.72, 0.9],
        ).createShader(sky),
    );
    // 첫 별
    final st = math.Random(8);
    for (int i = 0; i < 24; i++) {
      final p = Offset(st.nextDouble() * w, st.nextDouble() * h * 0.22);
      canvas.drawCircle(p, 0.6 + st.nextDouble(),
          Paint()..color = Colors.white.withValues(alpha: 0.5 * (0.5 + 0.5 * math.sin(_a * 3 + i))));
    }
    // 지평선의 큰 해
    final sun = Offset(w * 0.68, h * 0.72);
    _glow(canvas, sun, 120, const Color(0xFFFB923C).withValues(alpha: 0.35), 60);
    canvas.drawCircle(
      sun,
      46,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFF7AE), Color(0xFFFDBA74), Color(0xFFF43F5E)],
        ).createShader(Rect.fromCircle(center: sun, radius: 46)),
    );
    for (int k = 0; k < 3; k++) {
      final y = h * (0.68 + k * 0.024);
      final x = _wrapX(0.2 + k * 0.3, 0.4 + k * 0.15, w, margin: 100);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(x, y), width: 110 - k * 20, height: 4), const Radius.circular(2)),
        Paint()..color = const Color(0xFF7C2D12).withValues(alpha: 0.35),
      );
    }
    // 새
    for (int i = 0; i < 4; i++) {
      final x = _wrapX(0.1 + i * 0.07, 1, w, margin: 80);
      final y = h * (0.29 + i * 0.02) + 4 * math.sin(_a * 4 + i);
      final flap = 4 * math.sin(_a * 16 + i);
      final p = Path()
        ..moveTo(x - 8, y - flap)
        ..quadraticBezierTo(x - 3, y - 2, x, y + 1)
        ..quadraticBezierTo(x + 3, y - 2, x + 8, y - flap);
      canvas.drawPath(
          p,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = const Color(0xFF3B0764).withValues(alpha: 0.6));
    }
    // 모래 언덕 네 겹
    const colors = [Color(0xFFD97706), Color(0xFFB45309), Color(0xFF92400E), Color(0xFF5B210A)];
    for (int k = 0; k < 4; k++) {
      final base = h * (0.73 + k * 0.05);
      final shift = t * (30 + k * 60);
      final p = Path()..moveTo(0, h);
      for (double x = 0; x <= w; x += 6) {
        p.lineTo(x, base - 16 * math.sin((x + shift) / (110 + k * 25) + k * 1.7));
      }
      p
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(
        p,
        Paint()
          ..shader = LinearGradient(
            colors: [Color.lerp(colors[k], const Color(0xFFFDE68A), 0.25)!, colors[k]],
          ).createShader(Rect.fromLTWH(0, base - 20, w, h - base + 20)),
      );
    }
    for (final (x, sc) in [(0.08, 1.0), (0.9, 0.8)]) {
      _cactus(canvas, Offset(w * x, h * 0.89), 70 * sc);
    }
    // 날리는 모래
    final r = math.Random(31);
    for (int i = 0; i < 30; i++) {
      final y = h * (0.7 + r.nextDouble() * 0.2);
      final x = ((r.nextDouble() + t * (1.2 + r.nextDouble())) % 1.0) * w;
      canvas.drawCircle(Offset(x, y), 1.1, Paint()..color = const Color(0xFFFDE68A).withValues(alpha: 0.4));
    }
  }

  void _cactus(Canvas canvas, Offset base, double hgt) {
    final paint = Paint()
      ..color = const Color(0xFF14532D).withValues(alpha: 0.95)
      ..strokeCap = StrokeCap.round;
    paint.strokeWidth = hgt * 0.22;
    canvas.drawLine(base, base - Offset(0, hgt), paint);
    paint.strokeWidth = hgt * 0.14;
    canvas.drawLine(base - Offset(0, hgt * 0.45), base - Offset(hgt * 0.3, hgt * 0.45), paint);
    canvas.drawLine(base - Offset(hgt * 0.3, hgt * 0.45), base - Offset(hgt * 0.3, hgt * 0.75), paint);
    canvas.drawLine(base - Offset(0, hgt * 0.6), base - Offset(-hgt * 0.28, hgt * 0.6), paint);
    canvas.drawLine(base - Offset(-hgt * 0.28, hgt * 0.6), base - Offset(-hgt * 0.28, hgt * 0.85), paint);
  }

  // ───────────────────────── 눈 ─────────────────────────

  void _snow(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final st = math.Random(19);
    for (int i = 0; i < 40; i++) {
      final p = Offset(st.nextDouble() * w, st.nextDouble() * h * 0.35);
      canvas.drawCircle(p, 0.5 + st.nextDouble() * 0.9,
          Paint()..color = Colors.white.withValues(alpha: 0.6 * (0.5 + 0.5 * math.sin(_a * 4 + i))));
    }
    // 오로라 커튼
    const auroraColors = [Color(0xFF4ADE80), Color(0xFF2DD4BF), Color(0xFFA78BFA)];
    for (int band = 0; band < 3; band++) {
      final baseY = h * (0.2 + band * 0.04);
      for (double x = -10; x <= w + 10; x += 5) {
        final y = baseY + 22 * math.sin(x / (80 + band * 20) + _a * (1 + band * 0.4) + band * 2);
        final len = 60 + 30 * math.sin(x / 33 + _a * 2 + band);
        final strength = 0.5 + 0.5 * math.sin(x / 50 - _a * 3 + band * 1.3);
        final r = Rect.fromLTWH(x, y, 6, len);
        canvas.drawRect(
          r,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                auroraColors[band].withValues(alpha: 0.0),
                auroraColors[band].withValues(alpha: 0.16 * strength),
                auroraColors[band].withValues(alpha: 0.0),
              ],
              stops: const [0, 0.3, 1],
            ).createShader(r),
        );
      }
    }
    // 눈 덮인 먼 산
    final peaks = [(0.0, 0.8), (0.16, 0.62), (0.34, 0.74), (0.55, 0.58), (0.76, 0.72), (0.92, 0.63), (1.05, 0.8)];
    final m = Path()..moveTo(0, h);
    for (final (x, y) in peaks) {
      m.lineTo(w * x, h * y);
    }
    m
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(
      m,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [const Color(0xFF64748B).withValues(alpha: 0.45), const Color(0xFF1E293B).withValues(alpha: 0.75)],
        ).createShader(Rect.fromLTWH(0, h * 0.58, w, h * 0.42)),
    );
    for (int i = 1; i < peaks.length - 1; i++) {
      final (x, y) = peaks[i];
      final (lx, ly) = peaks[i - 1];
      final (rx, ry) = peaks[i + 1];
      final cap = Path()
        ..moveTo(w * x, h * y)
        ..lineTo(w * (x + (lx - x) * 0.25), h * (y + (ly - y) * 0.25))
        ..lineTo(w * (x + (lx - x) * 0.12), h * (y + (ly - y) * 0.32))
        ..lineTo(w * x, h * (y + 0.02))
        ..lineTo(w * (x + (rx - x) * 0.14), h * (y + (ry - y) * 0.3))
        ..lineTo(w * (x + (rx - x) * 0.25), h * (y + (ry - y) * 0.25))
        ..close();
      canvas.drawPath(cap, Paint()..color = Colors.white.withValues(alpha: 0.7));
    }
    // 눈 쌓인 땅과 전나무
    final ground = Path()..moveTo(0, h);
    for (double x = 0; x <= w; x += 8) {
      ground.lineTo(x, h * 0.855 - 8 * math.sin(x / 60));
    }
    ground
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(ground, Paint()..color = const Color(0xFFE2E8F0).withValues(alpha: 0.85));
    for (final (x, sc) in [(0.05, 1.0), (0.14, 0.7), (0.87, 0.85), (0.96, 1.1)]) {
      _pine(canvas, Offset(w * x, h * 0.88), 100 * sc);
    }
    // 눈송이 세 겹
    for (int layer = 0; layer < 3; layer++) {
      final r = math.Random(17 + layer);
      final n = [40, 22, 8][layer];
      for (int i = 0; i < n; i++) {
        final speed = (0.8 + r.nextDouble() * 0.6) * (1 + layer);
        final y = ((r.nextDouble() + t * speed) % 1.0) * (h + 20) - 10;
        final x = r.nextDouble() * w + (8 + layer * 8) * math.sin(_a * 2 + i);
        if (layer < 2) {
          canvas.drawCircle(Offset(x, y), 0.8 + layer * 1.0 + r.nextDouble(),
              Paint()..color = Colors.white.withValues(alpha: 0.45 + layer * 0.2));
        } else {
          _flake(canvas, Offset(x, y), 6 + r.nextDouble() * 3, _a * 2 + i);
        }
      }
    }
  }

  void _pine(Canvas canvas, Offset base, double hgt) {
    canvas.drawRect(Rect.fromCenter(center: base - Offset(0, hgt * 0.05), width: hgt * 0.08, height: hgt * 0.12),
        Paint()..color = const Color(0xFF3F2A12));
    for (int k = 0; k < 3; k++) {
      final top = base.dy - hgt * (0.45 + k * 0.25);
      final bottom = base.dy - hgt * (0.05 + k * 0.22);
      final half = hgt * (0.32 - k * 0.08);
      final tri = Path()
        ..moveTo(base.dx, top)
        ..lineTo(base.dx + half, bottom)
        ..lineTo(base.dx - half, bottom)
        ..close();
      canvas.drawPath(tri, Paint()..color = const Color(0xFF14532D).withValues(alpha: 0.95));
      final snow = Path()
        ..moveTo(base.dx, top)
        ..lineTo(base.dx + half * 0.5, top + (bottom - top) * 0.5)
        ..lineTo(base.dx, top + (bottom - top) * 0.4)
        ..lineTo(base.dx - half * 0.5, top + (bottom - top) * 0.5)
        ..close();
      canvas.drawPath(snow, Paint()..color = Colors.white.withValues(alpha: 0.85));
    }
  }

  void _flake(Canvas canvas, Offset c, double r, double angle) {
    final p = Paint()
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.85);
    for (int k = 0; k < 6; k++) {
      final a = angle + k * math.pi / 3;
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(c, c + d * r, p);
      final m = c + d * r * 0.55;
      canvas.drawLine(m, m + Offset(math.cos(a + 0.7), math.sin(a + 0.7)) * r * 0.3, p);
      canvas.drawLine(m, m + Offset(math.cos(a - 0.7), math.sin(a - 0.7)) * r * 0.3, p);
    }
  }

  // ───────────────────────── 우주 ─────────────────────────

  void _space(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    // 성운
    final neb = math.Random(4);
    const nebColors = [Color(0xFFC026D3), Color(0xFF7C3AED), Color(0xFF2563EB), Color(0xFF0D9488), Color(0xFFDB2777)];
    for (int i = 0; i < 12; i++) {
      final upper = i < 6;
      final c = Offset(
        w * (upper ? 0.05 + neb.nextDouble() * 0.45 : 0.5 + neb.nextDouble() * 0.5),
        h * (upper ? 0.15 + neb.nextDouble() * 0.2 : 0.65 + neb.nextDouble() * 0.25),
      );
      final drift = Offset(10 * math.sin(_a + i), 8 * math.cos(_a + i * 0.7));
      _glow(canvas, c + drift, w * (0.12 + neb.nextDouble() * 0.12),
          nebColors[i % nebColors.length].withValues(alpha: 0.13 + neb.nextDouble() * 0.08), 50);
    }
    // 별 세 겹
    for (int layer = 0; layer < 3; layer++) {
      final r = math.Random(42 + layer);
      final n = [90, 40, 14][layer];
      for (int i = 0; i < n; i++) {
        final x = ((r.nextDouble() + t * (0.02 + layer * 0.05)) % 1.0) * w;
        final y = r.nextDouble() * h;
        final tw = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(_a * (3 + layer) + i));
        final rad = 0.4 + layer * 0.5 + r.nextDouble() * 0.6;
        canvas.drawCircle(Offset(x, y), rad, Paint()..color = Colors.white.withValues(alpha: 0.75 * tw));
        if (layer == 2) {
          final cross = Paint()
            ..strokeWidth = 0.8
            ..color = Colors.white.withValues(alpha: 0.4 * tw);
          canvas.drawLine(Offset(x - 5, y), Offset(x + 5, y), cross);
          canvas.drawLine(Offset(x, y - 5), Offset(x, y + 5), cross);
        }
      }
    }
    // 고리 행성: 고리 뒤쪽, 행성, 고리 앞쪽 순서
    final planet = Offset(w * 0.9, h * 0.3 + 5 * math.sin(_a));
    const pr = 30.0;
    const ringRect = Rect.fromLTWH(-56, -11, 112, 22);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..shader = const LinearGradient(colors: [Color(0xFFFDE68A), Color(0xFFF9A8D4), Color(0xFFFDE68A)])
          .createShader(ringRect);
    canvas.save();
    canvas.translate(planet.dx, planet.dy);
    canvas.rotate(-0.38);
    canvas.drawArc(ringRect, math.pi, math.pi, false, ring);
    canvas.restore();
    _glow(canvas, planet, pr + 6, const Color(0xFFC084FC).withValues(alpha: 0.35), 12);
    final pRect = Rect.fromCircle(center: planet, radius: pr);
    canvas.drawCircle(
      planet,
      pr,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.45, -0.45),
          colors: [Color(0xFFFBCFE8), Color(0xFFC084FC), Color(0xFF581C87), Color(0xFF1E0B3A)],
          stops: [0, 0.35, 0.8, 1],
        ).createShader(pRect),
    );
    canvas.save();
    canvas.clipPath(Path()..addOval(pRect));
    for (int k = -2; k <= 2; k++) {
      canvas.drawLine(
        planet + Offset(-pr, k * 9 - 4),
        planet + Offset(pr, k * 9 + 4),
        Paint()
          ..strokeWidth = 3
          ..color = Colors.white.withValues(alpha: 0.10),
      );
    }
    canvas.restore();
    canvas.save();
    canvas.translate(planet.dx, planet.dy);
    canvas.rotate(-0.38);
    canvas.drawArc(ringRect, 0, math.pi, false, ring);
    canvas.restore();
    // 푸른 행성 (왼쪽 아래)
    final earth = Offset(w * (0.06 + 0.01 * math.cos(_a)), h * 0.8);
    final eRect = Rect.fromCircle(center: earth, radius: 38);
    _glow(canvas, earth, 44, const Color(0xFF38BDF8).withValues(alpha: 0.35), 16);
    canvas.drawCircle(
      earth,
      38,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.4, -0.5),
          colors: [Color(0xFFBAE6FD), Color(0xFF0284C7), Color(0xFF082F49)],
          stops: [0, 0.5, 1],
        ).createShader(eRect),
    );
    canvas.save();
    canvas.clipPath(Path()..addOval(eRect));
    final land = Paint()..color = const Color(0xFF4ADE80).withValues(alpha: 0.35);
    final off = (t * 80) % 76;
    for (final dx in [-76.0, 0.0]) {
      canvas.drawOval(Rect.fromLTWH(earth.dx - 30 + off + dx, earth.dy - 18, 26, 16), land);
      canvas.drawOval(Rect.fromLTWH(earth.dx - 6 + off + dx, earth.dy + 4, 30, 14), land);
    }
    canvas.restore();
    // 작은 달
    final moon = Offset(w * 0.2 + 14 * math.cos(_a), h * 0.72 + 6 * math.sin(_a));
    canvas.drawCircle(moon, 9, Paint()..color = const Color(0xFFCBD5E1).withValues(alpha: 0.75));
    canvas.drawCircle(moon + const Offset(-2, -2), 2, Paint()..color = const Color(0xFF94A3B8).withValues(alpha: 0.8));
    // 별똥별
    for (int k = 0; k < 2; k++) {
      final st = (t * 4 + k * 0.5) % 1.0;
      if (st < 0.18) {
        final u = st / 0.18;
        final a = Offset(w * (0.1 + 0.7 * u + k * 0.1), h * (0.27 + 0.06 * u + k * 0.4));
        final b = a - const Offset(50, 16);
        canvas.drawLine(
          a,
          b,
          Paint()
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round
            ..shader = LinearGradient(colors: [Colors.white, Colors.white.withValues(alpha: 0)])
                .createShader(Rect.fromPoints(a, b)),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant RegionPainter old) => old.t != t || old.region != region;
}
