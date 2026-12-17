import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../models/cosmetics.dart';
import 'bottle_painter.dart';

/// 8차: 병 등급 이펙트. 병 뒤([front] = false)와 앞([front] = true)에 한 겹씩 그림.
/// - 기본·일반: 없음 (깔끔한 유리)
/// - 희귀: 병 둘레의 은은한 빛
/// - 영웅: + 유리 위를 흐르는 광택 + 반짝이
/// - 전설: + 뒤에서 도는 빛줄기·오라 + 병 둘레를 도는 금빛 별 + 붓기 때 금가루
/// 앞 겹은 유리 가장자리와 병 바깥에만 그리고, 광택은 아주 옅게 해서 물 색을 가리지 않음.
class SkinAuraPainter extends CustomPainter {
  final BottleSkin skin;
  final Animation<double> anim; // 0..1 반복 (한 바퀴 6초 기준)
  final bool front;
  final double strength; // 상점 카드는 조금 더 진하게

  SkinAuraPainter({required this.skin, required this.anim, required this.front, this.strength = 1})
      : super(repaint: anim);

  static Color tintOf(int tier) => switch (tier) {
        2 => const Color(0xFF38BDF8),
        3 => const Color(0xFFC084FC),
        _ => const Color(0xFFFBBF24),
      };

  @override
  void paint(Canvas canvas, Size size) {
    final tier = skin.tier;
    if (tier < 2) return;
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
    if (tier < 3) return;
    final tint = tintOf(tier);
    final ctrl = Offset(from.dx + (to.dx - from.dx) * 0.55, from.dy + 4);
    final n = tier >= 4 ? 14 : 7;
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
    if (skin.tier < 2) return child;
    return CustomPaint(
      painter: SkinAuraPainter(skin: skin, anim: anim, front: false, strength: strength),
      foregroundPainter: SkinAuraPainter(skin: skin, anim: anim, front: true, strength: strength),
      child: child,
    );
  }
}
