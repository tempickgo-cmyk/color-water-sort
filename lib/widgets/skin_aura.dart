import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../models/cosmetics.dart';
import 'bottle_painter.dart';

/// 8차: 병 등급 이펙트. 병 뒤([front] = false)와 앞([front] = true)에 한 겹씩 그림.
/// - 기본: 없음 (깔끔한 유리)
/// - 일반: 11차, 유리 테두리를 따라 한 줄기 빛이 천천히 돎
/// - 희귀: + 병 둘레의 숨 쉬는 빛 + 유리 안을 올라가는 작은 기포 + 붓기 때 반짝이
/// - 영웅: + 유리 위를 흐르는 광택 + 반짝이 + 입구의 금테
/// - 전설: + 뒤에서 도는 빛줄기·오라 + 병 둘레를 도는 금빛 별 + 입구 위 후광 + 떠오르는 빛 알갱이
/// 앞 겹은 유리 가장자리와 병 바깥에만 그리고, 광택은 아주 옅게 해서 물 색을 가리지 않음.
class SkinAuraPainter extends CustomPainter {
  final BottleSkin skin;
  final Animation<double> anim; // 0..1 반복 (한 바퀴 6초 기준)
  final bool front;
  final double strength; // 상점 카드는 조금 더 진하게

  SkinAuraPainter({required this.skin, required this.anim, required this.front, this.strength = 1})
      : super(repaint: anim);

  static Color tintOf(int tier) => switch (tier) {
        1 => const Color(0xFF6EE7B7),
        2 => const Color(0xFF38BDF8),
        3 => const Color(0xFFC084FC),
        _ => const Color(0xFFFBBF24),
      };

  @override
  void paint(Canvas canvas, Size size) {
    final tier = skin.tier;
    if (tier < 1) return;
    final t = anim.value;
    final outer = BottleRenderer.outerPath(skin);
    final b = outer.getBounds();
    final tint = tintOf(tier);
    if (!front) {
      _back(canvas, outer, b, tier, t, tint);
    } else {
      _front(canvas, outer, b, tier, t, tint);
    }
  }

  void _back(Canvas canvas, Path outer, Rect b, int tier, double t, Color tint) {
    if (tier < 2) return;
    final breathe = 0.5 + 0.5 * math.sin(t * 2 * math.pi * 2);
    if (tier >= 4) {
      // 천천히 도는 빛줄기
      final c = Offset(b.center.dx, b.center.dy + 6);
      final len = b.height * 0.95;
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(t * 2 * math.pi);
      const rays = 12;
      for (int k = 0; k < rays; k++) {
        final a = k * 2 * math.pi / rays;
        final w = k.isEven ? 0.10 : 0.06;
        final ray = Path()
          ..moveTo(0, 0)
          ..lineTo(math.cos(a - w) * len, math.sin(a - w) * len)
          ..lineTo(math.cos(a + w) * len, math.sin(a + w) * len)
          ..close();
        canvas.drawPath(
            ray,
            Paint()
              ..shader = RadialGradient(colors: [
                tint.withValues(alpha: (0.22 + 0.08 * breathe) * strength),
                tint.withValues(alpha: 0),
              ]).createShader(Rect.fromCircle(center: Offset.zero, radius: len)));
      }
      canvas.restore();
      // 둥근 오라
      canvas.drawCircle(
          c,
          b.width * 1.25,
          Paint()
            ..shader = RadialGradient(colors: [
              const Color(0xFFFFF3B0).withValues(alpha: 0.30 * strength),
              tint.withValues(alpha: 0.12 * strength),
              tint.withValues(alpha: 0),
            ], stops: const [
              0,
              0.5,
              1
            ]).createShader(Rect.fromCircle(center: c, radius: b.width * 1.25)));
    }
    // 병 둘레의 은은한 빛 (희귀 이상)
    final glow = (tier == 2 ? 0.30 : 0.42) + 0.14 * breathe;
    canvas.drawPath(
        outer,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = tier >= 4 ? 12 : 9
          ..color = tint.withValues(alpha: glow * strength)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, tier >= 4 ? 9 : 7));
  }

  void _front(Canvas canvas, Path outer, Rect b, int tier, double t, Color tint) {
    // 일반 이상: 테두리를 따라 도는 빛 (등급이 오르면 줄기가 늘고 색이 짙어짐)
    _rimRunner(canvas, outer, tier, t, tint);
    if (tier >= 2) _bubbles(canvas, outer, b, tier, t);
    if (tier >= 3) _goldRim(canvas, b, tier, t);
    if (tier >= 4) _haloAndMotes(canvas, b, t);
    if (tier >= 3) {
      // 유리 위를 아래에서 위로 흐르는 광택 띠 (아주 옅게)
      final phase = (t * 3) % 1.0;
      final y = b.bottom + 40 - (b.height + 80) * phase;
      canvas.save();
      canvas.clipPath(outer);
      final band = Path()
        ..moveTo(b.left - 10, y + 18)
        ..lineTo(b.right + 10, y - 14)
        ..lineTo(b.right + 10, y - 2)
        ..lineTo(b.left - 10, y + 30)
        ..close();
      canvas.drawPath(
          band,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.20 * strength)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
      canvas.restore();
      // 유리 테두리에 지역 색 실선이 살짝 빛남
      canvas.drawPath(
          outer,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = Color.lerp(tint, Colors.white, 0.5)!.withValues(alpha: 0.55));
      // 반짝이: 병 가장자리와 바깥에서만 깜빡임
      final n = tier >= 4 ? 9 : 6;
      final rnd = math.Random(skin.index * 31 + 7);
      for (int k = 0; k < n; k++) {
        final side = k.isEven ? -1 : 1;
        final x = side < 0 ? b.left - 4 - rnd.nextDouble() * 9 : b.right + 4 + rnd.nextDouble() * 9;
        final y = b.top + 8 + rnd.nextDouble() * (b.height - 16);
        final ph = rnd.nextDouble();
        final tw = math.sin(((t * (2 + k % 3)) + ph) * 2 * math.pi);
        if (tw <= 0) continue;
        _star(canvas, Offset(x, y), (2.2 + 2.4 * tw) * (tier >= 4 ? 1.2 : 1),
            Color.lerp(tint, Colors.white, 0.55)!.withValues(alpha: tw * 0.95));
      }
    }
    if (tier >= 4) {
      // 병 둘레를 도는 금빛 별 세 개 (병 뒤로 지나갈 땐 감춤)
      final c = b.center;
      for (int k = 0; k < 3; k++) {
        final a = (t + k / 3) * 2 * math.pi;
        final depth = math.sin(a);
        if (depth < -0.15) continue;
        final p = c + Offset(math.cos(a) * (b.width / 2 + 14), math.sin(a) * 14 + (k - 1) * b.height * 0.28);
        _star(canvas, p, 3.6 + 1.2 * depth, const Color(0xFFFFE58A).withValues(alpha: 0.65 + 0.35 * depth));
        canvas.drawCircle(
            p,
            7,
            Paint()
              ..color = const Color(0xFFFBBF24).withValues(alpha: 0.30)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
      }
    }
  }

  void _rimRunner(Canvas canvas, Path outer, int tier, double t, Color tint) {
    final metrics = outer.computeMetrics().toList();
    if (metrics.isEmpty) return;
    final m = metrics.reduce((a, b) => a.length >= b.length ? a : b);
    final runners = tier >= 4 ? 3 : (tier >= 2 ? 2 : 1);
    final segLen = m.length * (tier >= 3 ? 0.12 : 0.09);
    final speed = tier >= 3 ? 1.0 : 0.6;
    final color = tier <= 1 ? Colors.white : Color.lerp(tint, Colors.white, 0.35)!;
    for (int k = 0; k < runners; k++) {
      final start = ((t * speed + k / runners) % 1.0) * m.length;
      final end = start + segLen;
      final seg = Path()..addPath(m.extractPath(start, math.min(end, m.length)), Offset.zero);
      if (end > m.length) seg.addPath(m.extractPath(0, end - m.length), Offset.zero);
      canvas.drawPath(
          seg,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = tier >= 3 ? 4 : 3
            ..strokeCap = StrokeCap.round
            ..color = color.withValues(alpha: (tier <= 1 ? 0.30 : 0.40) * strength)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
      canvas.drawPath(
          seg,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.1
            ..strokeCap = StrokeCap.round
            ..color = Colors.white.withValues(alpha: (tier <= 1 ? 0.55 : 0.8) * strength));
    }
  }

  void _bubbles(Canvas canvas, Path outer, Rect b, int tier, double t) {
    // 유리 안쪽을 올라가는 작은 기포. 아주 작고 옅어서 물 색을 가리지 않음
    canvas.save();
    canvas.clipPath(outer);
    final n = tier >= 4 ? 8 : (tier >= 3 ? 6 : 4);
    for (int k = 0; k < n; k++) {
      final seed = (k * 0.618 + skin.index * 0.13) % 1.0;
      final u = (t * (1.6 + k % 3 * 0.4) + seed) % 1.0;
      final x = b.left + b.width * (0.25 + 0.5 * ((seed * 5.3) % 1.0)) + math.sin(u * 9 + k) * 2;
      final y = b.bottom - 10 - (b.height * 0.75) * u;
      final r = 1.1 + (k % 3) * 0.5;
      final a = math.sin(u * math.pi) * 0.55 * strength;
      canvas.drawCircle(
          Offset(x, y),
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.7
            ..color = Colors.white.withValues(alpha: a));
      canvas.drawCircle(
          Offset(x - r * 0.35, y - r * 0.35), r * 0.3, Paint()..color = Colors.white.withValues(alpha: a));
    }
    canvas.restore();
  }

  void _goldRim(Canvas canvas, Rect b, int tier, double t) {
    // 입구에 두른 금테 (빛이 스치듯 반짝임)
    final w = math.min(b.width * 0.62, 34.0);
    final rim = Rect.fromCenter(center: Offset(b.center.dx, b.top + 2), width: w, height: 6);
    final shine = (t * 2) % 1.0;
    canvas.drawOval(
        rim,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..shader = LinearGradient(
            colors: const [
              Color(0xFF9A6B00),
              Color(0xFFFFE58A),
              Color(0xFFFFF8DC),
              Color(0xFFFFC94A),
              Color(0xFF9A6B00)
            ],
            stops: [0, (shine - 0.15).clamp(0.0, 1.0), shine, (shine + 0.15).clamp(0.0, 1.0), 1],
          ).createShader(rim)
          ..color = Colors.white.withValues(alpha: strength.clamp(0.0, 1.0)));
  }

  void _haloAndMotes(Canvas canvas, Rect b, double t) {
    // 입구 위에 둥둥 뜬 후광
    final bob = math.sin(t * 2 * math.pi * 2) * 2;
    final c = Offset(b.center.dx, b.top - 15 + bob);
    final halo = Rect.fromCenter(center: c, width: math.min(b.width * 0.7, 36.0), height: 8);
    canvas.drawOval(
        halo.inflate(3),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..color = const Color(0xFFFBBF24).withValues(alpha: 0.30 * strength)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    canvas.drawOval(
        halo,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = const Color(0xFFFFF1B8).withValues(alpha: 0.9 * strength));
    // 병 둘레에서 떠오르는 빛 알갱이
    for (int k = 0; k < 7; k++) {
      final seed = k * 0.381966;
      final u = (t * 1.3 + seed) % 1.0;
      final side = k.isEven ? -1 : 1;
      final x = b.center.dx + side * (b.width / 2 + 3 + (seed * 11) % 10) + math.sin(u * 7 + k) * 3;
      final y = b.bottom - (b.height + 20) * u;
      final a = math.sin(u * math.pi) * strength;
      canvas.drawCircle(
          Offset(x, y),
          2.6,
          Paint()
            ..color = const Color(0xFFFDE68A).withValues(alpha: 0.35 * a)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5));
      canvas.drawCircle(Offset(x, y), 1.0, Paint()..color = Colors.white.withValues(alpha: 0.9 * a));
    }
  }

  static void _star(Canvas canvas, Offset c, double r, Color color) {
    final path = Path()
      ..moveTo(c.dx, c.dy - r * 1.6)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r * 1.6, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r * 1.6)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r * 1.6, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r * 1.6)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawCircle(c, r * 0.45, Paint()..color = Colors.white.withValues(alpha: color.a));
  }

  /// 전설 등급 병이 부을 때 물줄기를 따라 흩날리는 금가루
  static void pourDust(Canvas canvas, Offset from, Offset to, double phase, int tier) {
    if (tier < 2) return;
    final tint = tintOf(tier);
    final ctrl = Offset(from.dx + (to.dx - from.dx) * 0.55, from.dy + 4);
    final n = tier >= 4 ? 14 : (tier >= 3 ? 9 : 5);
    for (int k = 0; k < n; k++) {
      final u = ((k / n) + phase * 0.9) % 1.0;
      final a = Offset.lerp(from, ctrl, u)!;
      final bb = Offset.lerp(ctrl, to, u)!;
      final p = Offset.lerp(a, bb, u)!;
      final side = math.sin(k * 2.7 + phase * 9) * (5 + 6 * u);
      final tw = 0.5 + 0.5 * math.sin(k * 1.3 + phase * 22);
      _star(canvas, p.translate(side, 0), 1.3 + 1.6 * tw,
          Color.lerp(tint, Colors.white, 0.5)!.withValues(alpha: 0.4 + 0.6 * tw));
    }
  }

  @override
  bool shouldRepaint(covariant SkinAuraPainter old) => old.skin != skin || old.front != front;
}

/// 병 하나의 등급 이펙트를 앞뒤로 감싸는 위젯 (상점 카드용)
class SkinAura extends StatelessWidget {
  final BottleSkin skin;
  final Animation<double> anim;
  final Widget child;
  final double strength;
  const SkinAura({super.key, required this.skin, required this.anim, required this.child, this.strength = 1});

  @override
  Widget build(BuildContext context) {
    if (skin.tier < 1) return child;
    return CustomPaint(
      painter: SkinAuraPainter(skin: skin, anim: anim, front: false, strength: strength),
      foregroundPainter: SkinAuraPainter(skin: skin, anim: anim, front: true, strength: strength),
      child: child,
    );
  }
}
