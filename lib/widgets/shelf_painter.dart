import 'package:flutter/material.dart';

/// 7차: 병이 올라선 입체 유리 선반 (윗면 + 앞면 + 금속 받침 + 아래 빛)
class ShelfPainter extends CustomPainter {
  final Color accent;
  const ShelfPainter({required this.accent});

  /// 병 바닥이 닿는 윗면 높이 (위에서부터)
  static const double topFace = 9;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    const inset = 7.0;
    const front = 10.0;

    // 바닥에 드리운 그림자와 선반 아래로 퍼지는 빛
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(4, topFace + front - 1, w - 8, 10), const Radius.circular(6)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.drawOval(
      Rect.fromLTWH(w * 0.1, topFace + front, w * 0.8, 18),
      Paint()
        ..color = accent.withValues(alpha: 0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );

    // 윗면 (원근감 있는 사다리꼴: 뒤가 좁고 앞이 넓음)
    final top = Path()
      ..moveTo(inset, 0)
      ..lineTo(w - inset, 0)
      ..lineTo(w, topFace)
      ..lineTo(0, topFace)
      ..close();
    canvas.drawPath(
      top,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(accent, Colors.white, 0.55)!.withValues(alpha: 0.55),
            Color.lerp(accent, Colors.white, 0.25)!.withValues(alpha: 0.75),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, topFace)),
    );
    // 윗면에 비친 반사 줄무늬
    final shine = Paint()
      ..color = Colors.white.withValues(alpha: 0.18)
      ..strokeWidth = 1;
    for (double x = 18; x < w - 18; x += 38) {
      canvas.drawLine(Offset(x, 1.5), Offset(x - 6, topFace - 1.5), shine);
    }

    // 앞면 (두꺼운 유리판)
    final face = RRect.fromRectAndCorners(
      Rect.fromLTWH(0, topFace, w, front),
      bottomLeft: const Radius.circular(6),
      bottomRight: const Radius.circular(6),
    );
    canvas.drawRRect(
      face,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(accent, Colors.white, 0.1)!.withValues(alpha: 0.85),
            Color.lerp(accent, Colors.black, 0.45)!.withValues(alpha: 0.9),
          ],
        ).createShader(face.outerRect),
    );
    // 앞 모서리의 밝은 선과 가로 광택
    canvas.drawLine(
      const Offset(1, topFace + 0.6),
      Offset(w - 1, topFace + 0.6),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..strokeWidth = 1.2,
    );
    final gloss = Rect.fromLTWH(w * 0.06, topFace + 2.5, w * 0.5, 2.2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(gloss, const Radius.circular(1)),
      Paint()
        ..shader = LinearGradient(colors: [
          Colors.white.withValues(alpha: 0),
          Colors.white.withValues(alpha: 0.45),
          Colors.white.withValues(alpha: 0),
        ]).createShader(gloss),
    );

    // 양 끝 금속 받침
    for (final x in [10.0, w - 22.0]) {
      final r = RRect.fromRectAndRadius(Rect.fromLTWH(x, topFace + front - 2, 12, 7), const Radius.circular(3));
      canvas.drawRRect(
        r,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFF3C4), Color(0xFFE0B54A), Color(0xFF8A6418)],
          ).createShader(r.outerRect),
      );
    }
  }

  @override
  bool shouldRepaint(ShelfPainter old) => old.accent != accent;
}
