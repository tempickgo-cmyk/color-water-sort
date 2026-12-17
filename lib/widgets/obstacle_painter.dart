import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../models/cosmetics.dart';
import 'bottle_painter.dart';

/// 얼음 병·자물쇠 병 덮개. [fade] 0 = 그대로, 1 = 다 사라짐 (풀릴 때 커지며 흩어짐)
class ObstaclePainter extends CustomPainter {
  final BottleSkin skin;
  final int frozen; // 남은 얼음 겹 (0이면 얼음 없음)
  final int lockColor; // 자물쇠 색 (-1이면 없음)
  final double fade;
  final double shimmer; // 0..1 반짝임 시계

  ObstaclePainter({
    required this.skin,
    required this.frozen,
    required this.lockColor,
    this.fade = 0,
    this.shimmer = 0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (fade >= 1) return;
    final alpha = (1 - fade).clamp(0.0, 1.0);
    canvas.save();
    final c = BottleGeom.center;
    final scale = 1 + 0.25 * fade;
    canvas.translate(c.dx, c.dy);
    canvas.scale(scale, scale);
    canvas.translate(-c.dx, -c.dy);
    if (frozen > 0) _ice(canvas, alpha);
    if (lockColor >= 0) _lock(canvas, alpha);
    canvas.restore();
  }

  void _ice(Canvas canvas, double a) {
    final outer = BottleRenderer.outerPath(skin);
    final b = outer.getBounds();
    canvas.save();
    canvas.clipPath(outer);
    // 서리 낀 얼음 (위는 하얗고 아래는 푸른빛)
    canvas.drawRect(
      b,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFFF0F9FF).withValues(alpha: 0.78 * a),
            const Color(0xFFBAE6FD).withValues(alpha: 0.62 * a),
            const Color(0xFF7DD3FC).withValues(alpha: 0.70 * a),
          ],
        ).createShader(b),
    );
    // 금 간 무늬
    final crack = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.white.withValues(alpha: 0.85 * a);
    final rnd = math.Random(skin.index * 7 + 3);
    for (int k = 0; k < 5; k++) {
      final path = Path();
      var p = Offset(b.left + rnd.nextDouble() * b.width, b.top + 20 + rnd.nextDouble() * (b.height - 40));
      path.moveTo(p.dx, p.dy);
      for (int j = 0; j < 4; j++) {
        p = p + Offset((rnd.nextDouble() - 0.5) * 22, (rnd.nextDouble() - 0.3) * 20);
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, crack);
    }
    // 지나가는 반짝임
    final sx = b.left - 30 + (b.width + 60) * shimmer;
    canvas.drawRect(
      Rect.fromLTWH(sx - 10, b.top, 20, b.height),
      Paint()
        ..shader = LinearGradient(colors: [
          Colors.white.withValues(alpha: 0),
          Colors.white.withValues(alpha: 0.45 * a),
          Colors.white.withValues(alpha: 0),
        ]).createShader(Rect.fromLTWH(sx - 10, b.top, 20, b.height)),
    );
    canvas.restore();
    // 테두리 서리
    canvas.drawPath(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = Colors.white.withValues(alpha: 0.9 * a),
    );
    // 가운데 눈송이 배지 (+ 남은 겹 수)
    final center = Offset(b.center.dx, b.top + b.height * 0.5);
    canvas.drawCircle(center, 17, Paint()..color = const Color(0xFF0EA5E9).withValues(alpha: 0.88 * a));
    canvas.drawCircle(
        center,
        17,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.white.withValues(alpha: a));
    final flake = Paint()
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: a);
    for (int k = 0; k < 3; k++) {
      final ang = k * math.pi / 3;
      final d = Offset(math.cos(ang), math.sin(ang)) * 10;
      canvas.drawLine(center - d, center + d, flake);
      for (final sgn in [-1.0, 1.0]) {
        final tip = center + d * sgn * 0.62;
        final side = Offset(math.cos(ang + math.pi / 2), math.sin(ang + math.pi / 2)) * 3;
        canvas.drawLine(tip, tip + d * sgn * 0.25 + side, flake);
        canvas.drawLine(tip, tip + d * sgn * 0.25 - side, flake);
      }
    }
    if (frozen > 1) {
      final tp = TextPainter(
        text: TextSpan(
            text: '×$frozen',
            style: TextStyle(color: Colors.white.withValues(alpha: a), fontSize: 13, fontWeight: FontWeight.w900)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy + 19));
    }
  }

  void _lock(Canvas canvas, double a) {
    final outer = BottleRenderer.outerPath(skin);
    final b = outer.getBounds();
    final key = waterColor(lockColor);
    // 병을 감싼 쇠사슬 두 줄 (X자)
    canvas.save();
    canvas.clipRect(b.inflate(6));
    for (final dir in [1.0, -1.0]) {
      final from = Offset(dir > 0 ? b.left - 4 : b.right + 4, b.top + b.height * 0.28);
      final to = Offset(dir > 0 ? b.right + 4 : b.left - 4, b.top + b.height * 0.78);
      final len = (to - from).distance;
      final unit = (to - from) / len;
      final ang = math.atan2(unit.dy, unit.dx);
      const step = 10.0;
      for (double t = 0; t < len; t += step) {
        final p = from + unit * t;
        canvas.save();
        canvas.translate(p.dx, p.dy);
        canvas.rotate(ang);
        final link = RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: 13, height: (t ~/ step).isEven ? 7 : 3.5),
            const Radius.circular(4));
        canvas.drawRRect(link, Paint()..color = const Color(0xFF475569).withValues(alpha: a));
        canvas.drawRRect(
            link,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.6
              ..color = const Color(0xFFCBD5E1).withValues(alpha: a));
        canvas.restore();
      }
    }
    canvas.restore();
    // 자물쇠 (열쇠 색)
    final c = Offset(b.center.dx, b.top + b.height * 0.53);
    final shackle = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = const Color(0xFFE2E8F0).withValues(alpha: a);
    canvas.drawArc(
        Rect.fromCenter(center: c.translate(0, -10), width: 18, height: 20), math.pi, math.pi, false, shackle);
    canvas.drawLine(c.translate(-9, -10), c.translate(-9, -3), shackle);
    canvas.drawLine(c.translate(9, -10), c.translate(9, -3), shackle);
    final body = RRect.fromRectAndRadius(
        Rect.fromCenter(center: c.translate(0, 6), width: 30, height: 24), const Radius.circular(6));
    canvas.drawRRect(
        body,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(key, Colors.white, 0.35)!.withValues(alpha: a),
              Color.lerp(key, Colors.black, 0.25)!.withValues(alpha: a)
            ],
          ).createShader(body.outerRect));
    canvas.drawRRect(
        body,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.white.withValues(alpha: 0.9 * a));
    // 열쇠 구멍
    final hole = Paint()..color = const Color(0xFF0F172A).withValues(alpha: 0.85 * a);
    canvas.drawCircle(c.translate(0, 3), 3.4, hole);
    canvas.drawRect(Rect.fromCenter(center: c.translate(0, 9), width: 2.6, height: 8), hole);
  }

  @override
  bool shouldRepaint(covariant ObstaclePainter old) =>
      old.frozen != frozen ||
      old.lockColor != lockColor ||
      old.fade != fade ||
      old.shimmer != shimmer ||
      old.skin != skin;
}
