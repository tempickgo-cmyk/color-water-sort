import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'bottle_painter.dart';

/// 병을 한 색으로 다 채우면 변신하는 수집품(보물)
enum TreasureKind {
  gem('보석'),
  crown('왕관'),
  trophy('트로피'),
  medal('별 훈장'),
  heart('하트'),
  potion('물약'),
  diamond('다이아몬드'),
  orb('구슬');

  const TreasureKind(this.label);
  final String label;

  /// 물 색깔마다 정해진 보물
  static TreasureKind ofColor(int color) => TreasureKind.values[color % TreasureKind.values.length];
}

/// 물 색깔 이름 (보물 이름 앞에 붙임)
const List<String> waterColorNames = ['루비', '블루', '에메랄드', '골드', '퍼플', '핑크', '스카이', '오렌지', '라임', '실버'];

String treasureName(int color) =>
    '${waterColorNames[color % waterColorNames.length]} ${TreasureKind.ofColor(color).label}';

/// 보물 한 개를 [center] 에 [size] 크기로 그림
class TreasureArt {
  static void paint(Canvas canvas, Offset center, double size, int color, {double shine = 0}) {
    final kind = TreasureKind.ofColor(color);
    final base = waterColor(color);
    final light = Color.lerp(base, Colors.white, 0.55)!;
    final dark = Color.lerp(base, Colors.black, 0.45)!;
    final s = size / 40; // 40 기준으로 그림
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(s);

    // 뒤쪽 빛 번짐
    canvas.drawCircle(
      Offset.zero,
      19,
      Paint()
        ..color = base.withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );

    final body = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [light, base, dark],
        stops: const [0, 0.5, 1],
      ).createShader(const Rect.fromLTWH(-18, -18, 36, 36));
    final gold = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFFF3C4), Color(0xFFFFC107), Color(0xFF8D6E00)],
      ).createShader(const Rect.fromLTWH(-18, -18, 36, 36));
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.white.withValues(alpha: 0.7);

    switch (kind) {
      case TreasureKind.gem:
        // 위에서 본 보석 (팔각)
        final p = _poly([for (int k = 0; k < 8; k++) Offset.fromDirection(k * math.pi / 4 + math.pi / 8, 16)]);
        canvas.drawPath(p, body);
        canvas.drawPath(_poly([for (int k = 0; k < 8; k++) Offset.fromDirection(k * math.pi / 4 + math.pi / 8, 8)]),
            Paint()..color = light.withValues(alpha: 0.55));
        canvas.drawPath(p, edge);
      case TreasureKind.crown:
        final p = Path()
          ..moveTo(-16, 12)
          ..lineTo(-17, -8)
          ..lineTo(-8, 1)
          ..lineTo(0, -14)
          ..lineTo(8, 1)
          ..lineTo(17, -8)
          ..lineTo(16, 12)
          ..close();
        canvas.drawPath(p, gold);
        canvas.drawPath(p, edge);
        for (final o in const [Offset(-8, 6), Offset(0, 6), Offset(8, 6)]) {
          canvas.drawCircle(o, 3.2, body);
        }
        canvas.drawCircle(const Offset(0, -14), 2.6, body);
      case TreasureKind.trophy:
        final cup = Path()
          ..moveTo(-12, -14)
          ..lineTo(12, -14)
          ..quadraticBezierTo(12, 4, 0, 6)
          ..quadraticBezierTo(-12, 4, -12, -14)
          ..close();
        final handles = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xFFFFC107);
        canvas.drawArc(const Rect.fromLTWH(-19, -12, 10, 12), math.pi / 2, math.pi, false, handles);
        canvas.drawArc(const Rect.fromLTWH(9, -12, 10, 12), -math.pi / 2, math.pi, false, handles);
        canvas.drawPath(cup, gold);
        canvas.drawRect(const Rect.fromLTWH(-2.5, 5, 5, 6), gold);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-10, 11, 20, 6), const Radius.circular(2)), body);
        canvas.drawCircle(const Offset(0, -6), 4, body);
      case TreasureKind.medal:
        canvas.drawPath(
            Path()
              ..moveTo(-8, -18)
              ..lineTo(-2, -4)
              ..lineTo(2, -4)
              ..lineTo(8, -18)
              ..close(),
            Paint()..color = dark);
        canvas.drawCircle(const Offset(0, 5), 13, gold);
        canvas.drawPath(_star(const Offset(0, 5), 9, 4), body);
        canvas.drawCircle(const Offset(0, 5), 13, edge);
      case TreasureKind.heart:
        final p = Path()
          ..moveTo(0, 15)
          ..cubicTo(-22, 0, -12, -20, 0, -8)
          ..cubicTo(12, -20, 22, 0, 0, 15)
          ..close();
        canvas.drawPath(p, body);
        canvas.drawPath(p, edge);
      case TreasureKind.potion:
        canvas.drawRect(const Rect.fromLTWH(-4, -16, 8, 8), Paint()..color = Colors.white.withValues(alpha: 0.6));
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-5, -19, 10, 5), const Radius.circular(2)),
            Paint()..color = const Color(0xFFB07A45));
        canvas.drawCircle(const Offset(0, 4), 13, body);
        canvas.drawCircle(const Offset(0, 4), 13, edge);
        canvas.drawRect(const Rect.fromLTWH(-5, -9, 10, 2.4), gold);
      case TreasureKind.diamond:
        final p = _poly(const [Offset(-16, -5), Offset(-9, -14), Offset(9, -14), Offset(16, -5), Offset(0, 16)]);
        canvas.drawPath(p, body);
        final f = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9
          ..color = Colors.white.withValues(alpha: 0.55);
        canvas.drawLine(const Offset(-16, -5), const Offset(16, -5), f);
        canvas.drawLine(const Offset(-5, -5), const Offset(0, 16), f);
        canvas.drawLine(const Offset(5, -5), const Offset(0, 16), f);
        canvas.drawLine(const Offset(-9, -14), const Offset(-5, -5), f);
        canvas.drawLine(const Offset(9, -14), const Offset(5, -5), f);
        canvas.drawPath(p, edge);
      case TreasureKind.orb:
        canvas.drawCircle(const Offset(0, 13), 9, gold);
        canvas.drawCircle(
          const Offset(0, -2),
          14,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(-0.4, -0.5),
              colors: [Colors.white, light, base, dark],
              stops: const [0, 0.2, 0.6, 1],
            ).createShader(const Rect.fromLTWH(-14, -16, 28, 28)),
        );
    }
    // 반짝임
    final sp = 0.6 + 0.4 * math.sin(shine * math.pi * 2);
    _sparkle(canvas, const Offset(-7, -8), 4.5 * sp, Colors.white.withValues(alpha: 0.9));
    canvas.restore();
  }

  static Path _poly(List<Offset> pts) {
    final p = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final q in pts.skip(1)) {
      p.lineTo(q.dx, q.dy);
    }
    return p..close();
  }

  static Path _star(Offset c, double r, double inner) {
    final p = Path();
    for (int k = 0; k < 10; k++) {
      final q = c + Offset.fromDirection(-math.pi / 2 + k * math.pi / 5, k.isEven ? r : inner);
      k == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
    }
    return p..close();
  }

  static void _sparkle(Canvas canvas, Offset c, double r, Color color) {
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }
}

/// 위젯으로 보물 하나 그리기 (클리어 창, 홈 화면)
class TreasureIcon extends StatelessWidget {
  final int color;
  final double size;
  const TreasureIcon({super.key, required this.color, this.size = 36});

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _TreasureIconPainter(color),
      );
}

class _TreasureIconPainter extends CustomPainter {
  final int color;
  _TreasureIconPainter(this.color);
  @override
  void paint(Canvas canvas, Size size) => TreasureArt.paint(canvas, size.center(Offset.zero), size.width, color);
  @override
  bool shouldRepaint(covariant _TreasureIconPainter old) => old.color != color;
}
