import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../models/cosmetics.dart';

/// 11차: 물줄기를 따라 흩날리는 효과 (상점에서 코인으로 삼)
class PourTrailPainter {
  PourTrailPainter._();

  /// [at] 은 물줄기 위의 점 (0 입구 → 1 수면). [from]..[to] 구간에만 그림.
  /// [phase] 초 단위 시계, [water] 물 색, [strength] 0..1 (끊길 때 옅어짐)
  static void paint(
    Canvas canvas,
    PourTrail trail,
    Offset Function(double) at,
    double from,
    double to,
    double phase,
    Color water, {
    double strength = 1,
    double width = 6,
  }) {
    if (trail == PourTrail.none || to <= from || strength <= 0.01) return;
    switch (trail) {
      case PourTrail.none:
        return;
      case PourTrail.sparkle:
        _sparkles(canvas, at, from, to, phase, strength);
      case PourTrail.bubbles:
        _bubbles(canvas, at, from, to, phase, strength, water);
      case PourTrail.hearts:
        _hearts(canvas, at, from, to, phase, strength);
      case PourTrail.petals:
        _petals(canvas, at, from, to, phase, strength);
      case PourTrail.rainbow:
        _rainbow(canvas, at, from, to, phase, strength, width);
      case PourTrail.galaxy:
        _galaxy(canvas, at, from, to, phase, strength);
    }
  }

  // 각 입자: 물줄기 위 출발점 s에서 생겨 옆으로 흩어지며 사라짐
  static Iterable<(Offset, double, int)> _particles(
    Offset Function(double) at,
    double from,
    double to,
    double phase,
    int count,
    double spread,
    double rate,
  ) sync* {
    for (int i = 0; i < count; i++) {
      final seed = i * 0.6180339;
      final life = ((phase * rate + seed) % 1.0); // 0 생김 → 1 사라짐
      final s = from + (to - from) * (((i + 0.5) / count + 0.08 * math.sin(seed * 9)) % 1.0);
      final base = at(s);
      final side = (i.isEven ? 1 : -1) * (0.4 + (seed * 3.7) % 0.6);
      final pos = base + Offset(side * spread * life, -6 * life + 10 * life * life);
      yield (pos, life, i);
    }
  }

  static void _sparkles(Canvas canvas, Offset Function(double) at, double from, double to, double phase, double k) {
    const colors = [Color(0xFFFFFFFF), Color(0xFFFDE68A), Color(0xFFBAE6FD)];
    for (final (p, life, i) in _particles(at, from, to, phase, 14, 16, 1.4)) {
      final a = (math.sin(life * math.pi)) * k;
      final r = 1.6 + 1.8 * math.sin(life * math.pi);
      _star4(canvas, p, r * 1.6, colors[i % 3].withValues(alpha: a));
    }
  }

  static void _bubbles(
      Canvas canvas, Offset Function(double) at, double from, double to, double phase, double k, Color water) {
    for (final (p, life, i) in _particles(at, from, to, phase, 10, 18, 0.9)) {
      final a = math.sin(life * math.pi) * k;
      final r = 2.2 + (i % 3) * 1.1 + life * 1.5;
      final q = p.translate(0, -10 * life);
      canvas.drawCircle(
        q,
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.35, -0.35),
            colors: [
              Colors.white.withValues(alpha: 0.05 * a),
              Color.lerp(water, Colors.white, 0.6)!.withValues(alpha: 0.35 * a),
              const Color(0xFFF0ABFC).withValues(alpha: 0.6 * a),
            ],
            stops: const [0, 0.7, 1],
          ).createShader(Rect.fromCircle(center: q, radius: r)),
      );
      canvas.drawCircle(
          q.translate(-r * 0.35, -r * 0.35), r * 0.28, Paint()..color = Colors.white.withValues(alpha: 0.8 * a));
    }
  }

  static void _hearts(Canvas canvas, Offset Function(double) at, double from, double to, double phase, double k) {
    const colors = [Color(0xFFFF4D8D), Color(0xFFFF8FB8), Color(0xFFE11D48)];
    for (final (p, life, i) in _particles(at, from, to, phase, 9, 20, 0.8)) {
      final a = math.sin(life * math.pi) * k;
      final s = 3.0 + 2.2 * math.sin(life * math.pi);
      final q = p.translate(math.sin(life * 6 + i) * 3, -14 * life);
      final path = Path()
        ..moveTo(q.dx, q.dy + s)
        ..cubicTo(q.dx - s * 1.6, q.dy - s * 0.1, q.dx - s * 0.9, q.dy - s * 1.5, q.dx, q.dy - s * 0.6)
        ..cubicTo(q.dx + s * 0.9, q.dy - s * 1.5, q.dx + s * 1.6, q.dy - s * 0.1, q.dx, q.dy + s)
        ..close();
      canvas.drawPath(path, Paint()..color = colors[i % 3].withValues(alpha: a));
      canvas.drawCircle(
          q.translate(-s * 0.55, -s * 0.55), s * 0.25, Paint()..color = Colors.white.withValues(alpha: 0.7 * a));
    }
  }

  static void _petals(Canvas canvas, Offset Function(double) at, double from, double to, double phase, double k) {
    const colors = [Color(0xFFFBCFE8), Color(0xFFF9A8D4), Color(0xFFFFE4F1)];
    for (final (p, life, i) in _particles(at, from, to, phase, 11, 26, 0.6)) {
      final a = math.sin(life * math.pi) * k;
      final q = p.translate(math.sin(life * 5 + i) * 6, 8 * life);
      canvas.save();
      canvas.translate(q.dx, q.dy);
      canvas.rotate(life * 5 + i);
      final petal = Path()
        ..moveTo(0, -4.5)
        ..quadraticBezierTo(3.6, -1.5, 0, 4.5)
        ..quadraticBezierTo(-3.6, -1.5, 0, -4.5)
        ..close();
      canvas.drawPath(petal, Paint()..color = colors[i % 3].withValues(alpha: a));
      canvas.drawLine(
          const Offset(0, -3),
          const Offset(0, 3),
          Paint()
            ..color = const Color(0xFFDB2777).withValues(alpha: 0.35 * a)
            ..strokeWidth = 0.6);
      canvas.restore();
    }
  }

  static void _rainbow(
      Canvas canvas, Offset Function(double) at, double from, double to, double phase, double k, double width) {
    // 물줄기 양옆에 얇은 무지개 띠가 흐름
    const colors = [
      Color(0xFFF87171),
      Color(0xFFFBBF24),
      Color(0xFFFDE047),
      Color(0xFF4ADE80),
      Color(0xFF60A5FA),
      Color(0xFFA78BFA),
    ];
    const steps = 22;
    for (int side = -1; side <= 1; side += 2) {
      for (int c = 0; c < colors.length; c++) {
        final path = Path();
        for (int j = 0; j <= steps; j++) {
          final t = from + (to - from) * j / steps;
          final p = at(t);
          final q = at(math.min(1.0, t + 0.01));
          var d = q - p;
          if (d.distance < 1e-6) d = const Offset(0, 1);
          final n = Offset(-d.dy, d.dx) / d.distance;
          final off = width * 0.5 + 1.2 + c * 1.3;
          final wave = math.sin(t * 14 - phase * 10 + c * 0.4) * 0.8;
          final pt = p + n * (side * (off + wave));
          j == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
        }
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3
            ..strokeCap = StrokeCap.round
            ..color = colors[side < 0 ? c : colors.length - 1 - c].withValues(alpha: 0.55 * k),
        );
      }
    }
    // 물줄기 위로 흐르는 무지개 반짝임
    for (final (p, life, i) in _particles(at, from, to, phase, 8, 10, 1.2)) {
      _star4(canvas, p, 2.6 * math.sin(life * math.pi) + 0.8,
          colors[i % 6].withValues(alpha: math.sin(life * math.pi) * k));
    }
  }

  static void _galaxy(Canvas canvas, Offset Function(double) at, double from, double to, double phase, double k) {
    // 보랏빛 성운 띠와 반짝이는 별가루
    const steps = 16;
    for (int j = 0; j <= steps; j++) {
      final t = from + (to - from) * j / steps;
      final p = at(t);
      final hue = (j / steps + phase * 0.2) % 1.0;
      canvas.drawCircle(
        p,
        9,
        Paint()
          ..color = Color.lerp(const Color(0xFF7C3AED), const Color(0xFF22D3EE), hue)!.withValues(alpha: 0.16 * k)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
    }
    const colors = [Color(0xFFFFFFFF), Color(0xFFC4B5FD), Color(0xFF67E8F9), Color(0xFFFDE68A)];
    for (final (p, life, i) in _particles(at, from, to, phase, 18, 22, 1.1)) {
      final a = math.sin(life * math.pi) * k;
      if (i % 4 == 0) {
        _star5(canvas, p, 2.6 + 1.6 * a, colors[i % 4].withValues(alpha: a));
      } else {
        canvas.drawCircle(p, 1.0 + 0.8 * a, Paint()..color = colors[i % 4].withValues(alpha: a));
      }
    }
  }

  static void _star4(Canvas canvas, Offset c, double r, Color color) {
    final p = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  static void _star5(Canvas canvas, Offset c, double r, Color color) {
    final p = Path();
    for (int k = 0; k < 10; k++) {
      final rr = k.isEven ? r : r * 0.45;
      final a = -math.pi / 2 + k * math.pi / 5;
      final q = c + Offset.fromDirection(a, rr);
      k == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
    }
    p.close();
    canvas.drawPath(p, Paint()..color = color);
  }
}

/// 상점 미리보기: 위에서 아래로 떨어지는 물줄기와 효과
class TrailPreviewPainter extends CustomPainter {
  final PourTrail trail;
  final double t; // 0..1 반복
  final int color;
  TrailPreviewPainter(this.trail, this.t, {this.color = 0xFF38BDF8});

  @override
  void paint(Canvas canvas, Size size) {
    final from = Offset(size.width * 0.28, size.height * 0.12);
    final end = Offset(size.width * 0.58, size.height * 0.86);
    final ctrl = Offset(from.dx + (end.dx - from.dx) * 0.55, from.dy + 4);
    Offset at(double u) {
      final a = Offset.lerp(from, ctrl, u)!;
      final b = Offset.lerp(ctrl, end, u)!;
      return Offset.lerp(a, b, u)!;
    }

    final phase = t * 6;
    final water = Color(color);
    // 물줄기
    final path = Path();
    const steps = 24;
    final left = <Offset>[], right = <Offset>[];
    for (int k = 0; k <= steps; k++) {
      final u = k / steps;
      final p = at(u);
      final q = at(math.min(1.0, u + 0.01));
      var d = q - p;
      if (d.distance < 1e-6) d = const Offset(0, 1);
      final n = Offset(-d.dy, d.dx) / d.distance;
      final w = 3.4 * (1.05 - 0.35 * u);
      final sway = math.sin(u * 16 - phase * 3) * 0.4;
      left.add(p + n * (w + sway));
      right.add(p - n * (w - sway));
    }
    path.moveTo(left.first.dx, left.first.dy);
    for (final p in left.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    for (final p in right.reversed) {
      path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = water);
    // 받는 물 웅덩이
    canvas.drawOval(
      Rect.fromCenter(center: end.translate(0, 3), width: 40, height: 9),
      Paint()..color = water.withValues(alpha: 0.6),
    );
    PourTrailPainter.paint(canvas, trail, at, 0, 1, phase, water, width: 7);
  }

  @override
  bool shouldRepaint(covariant TrailPreviewPainter old) => true;
}
