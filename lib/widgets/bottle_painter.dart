import 'package:flutter/material.dart';
import '../models/bottle_model.dart';

/// 병 한 개의 크기 (게임 화면과 애니메이션에서 함께 사용)
class BottleSize {
  static const double width = 58; // 입구 테두리 폭
  static const double bodyWidth = 52;
  static const double rimHeight = 8;
  static const double bodyHeight = 156;
  static const double height = rimHeight + bodyHeight; // 164
  static const double padding = 4; // 유리 두께 안쪽 여백
  static const double unitHeight = (bodyHeight - padding * 2) / BottleModel.maxCapacity;
}

/// 물층 한 덩어리 (색, 높이 칸 수 - 애니메이션 중에는 소수 가능)
class WaterSegment {
  final int color;
  final double units;
  const WaterSegment(this.color, this.units);
}

/// 병 모델을 물층 목록으로 바꾸고, 붓는 중이면 위쪽을 줄이거나 늘립니다.
List<WaterSegment> segmentsFor(
  BottleModel bottle, {
  double removeTop = 0,
  int? addColor,
  double addUnits = 0,
}) {
  final segs = <WaterSegment>[];
  for (final c in bottle.layers) {
    if (segs.isNotEmpty && segs.last.color == c) {
      segs[segs.length - 1] = WaterSegment(c, segs.last.units + 1);
    } else {
      segs.add(WaterSegment(c, 1));
    }
  }
  double remove = removeTop;
  while (remove > 0 && segs.isNotEmpty) {
    final last = segs.last;
    if (last.units <= remove) {
      remove -= last.units;
      segs.removeLast();
    } else {
      segs[segs.length - 1] = WaterSegment(last.color, last.units - remove);
      remove = 0;
    }
  }
  if (addColor != null && addUnits > 0) {
    if (segs.isNotEmpty && segs.last.color == addColor) {
      segs[segs.length - 1] = WaterSegment(addColor, segs.last.units + addUnits);
    } else {
      segs.add(WaterSegment(addColor, addUnits));
    }
  }
  return segs;
}

class BottlePainter extends CustomPainter {
  final List<WaterSegment> segments;
  final bool selected;
  final bool completed;

  BottlePainter({
    required this.segments,
    this.selected = false,
    this.completed = false,
  });

  static Path bodyPath(Size size) {
    const left = (BottleSize.width - BottleSize.bodyWidth) / 2;
    const top = BottleSize.rimHeight;
    final rect = Rect.fromLTWH(left, top, BottleSize.bodyWidth, BottleSize.bodyHeight);
    return Path()
      ..addRRect(RRect.fromRectAndCorners(
        rect,
        bottomLeft: const Radius.circular(24),
        bottomRight: const Radius.circular(24),
        topLeft: const Radius.circular(3),
        topRight: const Radius.circular(3),
      ));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final borderColor = completed
        ? Colors.greenAccent
        : (selected ? Colors.amberAccent : Colors.white54);
    final body = bodyPath(size);

    // 유리 배경
    canvas.drawPath(body, Paint()..color = Colors.white.withValues(alpha: 0.08));

    // 물층 (안쪽 영역에 맞춰 잘라서 그림)
    const left = (BottleSize.width - BottleSize.bodyWidth) / 2;
    final inner = Rect.fromLTWH(
      left + BottleSize.padding,
      BottleSize.rimHeight + BottleSize.padding,
      BottleSize.bodyWidth - BottleSize.padding * 2,
      BottleSize.bodyHeight - BottleSize.padding * 2,
    );
    final innerPath = Path()
      ..addRRect(RRect.fromRectAndCorners(
        inner,
        bottomLeft: const Radius.circular(20),
        bottomRight: const Radius.circular(20),
      ));
    canvas.save();
    canvas.clipPath(innerPath);
    double y = inner.bottom;
    for (final seg in segments) {
      final h = seg.units * BottleSize.unitHeight;
      final color = BottleModel.colorPalette[seg.color % BottleModel.colorPalette.length];
      final r = Rect.fromLTRB(inner.left, y - h, inner.right, y);
      canvas.drawRect(r, Paint()..color = color);
      // 물 표면 살짝 밝게
      canvas.drawRect(
        Rect.fromLTRB(inner.left, y - h, inner.right, (y - h) + 3),
        Paint()..color = Colors.white.withValues(alpha: 0.18),
      );
      y -= h;
    }
    canvas.restore();

    // 유리 반사광
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left + 7, BottleSize.rimHeight + 10, 5, BottleSize.bodyHeight * 0.6),
        const Radius.circular(3),
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.14),
    );

    // 유리 테두리
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (completed || selected) ? 2.5 : 2.0
        ..color = borderColor,
    );

    // 입구 테두리
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, BottleSize.width, BottleSize.rimHeight),
        const Radius.circular(6),
      ),
      Paint()..color = selected ? Colors.amberAccent : Colors.white54,
    );
  }

  /// 물 표면의 y 위치 (병 위쪽 기준), 물줄기가 떨어지는 지점 계산용
  static double waterSurfaceY(double units) {
    return BottleSize.rimHeight +
        BottleSize.bodyHeight -
        BottleSize.padding -
        units * BottleSize.unitHeight;
  }

  @override
  bool shouldRepaint(covariant BottlePainter old) => true;
}

/// 병 위젯 (고정 크기)
class BottleView extends StatelessWidget {
  final List<WaterSegment> segments;
  final bool selected;
  final bool completed;

  const BottleView({
    super.key,
    required this.segments,
    this.selected = false,
    this.completed = false,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(BottleSize.width, BottleSize.height),
      painter: BottlePainter(segments: segments, selected: selected, completed: completed),
    );
  }
}
