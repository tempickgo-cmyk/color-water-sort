import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../models/gems.dart';
import 'bottle_painter.dart';
import 'gem_art.dart';

/// 8차 가운데 큰 목표 병: 완성된 색이 차례로 모여 차오르고, 안에 띄운 '퐁이'가 수면을 따라 떠오름.
/// [shape] 0 = 하트, 1 = 별, 2 = 보스의 왕관 물병. [colors] 는 들어온 순서대로의 색, [level] 은 지금 수면 (0..1, 애니메이션 포함).
/// 보스 물병은 [emblem] (0 바다 물결, 1 숲 잎사귀, 2 사막 해, 3 눈 결정, 4 우주 행성)과 [accent] 색으로 지역마다 달라짐.
class GoalVesselPainter extends CustomPainter {
  final int shape;
  final List<int> colors;
  final int slots;
  final double level;
  final double clock;
  final int emblem;
  final Color accent;

  /// 12차: 병 속에 든 이 판의 보석 (꺼낸 뒤에는 null)
  final StageGem? gem;

  /// 보석이 놓인 높이 (병 그림 기준)
  static const double gemY = 136;

  GoalVesselPainter(
      {required this.shape,
      required this.colors,
      required this.slots,
      required this.level,
      this.clock = 0,
      this.emblem = 0,
      this.gem,
      this.accent = const Color(0xFFFBBF24)});

  bool get boss => shape == 2;

  static const Size size = Size(210, 196);

  Path _body(Size s, double inset) {
    final cx = s.width / 2;
    final top = 34.0 + inset;
    final bottom = s.height - 6 - inset;
    final half = s.width / 2 - 8 - inset;
    if (shape == 2) {
      // 보스 물병: 어깨가 넓고 바닥이 납작한 큰 둥근 병
      final w = half * 2;
      final h = bottom - top;
      return Path()
        ..moveTo(cx - 20 + inset * 0.3, top)
        ..cubicTo(cx - 24, top + h * 0.12, cx - w * 0.5, top + h * 0.12, cx - w * 0.5, top + h * 0.52)
        ..cubicTo(cx - w * 0.5, top + h * 0.84, cx - w * 0.36, bottom, cx - w * 0.2, bottom)
        ..lineTo(cx + w * 0.2, bottom)
        ..cubicTo(cx + w * 0.36, bottom, cx + w * 0.5, top + h * 0.84, cx + w * 0.5, top + h * 0.52)
        ..cubicTo(cx + w * 0.5, top + h * 0.12, cx + 24, top + h * 0.12, cx + 20 - inset * 0.3, top)
        ..close();
    }
    if (shape == 0) {
      // 하트
      final h = bottom - top;
      return Path()
        ..moveTo(cx, top + h * 0.18)
        ..cubicTo(cx - half * 0.15, top - h * 0.12, cx - half * 1.05, top - h * 0.02, cx - half, top + h * 0.34)
        ..cubicTo(cx - half * 0.95, top + h * 0.62, cx - half * 0.35, top + h * 0.82, cx, bottom)
        ..cubicTo(cx + half * 0.35, top + h * 0.82, cx + half * 0.95, top + h * 0.62, cx + half, top + h * 0.34)
        ..cubicTo(cx + half * 1.05, top - h * 0.02, cx + half * 0.15, top - h * 0.12, cx, top + h * 0.18)
        ..close();
    }
    // 둥근 별
    final c = Offset(cx, (top + bottom) / 2 + 6);
    final outer = (bottom - top) / 2 + 8;
    final inner = outer * 0.58;
    final path = Path();
    for (int k = 0; k < 10; k++) {
      final r = k.isEven ? outer : inner;
      final ang = -math.pi / 2 + k * math.pi / 5;
      final p = c + Offset(math.cos(ang) * r, math.sin(ang) * r);
      if (k == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        final prevAng = -math.pi / 2 + (k - 0.5) * math.pi / 5;
        final pr = (k.isEven ? inner : outer) * 0.98;
        final ctrl = c + Offset(math.cos(prevAng) * (pr + r) / 2, math.sin(prevAng) * (pr + r) / 2);
        path.quadraticBezierTo(ctrl.dx, ctrl.dy, p.dx, p.dy);
      }
    }
    path.close();
    return path;
  }

  @override
  void paint(Canvas canvas, Size s) {
    final outer = _body(s, 0);
    final inner = _body(s, 4);
    final b = inner.getBounds();
    // 뒤쪽 은은한 빛
    canvas.drawCircle(
        b.center,
        b.width * 0.62,
        Paint()
          ..shader = RadialGradient(colors: [
            (boss ? accent : const Color(0xFFA78BFA)).withValues(alpha: boss ? 0.45 : 0.33),
            (boss ? accent : const Color(0xFFA78BFA)).withValues(alpha: 0)
          ]).createShader(Rect.fromCircle(center: b.center, radius: b.width * 0.62)));
    // 목
    final neck = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(s.width / 2, 22), width: 36, height: 30), const Radius.circular(6));
    canvas.drawRRect(neck, Paint()..color = const Color(0x33BAE6FD));
    canvas.drawRRect(
        neck,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xCCE0F2FE));
    final rim = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(s.width / 2, 7), width: 46, height: 10), const Radius.circular(5));
    canvas.drawRRect(rim, Paint()..color = boss ? const Color(0xFFFCD34D) : const Color(0xFFE2E8F0));
    if (boss) _crown(canvas, Offset(s.width / 2, 2));
    // 유리 몸통
    canvas.drawPath(outer, Paint()..color = const Color(0x2293C5FD));
    // 물 (아래부터 색 띠)
    final lv = level.clamp(0.0, 1.0);
    final waterTop = b.bottom - b.height * lv;
    if (lv > 0 && colors.isNotEmpty) {
      canvas.save();
      canvas.clipPath(inner);
      final band = b.height / math.max(1, slots);
      for (int k = 0; k < colors.length; k++) {
        final y1 = b.bottom - band * k;
        final y0 = math.max(waterTop, y1 - band);
        if (y0 >= y1) continue;
        final col = waterColor(colors[k]);
        canvas.drawRect(
            Rect.fromLTRB(b.left - 2, y0 - 1, b.right + 2, y1 + 0.5),
            Paint()
              ..shader = LinearGradient(
                      colors: [Color.lerp(col, Colors.white, 0.18)!, col, Color.lerp(col, Colors.black, 0.18)!])
                  .createShader(Rect.fromLTRB(b.left, y0, b.right, y1)));
      }
      // 출렁이는 수면
      final wave = Path()..moveTo(b.left - 2, waterTop);
      for (double x = b.left - 2; x <= b.right + 2; x += 3) {
        wave.lineTo(x, waterTop + 2.2 * math.sin(x / 13 + clock * 3));
      }
      canvas.drawPath(
          wave,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2
            ..color = Colors.white.withValues(alpha: 0.55));
      canvas.restore();
    }
    // 유리 테두리와 반사광
    canvas.drawPath(
        outer,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xDDE0F2FE));
    if (boss) {
      // 금테 두 줄 + 지역 문양
      canvas.drawPath(
          outer,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = const Color(0xCCFCD34D));
      _emblem(canvas, Offset(b.center.dx, b.top + b.height * 0.62), lv);
    }
    canvas.save();
    canvas.clipPath(inner);
    canvas.drawOval(Rect.fromLTWH(b.left + b.width * 0.12, b.top + b.height * 0.12, b.width * 0.16, b.height * 0.32),
        Paint()..color = Colors.white.withValues(alpha: 0.28));
    canvas.restore();
    // 12차: 병 속 보석 (유리 안에서 은은하게 빛나며 살짝 흔들림)
    final g = gem;
    if (g != null) {
      canvas.save();
      canvas.clipPath(inner);
      final gc = Offset(s.width / 2 + 26, gemY + math.sin(clock * 1.7) * 1.5);
      GemArt.paint(canvas, gc, 15, g, t: clock, glow: 0.7 + 0.3 * math.sin(clock * 2.2));
      // 물에 잠긴 만큼 물빛이 살짝 덮임
      if (lv > 0 && waterTop < gc.dy + 16) {
        canvas.drawRect(Rect.fromLTRB(gc.dx - 22, math.max(waterTop, gc.dy - 22), gc.dx + 22, gc.dy + 22),
            Paint()..color = Colors.white.withValues(alpha: 0.06));
      }
      canvas.restore();
    }
    // 퐁이: 수면을 따라 떠오름 (물이 없으면 바닥에 앉아 있음)
    final bob = math.sin(clock * 2.4) * 2.5;
    final y = (lv > 0 ? waterTop : b.bottom - 10) + bob;
    final pc = Offset(b.center.dx + math.sin(clock * 1.1) * 8, y);
    _pongi(canvas, pc);
    if (boss) _crown(canvas, pc.translate(0, -38), scale: 0.42);
  }

  /// 보스 물병 마개 위의 작은 왕관 (보석은 지역 색)
  void _crown(Canvas canvas, Offset bottomCenter, {double scale = 1}) {
    canvas.save();
    canvas.translate(bottomCenter.dx, bottomCenter.dy);
    canvas.scale(scale);
    final path = Path()
      ..moveTo(-24, 0)
      ..lineTo(-27, -20)
      ..lineTo(-13, -9)
      ..lineTo(0, -25)
      ..lineTo(13, -9)
      ..lineTo(27, -20)
      ..lineTo(24, 0)
      ..close();
    canvas.drawPath(
        path,
        Paint()
          ..shader = const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFFFF3B0), Color(0xFFFBBF24), Color(0xFFB45309)])
              .createShader(const Rect.fromLTRB(-27, -25, 27, 0)));
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = const Color(0xFF92400E));
    for (final p in [const Offset(-27, -20), const Offset(0, -25), const Offset(27, -20)]) {
      canvas.drawCircle(p, 3.2, Paint()..color = const Color(0xFFFFF7D6));
    }
    canvas.drawCircle(const Offset(0, -6), 4.2, Paint()..color = accent);
    canvas.drawCircle(const Offset(-1.2, -7.2), 1.3, Paint()..color = Colors.white.withValues(alpha: 0.8));
    canvas.restore();
  }

  /// 보스 물병 유리에 새긴 지역 문양 (물이 차면 살짝 비침)
  void _emblem(Canvas canvas, Offset c, double lv) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.42 - 0.18 * lv);
    switch (emblem) {
      case 0: // 물결
        for (int k = 0; k < 3; k++) {
          final path = Path()..moveTo(c.dx - 26, c.dy - 10 + k * 10);
          for (double x = -26; x <= 26; x += 2) {
            path.lineTo(c.dx + x, c.dy - 10 + k * 10 + 3.5 * math.sin(x / 6.5));
          }
          canvas.drawPath(path, p);
        }
      case 1: // 잎사귀
        final leaf = Path()
          ..moveTo(c.dx, c.dy + 20)
          ..quadraticBezierTo(c.dx - 24, c.dy - 2, c.dx, c.dy - 22)
          ..quadraticBezierTo(c.dx + 24, c.dy - 2, c.dx, c.dy + 20);
        canvas.drawPath(leaf, p);
        canvas.drawLine(c.translate(0, 20), c.translate(0, -16), p);
        for (int k = 0; k < 3; k++) {
          canvas.drawLine(c.translate(0, 8 - k * 9.0), c.translate(-9, -1 - k * 9.0), p);
          canvas.drawLine(c.translate(0, 8 - k * 9.0), c.translate(9, -1 - k * 9.0), p);
        }
      case 2: // 해
        canvas.drawCircle(c, 10, p);
        for (int k = 0; k < 8; k++) {
          final a = k * math.pi / 4;
          canvas.drawLine(
              c + Offset(math.cos(a) * 15, math.sin(a) * 15), c + Offset(math.cos(a) * 22, math.sin(a) * 22), p);
        }
      case 3: // 눈 결정
        for (int k = 0; k < 6; k++) {
          final a = k * math.pi / 3;
          final tip = c + Offset(math.cos(a) * 20, math.sin(a) * 20);
          canvas.drawLine(c, tip, p);
          final mid = c + Offset(math.cos(a) * 12, math.sin(a) * 12);
          for (final d in [-0.7, 0.7]) {
            canvas.drawLine(mid, mid + Offset(math.cos(a + d) * 6, math.sin(a + d) * 6), p);
          }
        }
      default: // 고리 행성
        canvas.drawCircle(c, 11, p);
        canvas.drawOval(Rect.fromCenter(center: c, width: 50, height: 14), p);
    }
  }

  /// 퐁이: 동그란 민트색 물방울 친구, 머리에 새싹, 산호색 튜브를 끼고 떠 있음
  static void _pongi(Canvas canvas, Offset c) {
    // 튜브
    final ring = Rect.fromCenter(center: c.translate(0, 2), width: 44, height: 14);
    canvas.drawOval(ring, Paint()..color = const Color(0xFFFF7A6B));
    for (final ang in [0.6, 2.2, 3.8, 5.3]) {
      final p = ring.center + Offset(math.cos(ang) * 20, math.sin(ang) * 5.5);
      canvas.drawCircle(p, 3, Paint()..color = Colors.white);
    }
    canvas.drawOval(
        Rect.fromCenter(center: c.translate(0, 0.5), width: 24, height: 6), Paint()..color = const Color(0xFFB83B30));
    // 몸
    final body = c.translate(0, -12);
    canvas.drawCircle(
        body,
        14,
        Paint()
          ..shader = const RadialGradient(
              center: Alignment(-0.4, -0.5),
              colors: [Color(0xFFD1FAE5), Color(0xFF34D399), Color(0xFF059669)],
              stops: [0, 0.6, 1]).createShader(Rect.fromCircle(center: body, radius: 14)));
    // 튜브 앞쪽 (몸 앞으로 지나감)
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(ring.left - 2, c.dy + 1, ring.right + 2, ring.bottom + 2));
    canvas.drawOval(ring, Paint()..color = const Color(0xFFFF7A6B));
    canvas.restore();
    // 새싹
    final stem = body.translate(0, -14);
    canvas.drawLine(
        stem,
        stem.translate(0, -5),
        Paint()
          ..color = const Color(0xFF15803D)
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round);
    for (final s in [-1.0, 1.0]) {
      final leaf = Path()
        ..moveTo(stem.dx, stem.dy - 5)
        ..quadraticBezierTo(stem.dx + s * 9, stem.dy - 13, stem.dx + s * 10, stem.dy - 5)
        ..quadraticBezierTo(stem.dx + s * 4, stem.dy - 3, stem.dx, stem.dy - 5);
      canvas.drawPath(leaf, Paint()..color = const Color(0xFF4ADE80));
    }
    // 얼굴
    for (final s in [-1.0, 1.0]) {
      canvas.drawCircle(body.translate(s * 5, -2), 2.3, Paint()..color = const Color(0xFF1F2937));
      canvas.drawCircle(body.translate(s * 5 - 0.7, -2.8), 0.8, Paint()..color = Colors.white);
      canvas.drawCircle(body.translate(s * 8.5, 3), 2.4, Paint()..color = const Color(0x99FB7185));
    }
    canvas.drawArc(
        Rect.fromCenter(center: body.translate(0, 2.5), width: 7, height: 5),
        0.2,
        math.pi - 0.4,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF1F2937));
  }

  @override
  bool shouldRepaint(covariant GoalVesselPainter old) => true;
}
