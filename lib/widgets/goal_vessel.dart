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

  /// 13차: 병 안 바닥에서 퐁이가 앉을 높이 (별 모양은 가운데가 오목해서 바닥이 더 높음)
  static double _floorY(Path inner, Rect b) {
    final cx = b.center.dx;
    for (double y = b.bottom - 2; y > b.top; y -= 2) {
      if (inner.contains(Offset(cx, y + 6)) &&
          inner.contains(Offset(cx - 24, y)) &&
          inner.contains(Offset(cx + 24, y))) {
        return y;
      }
    }
    return b.bottom - 10;
  }

  /// 수면 높이에서 유리 안쪽의 왼쪽·오른쪽 끝
  static (double, double)? _span(Path inner, Rect b, double y) {
    double? l, r;
    for (double x = b.left; x <= b.right; x += 2) {
      if (inner.contains(Offset(x, y))) {
        l ??= x;
        r = x;
      }
    }
    if (l == null || r == null) return null;
    return (l, r);
  }

  @override
  void paint(Canvas canvas, Size s) {
    final outer = _body(s, 0);
    final inner = _body(s, 4);
    final b = inner.getBounds();
    final cx = s.width / 2;
    final glow = boss ? accent : const Color(0xFFA78BFA);

    // 바닥 그림자
    canvas.drawOval(
        Rect.fromCenter(center: Offset(cx, s.height - 3), width: b.width * 0.72, height: 12),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.32)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    // 뒤쪽 은은한 빛 (천천히 숨 쉬듯)
    final pulse = 0.85 + 0.15 * math.sin(clock * 1.6);
    canvas.drawCircle(
        b.center,
        b.width * 0.66,
        Paint()
          ..shader = RadialGradient(colors: [
            glow.withValues(alpha: (boss ? 0.48 : 0.36) * pulse),
            glow.withValues(alpha: 0.10 * pulse),
            glow.withValues(alpha: 0)
          ], stops: const [
            0,
            0.55,
            1
          ]).createShader(Rect.fromCircle(center: b.center, radius: b.width * 0.66)));

    _neck(canvas, s);

    // 유리 안쪽 (가운데는 밝고 가장자리는 짙어서 둥근 부피가 느껴짐)
    canvas.drawPath(
        outer,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.25, -0.3),
            radius: 0.95,
            colors: [
              const Color(0xFFE0F2FE).withValues(alpha: 0.20),
              const Color(0xFF93C5FD).withValues(alpha: 0.12),
              const Color(0xFF1E3A8A).withValues(alpha: 0.30),
            ],
            stops: const [0, 0.6, 1],
          ).createShader(b.inflate(4)));
    // 뒤쪽 벽에 비친 빛 무늬 (커스틱)
    canvas.save();
    canvas.clipPath(inner);
    for (int k = 0; k < 3; k++) {
      final ph = clock * 0.9 + k * 2.1;
      final c = Offset(b.left + b.width * (0.3 + 0.2 * k) + 6 * math.sin(ph), b.bottom - b.height * 0.16);
      canvas.drawOval(
          Rect.fromCenter(center: c, width: 34 + 6 * math.sin(ph * 1.3), height: 8),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.07)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    }
    canvas.restore();

    // 물 (아래부터 색 띠, 띠 사이는 부드럽게 섞임)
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
        canvas.drawRect(Rect.fromLTRB(b.left - 2, y0 - 0.5, b.right + 2, y1 + 0.5), Paint()..color = col);
        // 위 띠와 섞이는 경계
        if (k + 1 < colors.length && y1 - band > waterTop + 2) {
          final up = waterColor(colors[k + 1]);
          final yb = y1 - band;
          canvas.drawRect(
              Rect.fromLTRB(b.left - 2, yb - 5, b.right + 2, yb + 5),
              Paint()
                ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [up, col])
                    .createShader(Rect.fromLTRB(b.left, yb - 5, b.right, yb + 5)));
        }
      }
      final waterRect = Rect.fromLTRB(b.left - 2, waterTop, b.right + 2, b.bottom + 2);
      // 둥근 병 속 물의 입체감: 가장자리는 어둡고 왼쪽 가운데는 밝게
      canvas.drawRect(
          waterRect,
          Paint()
            ..shader = LinearGradient(colors: [
              Colors.black.withValues(alpha: 0.30),
              Colors.white.withValues(alpha: 0.16),
              Colors.white.withValues(alpha: 0.04),
              Colors.black.withValues(alpha: 0.34),
            ], stops: const [
              0,
              0.32,
              0.6,
              1
            ]).createShader(Rect.fromLTRB(b.left, waterTop, b.right, b.bottom)));
      canvas.drawRect(
          waterRect,
          Paint()
            ..shader = LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.white.withValues(alpha: 0.10), Colors.black.withValues(alpha: 0.22)])
                .createShader(waterRect));
      // 떠오르는 기포
      final depth = b.bottom - waterTop;
      if (depth > 14) {
        for (int i = 0; i < 9; i++) {
          final fx = (i * 0.37 + 0.13) % 1.0;
          final speed = 16 + 9 * ((i * 0.61) % 1.0);
          final yy = b.bottom - ((clock * speed + i * 23) % depth);
          final xx = b.left + b.width * (0.22 + 0.56 * fx) + 2.5 * math.sin(clock * 2 + i);
          final r = 1.1 + 1.4 * ((i * 0.53) % 1.0);
          canvas.drawCircle(Offset(xx, yy), r, Paint()..color = Colors.white.withValues(alpha: 0.18));
          canvas.drawCircle(
              Offset(xx, yy),
              r,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 0.7
                ..color = Colors.white.withValues(alpha: 0.55));
        }
      }
      // 수면: 위에서 본 얇은 타원 + 출렁임 + 반짝임
      final sp = _span(inner, b, waterTop + 1);
      if (sp != null) {
        final (l, r) = sp;
        final topCol = waterColor(colors.last);
        final surf = Path()..moveTo(l, waterTop);
        for (double x = l; x <= r; x += 3) {
          surf.lineTo(x, waterTop - 2.2 + 1.6 * math.sin(x / 11 + clock * 3));
        }
        for (double x = r; x >= l; x -= 3) {
          surf.lineTo(x, waterTop + 2.6 + 1.2 * math.sin(x / 9 - clock * 2.4));
        }
        surf.close();
        canvas.drawPath(surf, Paint()..color = Color.lerp(topCol, Colors.white, 0.42)!);
        final crest = Path()..moveTo(l, waterTop - 2);
        for (double x = l; x <= r; x += 3) {
          crest.lineTo(x, waterTop - 2.2 + 1.6 * math.sin(x / 11 + clock * 3));
        }
        canvas.drawPath(
            crest,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.4
              ..color = Colors.white.withValues(alpha: 0.75));
        for (int k = 0; k < 3; k++) {
          final t = (clock * 0.5 + k / 3) % 1.0;
          final x = l + (r - l) * (0.2 + 0.6 * ((k * 0.41 + 0.2) % 1.0));
          canvas.drawCircle(Offset(x, waterTop - 0.5), 1.4 * math.sin(t * math.pi),
              Paint()..color = Colors.white.withValues(alpha: 0.9));
        }
      }
      canvas.restore();
    }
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
    final floor = _floorY(inner, b);
    final bob = math.sin(clock * 2.4) * 2.2;
    final y = math.max(b.top + 12, (lv > 0 ? math.min(waterTop, floor - 6) : floor - 6) + bob);
    final pc = Offset(b.center.dx + math.sin(clock * 1.1) * 7, y);
    _pongi(canvas, pc, clock);
    if (boss) _crown(canvas, pc.translate(0, -50), scale: 0.42);

    // 앞쪽 유리: 두꺼운 테두리 (바깥은 짙게, 안쪽은 밝게) + 가장자리 빛
    canvas.drawPath(
        outer,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..color = const Color(0xFF0F2A55).withValues(alpha: 0.35));
    canvas.drawPath(
        outer,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: const [Color(0xFFFFFFFF), Color(0xCCE0F2FE), Color(0x88BAE6FD), Color(0xEEFFFFFF)],
            stops: const [0, 0.35, 0.7, 1],
          ).createShader(b.inflate(6)));
    canvas.drawPath(
        inner,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.white.withValues(alpha: 0.35));
    if (boss) {
      // 금테 + 지역 문양
      canvas.drawPath(
          _body(s, 1.6),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3
            ..color = const Color(0xDDFCD34D));
      _emblem(canvas, Offset(b.center.dx, b.top + b.height * 0.62), lv);
    }
    // 반사광: 왼쪽 긴 곡선 빛, 오른쪽 위 작은 점빛, 오른쪽 아래 되비침, 유리 굴절 줄무늬
    canvas.save();
    canvas.clipPath(inner);
    final hl = Path()
      ..moveTo(b.left + b.width * 0.16, b.top + b.height * 0.70)
      ..quadraticBezierTo(
          b.left + b.width * 0.06, b.top + b.height * 0.36, b.left + b.width * 0.24, b.top + b.height * 0.13);
    canvas.drawPath(
        hl,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 9
          ..color = Colors.white.withValues(alpha: 0.16)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    canvas.drawPath(
        hl,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 3
          ..color = Colors.white.withValues(alpha: 0.55));
    canvas.drawCircle(Offset(b.left + b.width * 0.27, b.top + b.height * 0.80), 2.2,
        Paint()..color = Colors.white.withValues(alpha: 0.6));
    final rr = Path()
      ..moveTo(b.right - b.width * 0.12, b.top + b.height * 0.48)
      ..quadraticBezierTo(
          b.right - b.width * 0.04, b.top + b.height * 0.66, b.right - b.width * 0.18, b.top + b.height * 0.86);
    canvas.drawPath(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 2.2
          ..color = Colors.white.withValues(alpha: 0.32));
    for (int k = 0; k < 4; k++) {
      final x = b.left + b.width * (0.42 + 0.09 * k);
      canvas.drawLine(
          Offset(x, b.top),
          Offset(x - 6, b.bottom),
          Paint()
            ..strokeWidth = 1
            ..color = Colors.white.withValues(alpha: 0.045));
    }
    canvas.restore();
    // 반짝이는 별빛 두 개
    _twinkle(canvas, Offset(b.right - b.width * 0.22, b.top + b.height * 0.16), 5.5, (clock * 0.7) % 1.0);
    _twinkle(canvas, Offset(b.left + b.width * 0.2, b.top + b.height * 0.1), 4, (clock * 0.7 + 0.5) % 1.0);
  }

  /// 목과 마개 (일반 병은 코르크, 보스 물병은 금테와 왕관)
  void _neck(Canvas canvas, Size s) {
    final cx = s.width / 2;
    final neckRect = Rect.fromCenter(center: Offset(cx, 23), width: 34, height: 30);
    final neck =
        RRect.fromRectAndCorners(neckRect, bottomLeft: const Radius.circular(4), bottomRight: const Radius.circular(4));
    canvas.drawRRect(
        neck,
        Paint()
          ..shader = const LinearGradient(colors: [
            Color(0x66E0F2FE),
            Color(0x2293C5FD),
            Color(0x11FFFFFF),
            Color(0x5593C5FD),
          ], stops: [
            0,
            0.3,
            0.6,
            1
          ]).createShader(neckRect));
    canvas.drawRRect(
        neck,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = const Color(0xDDE0F2FE));
    canvas.drawLine(
        Offset(neckRect.left + 6, neckRect.top + 6),
        Offset(neckRect.left + 6, neckRect.bottom - 4),
        Paint()
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: 0.6));
    // 입구 테
    final rimRect = Rect.fromCenter(center: Offset(cx, 8), width: 46, height: 10);
    canvas.drawRRect(
        RRect.fromRectAndRadius(rimRect, const Radius.circular(5)),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: boss
                ? const [Color(0xFFFFF7D6), Color(0xFFFBBF24), Color(0xFFB45309)]
                : const [Color(0xFFFFFFFF), Color(0xFFCBD5E1), Color(0xFF64748B)],
          ).createShader(rimRect));
    if (boss) {
      _crown(canvas, Offset(cx, 3));
    } else {
      // 코르크 마개
      final cork = Rect.fromCenter(center: Offset(cx, 0), width: 26, height: 12);
      canvas.drawRRect(
          RRect.fromRectAndRadius(cork, const Radius.circular(4)),
          Paint()
            ..shader = const LinearGradient(
              colors: [Color(0xFF8B5A2B), Color(0xFFD9A066), Color(0xFFB07A45), Color(0xFF7A4A22)],
              stops: [0, 0.35, 0.7, 1],
            ).createShader(cork));
      for (final d in [-6.0, 1.0, 7.0]) {
        canvas.drawCircle(Offset(cx + d, -1 + (d % 2)), 0.9, Paint()..color = const Color(0x664A2A10));
      }
    }
  }

  /// 네 갈래로 빛나는 작은 별빛 (t 0..1 동안 커졌다 사라짐)
  static void _twinkle(Canvas canvas, Offset c, double r, double t) {
    final a = math.sin(t * math.pi);
    if (a <= 0.02) return;
    final p = Paint()..color = Colors.white.withValues(alpha: 0.9 * a);
    final rr = r * (0.5 + 0.5 * a);
    final star = Path()
      ..moveTo(c.dx, c.dy - rr)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + rr, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + rr)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - rr, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - rr);
    canvas.drawPath(star, p);
    canvas.drawCircle(
        c,
        rr * 0.5,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.3 * a)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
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

  /// 퐁이 (13차 고화질): 민트색 물방울 몸에 머리엔 두 잎 새싹, 줄무늬 산호색 튜브를 끼고 떠 있음.
  /// 숨 쉬듯 살짝 늘었다 줄고, 가끔 눈을 깜빡이며, 새싹이 살랑임. [c] 는 수면(튜브 가운데) 자리.
  static void _pongi(Canvas canvas, Offset c, double clock) {
    const coral = Color(0xFFFF7A6B);
    const coralDark = Color(0xFFC2410C);
    const R = 16.0;
    final breathe = math.sin(clock * 2.6);
    final sx = 1 - 0.025 * breathe;
    final sy = 1 + 0.035 * breathe;
    final ring = Rect.fromCenter(center: c.translate(0, 2), width: 50, height: 15);

    // 물 위 그림자와 물결 고리
    canvas.drawOval(
        ring.inflate(5).translate(0, 3),
        Paint()
          ..color = const Color(0xFF0B1E3F).withValues(alpha: 0.22)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    final ripple = (clock * 0.6) % 1.0;
    canvas.drawOval(
        ring.inflate(4 + 14 * ripple).translate(0, 3),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.white.withValues(alpha: 0.35 * (1 - ripple)));

    // 튜브 뒤쪽 절반
    void tube({required bool front}) {
      canvas.save();
      canvas.clipRect(front
          ? Rect.fromLTRB(ring.left - 6, c.dy + 2, ring.right + 6, ring.bottom + 8)
          : Rect.fromLTRB(ring.left - 6, ring.top - 8, ring.right + 6, c.dy + 2));
      final body = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: front ? const [Color(0xFFFFC2B8), coral, coralDark] : const [Color(0xFFE76A5C), Color(0xFFB8463A)],
        ).createShader(ring.inflate(4));
      final r2 = ring.deflate(2);
      canvas.drawOval(r2, body);
      // 흰 줄무늬
      for (final ang in [0.35, 1.25, 2.15, 3.05, 3.95, 4.85, 5.75]) {
        canvas.drawArc(
            r2,
            ang,
            0.42,
            false,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 8
              ..color = front ? const Color(0xFFFFF7F5) : const Color(0xFFE8D9D6));
      }
      if (front) {
        // 튜브 윗면 반짝임
        canvas.drawArc(
            r2.translate(0, -2.2),
            0.5,
            2.1,
            false,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.6
              ..strokeCap = StrokeCap.round
              ..color = Colors.white.withValues(alpha: 0.7));
      }
      canvas.restore();
    }

    tube(front: false);

    // 몸 (물방울 모양)
    final bc = c.translate(0, -13);
    canvas.save();
    canvas.translate(bc.dx, bc.dy + R);
    canvas.scale(sx, sy);
    canvas.translate(0, -R);
    final drop = Path()
      ..moveTo(0, -R * 1.32)
      ..cubicTo(R * 0.32, -R * 1.02, R * 1.02, -R * 0.58, R * 1.02, R * 0.06)
      ..cubicTo(R * 1.02, R * 0.62, R * 0.56, R * 1.0, 0, R * 1.0)
      ..cubicTo(-R * 0.56, R * 1.0, -R * 1.02, R * 0.62, -R * 1.02, R * 0.06)
      ..cubicTo(-R * 1.02, -R * 0.58, -R * 0.32, -R * 1.02, 0, -R * 1.32)
      ..close();
    final dropRect = Rect.fromLTRB(-R, -R * 1.32, R, R);
    canvas.drawPath(
        drop,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.35, -0.3),
            radius: 0.95,
            colors: [Color(0xFFF0FFF8), Color(0xFF86EFC4), Color(0xFF22C493), Color(0xFF0A8A68)],
            stops: [0, 0.32, 0.72, 1],
          ).createShader(dropRect));
    canvas.save();
    canvas.clipPath(drop);
    // 속까지 비치는 빛 (아래쪽이 은은하게 밝음)
    canvas.drawCircle(
        Offset(R * 0.15, R * 0.75),
        R * 0.8,
        Paint()
          ..shader = RadialGradient(colors: [
            const Color(0xFFB9FBE0).withValues(alpha: 0.55),
            const Color(0xFFB9FBE0).withValues(alpha: 0)
          ]).createShader(Rect.fromCircle(center: Offset(R * 0.15, R * 0.75), radius: R * 0.8)));
    // 튜브 닿는 곳 그늘
    canvas.drawOval(
        Rect.fromCenter(center: Offset(0, R * 0.98), width: R * 2.2, height: R * 0.5),
        Paint()
          ..color = const Color(0xFF064E3B).withValues(alpha: 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5));
    canvas.restore();
    // 가장자리 빛 (오른쪽 아래)
    canvas.drawArc(
        Rect.fromCircle(center: Offset(0, R * 0.06), radius: R * 0.95),
        -0.2,
        1.5,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: 0.45));
    canvas.drawPath(
        drop,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = const Color(0xFF047857).withValues(alpha: 0.55));
    // 큰 반사광 + 작은 점빛
    canvas.save();
    canvas.translate(-R * 0.45, -R * 0.62);
    canvas.rotate(-0.6);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: R * 0.42, height: R * 0.78),
        Paint()..color = Colors.white.withValues(alpha: 0.75));
    canvas.restore();
    canvas.drawCircle(Offset(-R * 0.18, -R * 0.98), 1.3, Paint()..color = Colors.white.withValues(alpha: 0.85));

    // 얼굴
    final blinkT = clock % 3.7;
    final blink = blinkT < 0.13 ? (1 - math.sin(blinkT / 0.13 * math.pi)) : 1.0;
    for (final sd in [-1.0, 1.0]) {
      final e = Offset(sd * R * 0.36, -R * 0.12);
      if (blink < 0.25) {
        canvas.drawArc(
            Rect.fromCenter(center: e, width: 6.5, height: 3.5),
            0.2,
            math.pi - 0.4,
            false,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5
              ..strokeCap = StrokeCap.round
              ..color = const Color(0xFF0F2A2A));
      } else {
        final er = Rect.fromCenter(center: e, width: 5.6, height: 7.2 * blink);
        canvas.drawOval(
            er,
            Paint()
              ..shader = const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF0B1324), Color(0xFF16324A), Color(0xFF1E6A72)],
                stops: [0, 0.6, 1],
              ).createShader(er));
        canvas.drawCircle(e.translate(-0.9, -1.6 * blink), 1.35, Paint()..color = Colors.white);
        canvas.drawCircle(e.translate(1.2, 1.5 * blink), 0.65, Paint()..color = Colors.white.withValues(alpha: 0.85));
      }
      // 볼터치
      final ch = Offset(sd * R * 0.66, R * 0.24);
      canvas.drawOval(
          Rect.fromCenter(center: ch, width: 7, height: 4.4),
          Paint()
            ..shader = RadialGradient(colors: [
              const Color(0xFFFB7185).withValues(alpha: 0.75),
              const Color(0xFFFB7185).withValues(alpha: 0)
            ]).createShader(Rect.fromCenter(center: ch, width: 7, height: 4.4)));
    }
    // 웃는 입 (살짝 벌린 입과 혀)
    final mouth = Path()
      ..moveTo(-3.2, R * 0.2)
      ..quadraticBezierTo(0, R * 0.2 + 0.8, 3.2, R * 0.2)
      ..quadraticBezierTo(2.6, R * 0.2 + 4.6, 0, R * 0.2 + 4.8)
      ..quadraticBezierTo(-2.6, R * 0.2 + 4.6, -3.2, R * 0.2)
      ..close();
    canvas.drawPath(mouth, Paint()..color = const Color(0xFF7F1D1D));
    canvas.save();
    canvas.clipPath(mouth);
    canvas.drawOval(Rect.fromCenter(center: Offset(0, R * 0.2 + 4.4), width: 4.6, height: 3.2),
        Paint()..color = const Color(0xFFFB7185));
    canvas.restore();

    // 새싹: 줄기 + 살랑이는 두 잎 (잎맥까지)
    final sway = 0.14 * math.sin(clock * 1.8);
    final stemBase = Offset(0, -R * 1.26);
    final stemTop = Offset(1.5 * math.sin(clock * 1.8), -R * 1.26 - 7);
    canvas.drawPath(
        Path()
          ..moveTo(stemBase.dx, stemBase.dy)
          ..quadraticBezierTo(-1.5, stemBase.dy - 4, stemTop.dx, stemTop.dy),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF15803D));
    for (final sd in [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(stemTop.dx, stemTop.dy);
      canvas.rotate(sd * (0.35 + sway * sd) + sway);
      final leaf = Path()
        ..moveTo(0, 0)
        ..cubicTo(sd * 3, -7, sd * 11, -8, sd * 13, -2)
        ..cubicTo(sd * 10, 3, sd * 4, 3, 0, 0)
        ..close();
      final lr = Rect.fromLTRB(sd < 0 ? -13 : 0, -8, sd < 0 ? 0 : 13, 3);
      canvas.drawPath(
          leaf,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: const [Color(0xFFA7F3A0), Color(0xFF4ADE80), Color(0xFF16A34A)],
            ).createShader(lr));
      canvas.drawPath(
          Path()
            ..moveTo(0, 0)
            ..quadraticBezierTo(sd * 6, -3.2, sd * 12, -2),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8
            ..color = const Color(0xFF166534).withValues(alpha: 0.7));
      for (final f in [0.35, 0.65]) {
        canvas.drawLine(
            Offset(sd * 12 * f, -2.4 * f - 0.6),
            Offset(sd * (12 * f + 2), -4.6 * f - 2),
            Paint()
              ..strokeWidth = 0.6
              ..color = const Color(0xFF166534).withValues(alpha: 0.5));
      }
      canvas.drawPath(
          leaf,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.6
            ..color = const Color(0xFF14532D).withValues(alpha: 0.5));
      canvas.restore();
    }
    canvas.restore(); // 몸 변형 끝

    // 튜브 앞쪽 절반 (몸 앞을 지나감)
    tube(front: true);
    // 튜브에 걸친 작은 두 팔
    for (final sd in [-1.0, 1.0]) {
      final hand = c.translate(sd * 13.5, 0.5);
      canvas.save();
      canvas.translate(hand.dx, hand.dy);
      canvas.rotate(sd * 0.5);
      final hr = Rect.fromCenter(center: Offset.zero, width: 7.5, height: 5.5);
      canvas.drawOval(
          hr,
          Paint()
            ..shader = const RadialGradient(
              center: Alignment(-0.3, -0.5),
              colors: [Color(0xFFD1FAE5), Color(0xFF34D399), Color(0xFF059669)],
            ).createShader(hr));
      canvas.drawOval(
          hr,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.6
            ..color = const Color(0xFF047857).withValues(alpha: 0.6));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant GoalVesselPainter old) => true;
}
