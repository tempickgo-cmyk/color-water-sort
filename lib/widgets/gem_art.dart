import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import '../models/gems.dart';

/// 12차: 깎은 보석 그림. 어떤 모양이든 테두리와 윗면(테이블) 사이를 작은 면으로 나눠
/// 빛을 받는 쪽은 밝게, 반대쪽은 어둡게 칠해 입체로 반짝이게 그림.
class GemArt {
  static Path outline(GemCut cut, double r) {
    switch (cut) {
      case GemCut.round:
        return Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: r));
      case GemCut.oval:
        return Path()..addOval(Rect.fromCenter(center: Offset.zero, width: r * 1.55, height: r * 2.05));
      case GemCut.heart:
        final h = r * 1.0;
        return Path()
          ..moveTo(0, -h * 0.45)
          ..cubicTo(-h * 0.25, -h * 1.05, -h * 1.12, -h * 0.85, -h * 0.98, -h * 0.12)
          ..cubicTo(-h * 0.9, h * 0.35, -h * 0.35, h * 0.68, 0, h * 0.98)
          ..cubicTo(h * 0.35, h * 0.68, h * 0.9, h * 0.35, h * 0.98, -h * 0.12)
          ..cubicTo(h * 1.12, -h * 0.85, h * 0.25, -h * 1.05, 0, -h * 0.45)
          ..close();
      case GemCut.pear:
        return Path()
          ..moveTo(0, -r * 1.05)
          ..cubicTo(r * 0.45, -r * 0.55, r * 0.9, -r * 0.05, r * 0.86, r * 0.38)
          ..arcToPoint(Offset(-r * 0.86, r * 0.38), radius: Radius.circular(r * 0.88), clockwise: true)
          ..cubicTo(-r * 0.9, -r * 0.05, -r * 0.45, -r * 0.55, 0, -r * 1.05)
          ..close();
      case GemCut.cushion:
        return Path()
          ..addRRect(RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset.zero, width: r * 1.75, height: r * 1.75), Radius.circular(r * 0.5)));
      case GemCut.marquise:
        return Path()
          ..moveTo(0, -r * 1.1)
          ..quadraticBezierTo(r * 1.15, 0, 0, r * 1.1)
          ..quadraticBezierTo(-r * 1.15, 0, 0, -r * 1.1)
          ..close();
    }
  }

  /// [center] 에 [r] 반지름 크기로 보석을 그림. [t] 는 반짝임 시간(초), [glow] 0..1 은 뒤쪽 빛.
  static void paint(Canvas canvas, Offset center, double r, StageGem gem, {double t = 0, double glow = 0.6}) {
    final base = gem.kind.color;
    final light = gem.kind.light;
    final dark = Color.lerp(base, Colors.black, 0.5)!;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    if (glow > 0) {
      canvas.drawCircle(
          Offset.zero,
          r * 1.7,
          Paint()
            ..shader = RadialGradient(colors: [base.withValues(alpha: 0.55 * glow), base.withValues(alpha: 0)])
                .createShader(Rect.fromCircle(center: Offset.zero, radius: r * 1.7)));
    }
    final out = outline(gem.cut, r);
    // 그림자
    canvas.drawPath(
        out.shift(Offset(0, r * 0.12)),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.35)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.12));
    canvas.drawPath(out, Paint()..color = base);

    // 테두리 위 점들과 테이블(윗면) 점들
    const n = 16;
    final metric = out.computeMetrics().first;
    final pts = <Offset>[];
    for (int k = 0; k < n; k++) {
      pts.add(metric.getTangentForOffset(metric.length * k / n)!.position);
    }
    final c = out.getBounds().center + Offset(0, -r * 0.05);
    Offset table(Offset p) => c + (p - c) * 0.5 + Offset(0, -r * 0.04);
    const lightDir = -2.3; // 왼쪽 위에서 오는 빛
    for (int k = 0; k < n; k++) {
      final a = pts[k], b = pts[(k + 1) % n];
      final ta = table(a), tb = table(b);
      final mid = (a + b) / 2 - c;
      final shade = 0.5 + 0.5 * math.cos(math.atan2(mid.dy, mid.dx) - lightDir);
      final alt = k.isEven ? 0.12 : -0.08;
      final col = Color.lerp(dark, light, (shade + alt).clamp(0.0, 1.0))!;
      final quad = Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..lineTo(tb.dx, tb.dy)
        ..lineTo(ta.dx, ta.dy)
        ..close();
      canvas.drawPath(quad, Paint()..color = col.withValues(alpha: 0.92));
      // 테이블 꼭짓점에서 테두리로 가는 가는 선 (면이 나뉘는 결)
      canvas.drawLine(
          ta,
          a,
          Paint()
            ..strokeWidth = math.max(0.4, r * 0.03)
            ..color = Colors.white.withValues(alpha: 0.22));
    }
    // 윗면
    final top = Path()..addPolygon([for (final p in pts) table(p)], true);
    final tb = top.getBounds();
    canvas.drawPath(
        top,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [light, base, Color.lerp(base, dark, 0.4)!],
            stops: const [0, 0.55, 1],
          ).createShader(tb));
    // 윗면 안의 별 모양 결
    final starLine = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.4, r * 0.03)
      ..color = Colors.white.withValues(alpha: 0.3);
    final tc = tb.center;
    for (int k = 0; k < n; k += 2) {
      canvas.drawLine(tc, table(pts[k]), starLine);
    }
    // 오팔은 무지갯빛, 다이아몬드는 작은 무지개 불꽃
    if (gem.kind == GemKind.opal || gem.kind == GemKind.diamond) {
      canvas.save();
      canvas.clipPath(out);
      canvas.drawPath(
          out,
          Paint()
            ..blendMode = BlendMode.plus
            ..shader = SweepGradient(
              transform: GradientRotation(t * 0.8),
              colors: [
                const Color(0x55FF6B9A),
                const Color(0x55FFD166),
                const Color(0x5506D6A0),
                const Color(0x55118AB2),
                const Color(0x55A06CD5),
                const Color(0x55FF6B9A),
              ],
            ).createShader(Rect.fromCircle(center: Offset.zero, radius: r * 1.2))
            ..color = Colors.white.withValues(alpha: gem.kind == GemKind.opal ? 0.9 : 0.45));
      canvas.restore();
    }
    // 테두리
    canvas.drawPath(
        out,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(0.8, r * 0.07)
          ..color = Color.lerp(light, Colors.white, 0.4)!.withValues(alpha: 0.85));
    // 왼쪽 위 반사광
    canvas.save();
    canvas.clipPath(out);
    canvas.drawOval(
        Rect.fromCenter(center: Offset(-r * 0.38, -r * 0.42), width: r * 0.55, height: r * 0.28),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.55)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.05));
    // 지나가는 빛줄기
    final sweep = ((t * 0.45) % 1.6) - 0.3;
    canvas.drawRect(
        Rect.fromLTWH(-r * 1.4 + sweep * r * 2.6, -r * 1.4, r * 0.35, r * 2.8),
        Paint()
          ..shader = ui.Gradient.linear(Offset(-r * 1.4 + sweep * r * 2.6, 0), Offset(-r * 1.05 + sweep * r * 2.6, 0),
              [const Color(0x00FFFFFF), const Color(0x88FFFFFF), const Color(0x00FFFFFF)], [0, 0.5, 1]));
    canvas.restore();
    // 반짝이 별
    final tw = 0.5 + 0.5 * math.sin(t * 3.1);
    _twinkle(
        canvas, Offset(r * 0.42, -r * 0.5), r * (0.22 + 0.12 * tw), Colors.white.withValues(alpha: 0.6 + 0.4 * tw));
    canvas.restore();
  }

  static void _twinkle(Canvas canvas, Offset c, double s, Color color) {
    final p = Path()
      ..moveTo(c.dx, c.dy - s)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + s, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + s)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - s, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - s)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }
}

class GemPainter extends CustomPainter {
  final StageGem gem;
  final double t;
  final double glow;
  GemPainter(this.gem, {this.t = 0, this.glow = 0.6});

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.min(size.width, size.height) * 0.36;
    GemArt.paint(canvas, size.center(Offset.zero), r, gem, t: t, glow: glow);
  }

  @override
  bool shouldRepaint(covariant GemPainter old) => old.gem != gem || old.t != t || old.glow != glow;
}

/// 정지된 보석 아이콘
class GemIcon extends StatelessWidget {
  final StageGem gem;
  final double size;
  final double glow;
  const GemIcon({super.key, required this.gem, this.size = 40, this.glow = 0.6});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: GemPainter(gem, t: 0.8, glow: glow));
}
