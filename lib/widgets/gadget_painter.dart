import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../models/cosmetics.dart';
import 'bottle_painter.dart';

/// 8차 병 장치 상태 (그림용 묶음)
class GadgetLook {
  final int curtainColor; // 커튼 꼬리표 색 (-1이면 커튼 없음)
  final int rock; // 바위 (0이면 없음)
  final int chain; // 사슬이 풀릴 때까지 남은 이동 수 (0이면 없음)
  final int only; // 색 전용 (-1이면 없음)
  final bool capped; // 파이프 병 뚜껑
  final bool funnel; // 깔때기 병

  const GadgetLook({
    this.curtainColor = -1,
    this.rock = 0,
    this.chain = 0,
    this.only = -1,
    this.capped = false,
    this.funnel = false,
  });

  bool get isEmpty => curtainColor < 0 && rock == 0 && chain == 0 && only < 0 && !capped && !funnel;
}

/// 커튼·바위·사슬·색 전용 표시·파이프 뚜껑·깔때기. [fade] 0 = 그대로, 1 = 다 사라짐
/// (커튼은 위로 걷히고, 바위는 흩어지고, 사슬은 커지며 사라짐)
class GadgetPainter extends CustomPainter {
  final BottleSkin skin;
  final GadgetLook look;
  final double fade;
  final double clock; // 초 단위 시계 (흔들림, 반짝임)

  GadgetPainter({required this.skin, required this.look, this.fade = 0, this.clock = 0});

  static const _w = BottleGeom.width;
  static const _h = BottleGeom.height;

  @override
  void paint(Canvas canvas, Size size) {
    if (fade >= 1) return;
    final a = (1 - fade).clamp(0.0, 1.0);
    if (look.only >= 0) _only(canvas, a);
    if (look.rock > 0) _rock(canvas, a);
    if (look.chain > 0) _chain(canvas, a);
    if (look.curtainColor >= 0) _curtain(canvas, a);
    if (look.capped) _cap(canvas, a);
    if (look.funnel) _funnel(canvas, a);
  }

  // ───── 커튼: 짙은 청록 벨벳, 금색 봉, 가운데 꼬리표(열쇠 색 물방울) ─────
  void _curtain(Canvas canvas, double a) {
    canvas.save();
    // 걷힐 때 위로 말려 올라감
    final lift = Curves.easeIn.transform(fade);
    canvas.translate(_w / 2, -4);
    canvas.scale(1, 1 - 0.85 * lift);
    canvas.translate(-_w / 2, 4);
    const left = -4.0, right = _w + 4, top = -2.0, bottom = _h + 3;
    final sway = math.sin(clock * 1.6) * 1.2;
    final cloth = Path()..moveTo(left, top);
    cloth.lineTo(right, top);
    cloth.lineTo(right + sway, bottom - 4);
    // 물결 모양 밑단
    for (double x = right; x >= left; x -= 2) {
      final y = bottom - 4 + 4 * math.sin((x - left) / (right - left) * math.pi * 5);
      cloth.lineTo(x + sway, y);
    }
    cloth.close();
    final r = cloth.getBounds();
    canvas.drawShadow(cloth, Colors.black, 4, false);
    canvas.drawPath(
      cloth,
      Paint()
        ..shader = LinearGradient(colors: [
          const Color(0xFF0B4F4A).withValues(alpha: a),
          const Color(0xFF14857A).withValues(alpha: a),
          const Color(0xFF0E6B63).withValues(alpha: a),
          const Color(0xFF0A3F3B).withValues(alpha: a),
        ], stops: const [
          0,
          0.35,
          0.65,
          1
        ]).createShader(r),
    );
    // 세로 주름
    canvas.save();
    canvas.clipPath(cloth);
    for (int k = 0; k < 5; k++) {
      final x = left + (k + 0.5) * (right - left) / 5;
      final fold = Rect.fromLTWH(x - 3, top, 6, bottom - top);
      canvas.drawRect(
        fold,
        Paint()
          ..shader = LinearGradient(colors: [
            Colors.black.withValues(alpha: 0.0),
            Colors.black.withValues(alpha: 0.22 * a),
            Colors.white.withValues(alpha: 0.10 * a),
            Colors.black.withValues(alpha: 0.0),
          ]).createShader(fold),
      );
    }
    canvas.restore();
    // 금색 봉
    final rod =
        RRect.fromRectAndRadius(Rect.fromLTWH(left - 3, top - 5, right - left + 6, 7), const Radius.circular(3.5));
    canvas.drawRRect(
      rod,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFFFFE082).withValues(alpha: a),
            const Color(0xFFC79100).withValues(alpha: a),
          ],
        ).createShader(rod.outerRect),
    );
    canvas.restore();
    if (fade > 0.3) return;
    // 꼬리표: 끈 + 둥근 카드 + 열쇠 색 물방울
    final tagC = Offset(_w / 2 + sway * 0.5, 78);
    final string = Paint()
      ..color = const Color(0xFFFDE68A).withValues(alpha: a)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    canvas.drawLine(const Offset(_w / 2 - 8, 2), tagC.translate(-4, -16), string);
    canvas.drawLine(const Offset(_w / 2 + 8, 2), tagC.translate(4, -16), string);
    final card =
        RRect.fromRectAndRadius(Rect.fromCenter(center: tagC, width: 30, height: 36), const Radius.circular(8));
    canvas.drawRRect(card, Paint()..color = const Color(0xFFFFFBEB).withValues(alpha: a));
    canvas.drawRRect(
        card,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = const Color(0xFFD4A017).withValues(alpha: a));
    canvas.drawCircle(tagC.translate(0, -12), 2.2, Paint()..color = const Color(0xFFD4A017).withValues(alpha: a));
    _drop(canvas, tagC.translate(0, 3), 9, waterColor(look.curtainColor), a);
  }

  // ───── 바위: 바닥을 감싼 돌무더기 ─────
  void _rock(Canvas canvas, double a) {
    final rnd = math.Random(7 + look.rock);
    const base = _h + 4;
    final stones = <(Offset, double, double)>[
      (const Offset(4, base - 12), 15, 0.2),
      (const Offset(_w - 5, base - 13), 16, -0.3),
      (const Offset(_w / 2 - 9, base - 8), 13, 0.5),
      (const Offset(_w / 2 + 10, base - 7), 12, -0.1),
      (const Offset(_w / 2, base - 20), 11, 0.9),
      (const Offset(-2, base - 26), 9, 0.1),
      (const Offset(_w + 2, base - 28), 9, -0.6),
    ];
    for (int k = 0; k < stones.length; k++) {
      final (c0, r, rot) = stones[k];
      // 부서질 때 바깥으로 튀어 나감
      final out = Offset((c0.dx - _w / 2) * 0.9, -20 + rnd.nextDouble() * 10) * fade;
      final c = c0 + out;
      final path = Path();
      const sides = 7;
      for (int j = 0; j < sides; j++) {
        final ang = rot + j * 2 * math.pi / sides;
        final rr = r * (0.78 + 0.3 * rnd.nextDouble());
        final p = c + Offset(math.cos(ang) * rr, math.sin(ang) * rr * 0.82);
        if (j == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      path.close();
      final bounds = path.getBounds();
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFFB8A994).withValues(alpha: a),
              const Color(0xFF7A6A58).withValues(alpha: a),
              const Color(0xFF4A3F35).withValues(alpha: a),
            ],
          ).createShader(bounds),
      );
      canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.1
            ..color = const Color(0xFF2E2620).withValues(alpha: 0.7 * a));
      // 윗면 빛
      canvas.drawLine(
          c.translate(-r * 0.45, -r * 0.35),
          c.translate(r * 0.15, -r * 0.55),
          Paint()
            ..strokeWidth = 1.6
            ..strokeCap = StrokeCap.round
            ..color = Colors.white.withValues(alpha: 0.35 * a));
    }
    if (look.rock > 1) _badge(canvas, const Offset(_w / 2, _h - 34), '${look.rock}', const Color(0xFF6B5B4B), a);
  }

  // ───── 사슬: 가로로 두 번 감은 사슬 + 남은 이동 수 배지 ─────
  void _chain(Canvas canvas, double a) {
    final s = 1 + 0.3 * fade;
    canvas.save();
    canvas.translate(_w / 2, _h / 2);
    canvas.scale(s, s);
    canvas.translate(-_w / 2, -_h / 2);
    for (final y in [62.0, 128.0]) {
      for (double x = -6; x <= _w + 6; x += 9) {
        final even = ((x + 6) ~/ 9).isEven;
        final link = RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(x, y + (even ? 0 : 1)), width: 12, height: even ? 8 : 4),
            const Radius.circular(4));
        canvas.drawRRect(link, Paint()..color = const Color(0xFF94A3B8).withValues(alpha: a));
        canvas.drawRRect(
            link,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5
              ..color = const Color(0xFF334155).withValues(alpha: a));
      }
    }
    canvas.restore();
    _badge(canvas, const Offset(_w / 2, 95), '${look.chain}', const Color(0xFF334155), a,
        ring: const Color(0xFFCBD5E1));
  }

  // ───── 색 전용: 목에 두른 색 띠 + 어깨의 물방울 표시 ─────
  void _only(Canvas canvas, double a) {
    final color = waterColor(look.only);
    final rim = BottleRenderer.rimWidth(skin);
    final band = RRect.fromRectAndRadius(
        Rect.fromCenter(center: const Offset(_w / 2, BottleGeom.rimH + 3), width: rim + 4, height: 6),
        const Radius.circular(3));
    canvas.drawRRect(band, Paint()..color = color.withValues(alpha: a));
    canvas.drawRRect(
        band,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Colors.white.withValues(alpha: 0.9 * a));
    final c = Offset(_w / 2 + rim / 2 + 7, BottleGeom.rimH - 6);
    canvas.drawCircle(c, 10, Paint()..color = Colors.white.withValues(alpha: 0.95 * a));
    _drop(canvas, c.translate(0, 1), 7, color, a);
  }

  // ───── 파이프 병 뚜껑: 은색 마개 + 파이프가 들어가는 꼭지 ─────
  void _cap(Canvas canvas, double a) {
    final rim = BottleRenderer.rimWidth(skin);
    final cap = RRect.fromRectAndRadius(Rect.fromLTWH(_w / 2 - rim / 2 - 3, -4, rim + 6, 12), const Radius.circular(4));
    canvas.drawRRect(cap, _metal(cap.outerRect, a));
    canvas.drawRRect(
        cap,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = const Color(0xFF334155).withValues(alpha: a));
    final stub = Rect.fromCenter(center: const Offset(_w / 2, -9), width: 10, height: 10);
    canvas.drawRect(stub, _metal(stub, a));
  }

  // ───── 깔때기: 입구 위의 넓은 깔때기 ─────
  void _funnel(Canvas canvas, double a) {
    final rim = BottleRenderer.rimWidth(skin);
    final bottomHalf = math.max(7.0, rim / 2 - 3);
    final path = Path()
      ..moveTo(_w / 2 - 26, -22)
      ..lineTo(_w / 2 + 26, -22)
      ..lineTo(_w / 2 + bottomHalf, 2)
      ..lineTo(_w / 2 - bottomHalf, 2)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(colors: [
          const Color(0xFFE0F2FE).withValues(alpha: 0.55 * a),
          const Color(0xFF7DD3FC).withValues(alpha: 0.35 * a),
          const Color(0xFFE0F2FE).withValues(alpha: 0.6 * a),
        ]).createShader(path.getBounds()),
    );
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xFFE2E8F0).withValues(alpha: a));
    final lip = RRect.fromRectAndRadius(Rect.fromLTWH(_w / 2 - 28, -26, 56, 6), const Radius.circular(3));
    canvas.drawRRect(lip, _metal(lip.outerRect, a));
  }

  Paint _metal(Rect r, double a) => Paint()
    ..shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        const Color(0xFFF1F5F9).withValues(alpha: a),
        const Color(0xFF94A3B8).withValues(alpha: a),
        const Color(0xFF64748B).withValues(alpha: a),
      ],
    ).createShader(r);

  void _drop(Canvas canvas, Offset c, double r, Color color, double a) {
    final path = Path()
      ..moveTo(c.dx, c.dy - r * 1.25)
      ..quadraticBezierTo(c.dx + r * 1.05, c.dy - r * 0.1, c.dx + r * 0.8, c.dy + r * 0.45)
      ..arcToPoint(Offset(c.dx - r * 0.8, c.dy + r * 0.45), radius: Radius.circular(r * 0.85))
      ..quadraticBezierTo(c.dx - r * 1.05, c.dy - r * 0.1, c.dx, c.dy - r * 1.25)
      ..close();
    canvas.drawPath(path, Paint()..color = color.withValues(alpha: a));
    canvas.drawCircle(c.translate(-r * 0.3, 0), r * 0.18, Paint()..color = Colors.white.withValues(alpha: 0.8 * a));
  }

  void _badge(Canvas canvas, Offset c, String text, Color bg, double a, {Color ring = Colors.white}) {
    canvas.drawCircle(c, 14, Paint()..color = bg.withValues(alpha: 0.95 * a));
    canvas.drawCircle(
        c,
        14,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = ring.withValues(alpha: a));
    final tp = TextPainter(
      text: TextSpan(
          text: text,
          style: TextStyle(color: Colors.white.withValues(alpha: a), fontSize: 15, fontWeight: FontWeight.w900)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant GadgetPainter old) =>
      old.look.curtainColor != look.curtainColor ||
      old.look.rock != look.rock ||
      old.look.chain != look.chain ||
      old.look.only != look.only ||
      old.look.capped != look.capped ||
      old.look.funnel != look.funnel ||
      old.fade != fade ||
      old.clock != clock ||
      old.skin != skin;
}

/// 파이프: 깔때기 병에서 막힌 병들로 이어지는 유리관. 물이 흐를 때는 그 색으로 차오름
class PipePainter extends CustomPainter {
  /// (깔때기/앞 병 꼭대기, 다음 병 꼭대기, 흐르는 정도 0..1, 물 색)
  final List<(Offset, Offset, double, int)> pipes;
  final double clock;
  PipePainter(this.pipes, this.clock);

  @override
  void paint(Canvas canvas, Size size) {
    for (int k = 0; k < pipes.length; k++) {
      final (a, b, flow, color) = pipes[k];
      final y = math.min(a.dy, b.dy) - 40 - k * 6;
      final path = Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(a.dx, y + 12)
        ..quadraticBezierTo(a.dx, y, a.dx + (b.dx > a.dx ? 12 : -12), y)
        ..lineTo(b.dx + (b.dx > a.dx ? -12 : 12), y)
        ..quadraticBezierTo(b.dx, y, b.dx, y + 12)
        ..lineTo(b.dx, b.dy);
      // 유리관 (두꺼운 반투명 + 테두리)
      canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 12
            ..strokeCap = StrokeCap.round
            ..color = const Color(0xFF1E293B).withValues(alpha: 0.55));
      canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 9
            ..strokeCap = StrokeCap.round
            ..color = const Color(0xFFBAE6FD).withValues(alpha: 0.22));
      if (flow > 0) {
        // 흐르는 물: 경로를 따라 앞부분까지 색이 차고, 물결 점이 움직임
        final metric = path.computeMetrics().first;
        final len = metric.length * flow.clamp(0.0, 1.0);
        final water = metric.extractPath(0, len);
        canvas.drawPath(
            water,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 7
              ..strokeCap = StrokeCap.round
              ..color = waterColor(color));
        for (double d = (clock * 60) % 14; d < len; d += 14) {
          final t = metric.getTangentForOffset(d);
          if (t != null) canvas.drawCircle(t.position, 1.6, Paint()..color = Colors.white.withValues(alpha: 0.7));
        }
      }
      // 반사광
      canvas.drawPath(
          path.shift(const Offset(-2, -2)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = Colors.white.withValues(alpha: 0.35));
    }
  }

  @override
  bool shouldRepaint(covariant PipePainter old) => true;
}
