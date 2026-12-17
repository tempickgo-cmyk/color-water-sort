import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import '../models/bottle_model.dart';
import '../models/cosmetics.dart';

/// 병 한 개의 크기와 공통 치수 (게임판·애니메이션·상점 미리보기에서 함께 사용)
class BottleGeom {
  static const double width = 56;
  static const double height = 178;
  static const double rimH = 10; // 입구 테두리 두께
  static const double glass = 3; // 유리 두께
  static const double fillTopY = rimH + 18; // 똑바로 섰을 때 4칸 가득 찬 수면 높이
  static const Size size = Size(width, height);
  static const Offset center = Offset(width / 2, height / 2);
}

/// 물층 한 덩어리 (색, 칸 수 - 애니메이션 중에는 소수)
class WaterSegment {
  final int color;
  final double units;
  const WaterSegment(this.color, this.units);
}

/// 병 모델 → 물층 목록. 붓는 중이면 위를 줄이거나(removeTop) 늘림(addUnits)
List<WaterSegment> segmentsFor(
  BottleModel bottle, {
  double removeTop = 0,
  int? addColor,
  double addUnits = 0,
}) {
  final segs = <WaterSegment>[];
  for (int i = 0; i < bottle.layers.length; i++) {
    // 물음표 칸은 칸마다 따로 (칸마다 ? 표시)
    if (bottle.isHidden(i)) {
      segs.add(const WaterSegment(kHiddenColor, 1));
      continue;
    }
    final c = bottle.layers[i];
    if (segs.isNotEmpty && segs.last.color == c) {
      segs[segs.length - 1] = WaterSegment(c, segs.last.units + 1);
    } else {
      segs.add(WaterSegment(c, 1));
    }
  }
  double remove = removeTop;
  while (remove > 1e-9 && segs.isNotEmpty) {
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

/// 물음표 칸(가려진 색)을 그릴 때 쓰는 특수 색 번호
const int kHiddenColor = 99;
const Color _hiddenWater = Color(0xFF3A4152);

Color waterColor(int index) =>
    index == kHiddenColor ? _hiddenWater : BottleModel.colorPalette[index % BottleModel.colorPalette.length];

final Map<int, TextPainter> _qCache = {};
TextPainter _questionMark(double size) {
  final key = size.round();
  return _qCache.putIfAbsent(key, () {
    final tp = TextPainter(
      text: TextSpan(
        text: '?',
        style: TextStyle(
          fontSize: key.toDouble(),
          fontWeight: FontWeight.w900,
          color: Colors.white.withValues(alpha: 0.85),
          shadows: const [Shadow(color: Colors.black54, blurRadius: 3)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    return tp;
  });
}

Color _shade(Color c, double amount) {
  // amount > 0 밝게, < 0 어둡게
  final hsl = HSLColor.fromColor(c);
  return hsl.withLightness((hsl.lightness + amount).clamp(0.0, 1.0)).toColor();
}

/// 스킨별 유리병 모양과 액체 계산 (면적 보존 방식)
///
/// 액체는 "칸 수 × 한 칸 면적"만큼의 넓이를 병 안쪽 다각형에서 아래부터 채웁니다.
/// 그래서 병이 기울어져도 수면은 항상 수평이고, 플라스크처럼 폭이 다른 병에서도
/// 한 칸의 양이 똑같아 보입니다.
class _SkinShape {
  final BottleSkin skin;
  late final Path outer = _bodyPath(skin, 0);
  late final Path inner = _bodyPath(skin, BottleGeom.glass);
  late final List<Offset> innerPoly = _sample(inner);
  late final double unitArea = _areaBelow(innerPoly, fillTop) / BottleModel.maxCapacity;

  /// 4칸이 가득 찼을 때의 수면 높이 (하트·별 병은 몸통 위 목 일부까지만)
  double get fillTop => switch (skin) {
        BottleSkin.heart || BottleSkin.star => 78,
        BottleSkin.potion => 106,
        BottleSkin.gourd => 56,
        BottleSkin.vase => 40,
        _ => BottleGeom.fillTopY,
      };
  final Map<String, List<double>> _uprightCache = {};

  _SkinShape(this.skin);

  /// 입구 테두리 폭
  double get rimWidth => switch (skin) {
        BottleSkin.tube => BottleGeom.width,
        BottleSkin.flask => 36,
        BottleSkin.diamond => 40,
        BottleSkin.heart => 24,
        BottleSkin.star => 24,
        BottleSkin.drop => 30,
        BottleSkin.gourd => 22,
        BottleSkin.vase => 28,
        BottleSkin.potion => 22,
        BottleSkin.hourglass => 34,
      };

  /// 붓는 쪽 입구 끝(병 기준 좌표)
  Offset lip(bool right) {
    final half = rimWidth / 2;
    return Offset(BottleGeom.width / 2 + (right ? half - 1 : -half + 1), 3);
  }

  static Path _bodyPath(BottleSkin skin, double i) {
    const w = BottleGeom.width;
    const h = BottleGeom.height;
    const top = BottleGeom.rimH - 1;
    switch (skin) {
      case BottleSkin.tube:
        final left = 4 + i, right = w - 4 - i, bottom = h - 2 - i;
        final r = (right - left) / 2;
        return Path()
          ..moveTo(left, top)
          ..lineTo(left, bottom - r)
          ..arcTo(Rect.fromCircle(center: Offset(w / 2, bottom - r), radius: r), math.pi, -math.pi, false)
          ..lineTo(right, top)
          ..close();
      case BottleSkin.flask:
        final nl = w / 2 - 13 + i, nr = w / 2 + 13 - i;
        const neckBottom = 66.0;
        final r = 27.0 - i;
        final cy = h - 29.0;
        return Path()
          ..moveTo(nl, top)
          ..lineTo(nl, neckBottom)
          ..cubicTo(nl, neckBottom + 22, w / 2 - r, cy - 30, w / 2 - r, cy)
          ..arcTo(Rect.fromCircle(center: Offset(w / 2, cy), radius: r), math.pi, -math.pi, false)
          ..cubicTo(w / 2 + r, cy - 30, nr, neckBottom + 22, nr, neckBottom)
          ..lineTo(nr, top)
          ..close();
      case BottleSkin.diamond:
        final nl = w / 2 - 15 + i, nr = w / 2 + 15 - i;
        final l = 3 + i, r = w - 3 - i;
        const shoulderTop = 30.0, shoulder = 54.0;
        final lowerStart = h - 44.0;
        final bottom = h - 2 - i;
        return Path()
          ..moveTo(nl, top)
          ..lineTo(nl, shoulderTop)
          ..lineTo(l, shoulder + i * 0.4)
          ..lineTo(l, lowerStart)
          ..lineTo(w / 2 - 9 + i * 0.4, bottom)
          ..lineTo(w / 2 + 9 - i * 0.4, bottom)
          ..lineTo(r, lowerStart)
          ..lineTo(r, shoulder + i * 0.4)
          ..lineTo(nr, shoulderTop)
          ..lineTo(nr, top)
          ..close();
      case BottleSkin.heart:
        // 좁은 목 + 크게 부푼 두 볼 + 아래 뾰족한 끝
        final nl = w / 2 - 9.5 + i, nr = w / 2 + 9.5 - i;
        final rr = 15.0 - i;
        const cxL = w / 2 - 12.5, cxR = w / 2 + 12.5;
        final tipY = h - 2 - i * 1.7;
        final lobeY = h - 2 - 50.0;
        final dx = nl - cxL;
        final dy = -math.sqrt(math.max(0.0, rr * rr - dx * dx));
        final startL = math.atan2(dy, dx);
        const endL = -195 * math.pi / 180;
        final leftEnd = Offset(cxL + rr * math.cos(endL), lobeY + rr * math.sin(endL));
        const startR = 15 * math.pi / 180;
        final rightStart = Offset(cxR + rr * math.cos(startR), lobeY + rr * math.sin(startR));
        final endR = math.atan2(dy, -dx);
        return Path()
          ..moveTo(nl, top)
          ..lineTo(nl, lobeY + dy)
          ..arcTo(Rect.fromCircle(center: Offset(cxL, lobeY), radius: rr), startL, endL - startL, false)
          ..cubicTo(leftEnd.dx - 0.5, leftEnd.dy + 16, w / 2 - 13, tipY - 13, w / 2, tipY)
          ..cubicTo(w / 2 + 13, tipY - 13, rightStart.dx + 0.5, rightStart.dy + 16, rightStart.dx, rightStart.dy)
          ..arcTo(Rect.fromCircle(center: Offset(cxR, lobeY), radius: rr), startR, endR - startR, false)
          ..lineTo(nr, top)
          ..close();
      case BottleSkin.star:
        // 좁은 목 + 아래를 향한 큰 오각별
        final nl = w / 2 - 9.5 + i, nr = w / 2 + 9.5 - i;
        final rx = 28.5 - i * 1.4, ry = 33.0 - i * 1.6;
        const inner = 0.47;
        final cy = h - 2 - 33.0;
        Offset pt(double deg, double k) {
          final a = deg * math.pi / 180;
          return Offset(w / 2 + rx * k * math.cos(a), cy + ry * k * math.sin(a));
        }
        final joinY = cy - ry * 0.42;
        final path = Path()
          ..moveTo(nl, top)
          ..lineTo(nl, joinY);
        // 왼쪽 위 꼭짓점부터 화면 기준 반시계로 별 외곽
        const seq = [234.0, 198.0, 162.0, 126.0, 90.0, 54.0, 18.0, 342.0, 306.0];
        for (int k = 0; k < seq.length; k++) {
          final q = pt(seq[k], k.isEven ? 1 : inner);
          path.lineTo(q.dx, q.dy);
        }
        path
          ..lineTo(nr, joinY)
          ..lineTo(nr, top)
          ..close();
        return path;
      case BottleSkin.drop:
        // 위가 가늘고 아래가 둥근 물방울
        final nl = w / 2 - 15 + i, nr = w / 2 + 15 - i;
        final r = 27.0 - i;
        final cy = h - 2 - 27.0;
        return Path()
          ..moveTo(nl, top)
          ..lineTo(nl, 34)
          ..cubicTo(nl - 2, 70, w / 2 - r, cy - 46, w / 2 - r, cy)
          ..arcTo(Rect.fromCircle(center: Offset(w / 2, cy), radius: r), math.pi, -math.pi, false)
          ..cubicTo(w / 2 + r, cy - 46, nr + 2, 70, nr, 34)
          ..lineTo(nr, top)
          ..close();
      case BottleSkin.gourd:
        // 호리병: 작은 위 구슬 + 잘록한 허리 + 큰 아래 구슬
        return _revolve((y) {
          final up = math.sqrt(math.max(0.0, 21 * 21 - (y - 70) * (y - 70)));
          final low = math.sqrt(math.max(0.0, 26 * 26 - (y - 147) * (y - 147)));
          final link = y < 70 ? 8.0 : 9.0;
          return math.max(link, math.max(up, low));
        }, top, h - 4, i);
      case BottleSkin.vase:
        // 항아리: 가는 목 + 둥근 어깨 + 좁아지는 몸 + 벌어진 굽
        return _revolve((y) {
          if (y < 30) return 9.0;
          if (y < 80) return 9 + 17 * math.sin(math.pi / 2 * (y - 30) / 50);
          if (y < 160) return 26 - 11 * math.pow((y - 80) / 80, 1.6).toDouble();
          return 15 + 5 * (y - 160) / 16;
        }, top, h - 2, i);
      case BottleSkin.potion:
        // 마법 물약병: 긴 목 + 동그란 유리구슬 몸통
        return _revolve((y) {
          final ball = math.sqrt(math.max(0.0, 26 * 26 - (y - 150) * (y - 150)));
          return math.max(7.0, ball);
        }, top, h - 3, i);
      case BottleSkin.hourglass:
        // 모래시계: 위아래 두 방 + 가운데 잘록한 허리
        return _revolve((y) {
          if (y < 22) return 14.0;
          if (y < 30) return 14 + 12 * Curves.easeOut.transform((y - 22) / 8);
          if (y < 98) {
            final u = (y - 30) / 68;
            return 6.5 + 19.5 * math.pow(1 - u * u, 0.9).toDouble();
          }
          if (y < 168) {
            final u = (168 - y) / 70;
            return 6.5 + 19.5 * math.pow(1 - u * u, 0.9).toDouble();
          }
          return 26 - 3 * Curves.easeIn.transform((y - 168) / 8);
        }, top, h - 2, i);
    }
  }

  /// 세로 축을 중심으로 좌우 대칭인 병 모양을 반폭 함수로 만듦
  static Path _revolve(double Function(double y) half, double yTop, double yBottom, double inset) {
    const cx = BottleGeom.width / 2;
    final bottom = yBottom - inset;
    final path = Path();
    final ys = <double>[];
    for (double y = yTop; y < bottom; y += 1.5) {
      ys.add(y);
    }
    ys.add(bottom);
    double hw(double y) => math.max(1.5, half(y) - inset);
    path.moveTo(cx - hw(ys.first), ys.first);
    for (final y in ys.skip(1)) {
      path.lineTo(cx - hw(y), y);
    }
    for (final y in ys.reversed) {
      path.lineTo(cx + hw(y), y);
    }
    path.close();
    return path;
  }

  static List<Offset> _sample(Path p) {
    final pts = <Offset>[];
    for (final m in p.computeMetrics()) {
      for (double d = 0; d < m.length; d += 1.5) {
        pts.add(m.getTangentForOffset(d)!.position);
      }
    }
    return pts;
  }

  /// 똑바로 선 병의 층 경계 높이 (병 기준 y), 캐시 사용
  List<double> uprightLevels(List<double> cumulativeUnits) {
    final key = cumulativeUnits.map((u) => u.toStringAsFixed(3)).join(',');
    return _uprightCache.putIfAbsent(key, () {
      if (_uprightCache.length > 400) _uprightCache.clear();
      return [for (final u in cumulativeUnits) _levelY(innerPoly, u * unitArea)];
    });
  }

  static final Map<BottleSkin, _SkinShape> _all = {};
  static _SkinShape of(BottleSkin s) => _all.putIfAbsent(s, () => _SkinShape(s));
}

/// y 아래쪽(y 이상) 다각형 넓이
double _areaBelow(List<Offset> poly, double c) {
  if (poly.length < 3) return 0;
  final out = <Offset>[];
  Offset prev = poly.last;
  for (final cur in poly) {
    final curIn = cur.dy >= c, prevIn = prev.dy >= c;
    if (curIn != prevIn) {
      final t = (c - prev.dy) / (cur.dy - prev.dy);
      out.add(Offset(prev.dx + (cur.dx - prev.dx) * t, c));
    }
    if (curIn) out.add(cur);
    prev = cur;
  }
  double a = 0;
  for (int k = 0; k < out.length; k++) {
    final p = out[k], q = out[(k + 1) % out.length];
    a += p.dx * q.dy - q.dx * p.dy;
  }
  return a.abs() / 2;
}

/// 아래에서부터 [area] 만큼 채웠을 때의 수면 y
double _levelY(List<Offset> poly, double area) {
  double minY = double.infinity, maxY = -double.infinity;
  for (final p in poly) {
    if (p.dy < minY) minY = p.dy;
    if (p.dy > maxY) maxY = p.dy;
  }
  if (area <= 0) return maxY;
  if (area >= _areaBelow(poly, minY)) return minY;
  double lo = minY, hi = maxY; // lo: 넓이 큼, hi: 넓이 작음
  for (int k = 0; k < 24; k++) {
    final mid = (lo + hi) / 2;
    if (_areaBelow(poly, mid) > area) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  return (lo + hi) / 2;
}

/// 수평선 y 에서 다각형의 좌우 끝
(double, double)? _chord(List<Offset> poly, double y) {
  double? lo, hi;
  Offset prev = poly.last;
  for (final cur in poly) {
    if ((cur.dy - y) * (prev.dy - y) <= 0 && cur.dy != prev.dy) {
      final t = (y - prev.dy) / (cur.dy - prev.dy);
      final x = prev.dx + (cur.dx - prev.dx) * t;
      lo = lo == null ? x : math.min(lo, x);
      hi = hi == null ? x : math.max(hi, x);
    }
    prev = cur;
  }
  if (lo == null || hi == null) return null;
  return (lo, hi);
}

/// 유리병 + 액체 + 코르크를 그리는 렌더러
class BottleRenderer {
  /// [topLeft] 병 상자의 왼쪽 위 (캔버스 좌표), [angle] 병 중심 기준 회전(라디안, +는 시계 방향)
  static void paint(
    Canvas canvas, {
    required BottleSkin skin,
    required Offset topLeft,
    required List<WaterSegment> segments,
    double angle = 0,
    bool selected = false,
    bool completed = false,
    double corkT = 0,
  }) {
    final shape = _SkinShape.of(skin);
    final matrix = Matrix4.identity()
      ..translateByDouble(topLeft.dx + BottleGeom.center.dx, topLeft.dy + BottleGeom.center.dy, 0, 1)
      ..rotateZ(angle)
      ..translateByDouble(-BottleGeom.center.dx, -BottleGeom.center.dy, 0, 1);

    // 0) 바닥 그림자와 액체 빛 번짐 (세워져 있을 때만)
    if (angle == 0) {
      final b = shape.outer.getBounds().shift(topLeft);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(b.center.dx, b.bottom + 2), width: b.width * 1.05, height: 9),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.45)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      if (segments.isNotEmpty) {
        final glowColor = waterColor(segments.first.color);
        canvas.drawOval(
          Rect.fromLTRB(b.left - 6, b.bottom - b.height * 0.55, b.right + 6, b.bottom + 6),
          Paint()
            ..color = glowColor.withValues(alpha: completed ? 0.42 : 0.24)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
        );
      }
    }

    // 1) 유리 뒷면 (선택 시 은은한 빛)
    canvas.save();
    canvas.transform(matrix.storage);
    if (selected || completed) {
      canvas.drawPath(
        shape.outer,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..color = (selected ? const Color(0xFFFFD54F) : const Color(0xFFFFE08A)).withValues(alpha: 0.45)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
    }
    final bounds = shape.outer.getBounds();
    canvas.drawPath(
      shape.outer,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0.16),
            Colors.white.withValues(alpha: 0.04),
            Colors.white.withValues(alpha: 0.03),
            Colors.white.withValues(alpha: 0.12),
          ],
          stops: const [0, 0.35, 0.7, 1],
        ).createShader(bounds),
    );
    canvas.restore();

    // 2) 액체 (항상 수평 수면, 캔버스 좌표에서 계산)
    if (segments.isNotEmpty) {
      _paintLiquid(canvas, shape, matrix, topLeft, angle, segments);
    }

    // 3) 유리 앞면: 반사광, 테두리, 입구, 마개
    canvas.save();
    canvas.transform(matrix.storage);
    _paintGlassFront(canvas, shape, selected);
    if (completed) _paintCork(canvas, shape, corkT);
    canvas.restore();
  }

  static void _paintLiquid(
    Canvas canvas,
    _SkinShape shape,
    Matrix4 matrix,
    Offset topLeft,
    double angle,
    List<WaterSegment> segments,
  ) {
    final cumulative = <double>[];
    double sum = 0;
    for (final s in segments) {
      sum += s.units;
      cumulative.add(sum);
    }

    late final List<Offset> poly;
    late final Path clip;
    late final List<double> levels;
    if (angle == 0) {
      poly = [for (final p in shape.innerPoly) p + topLeft];
      clip = shape.inner.shift(topLeft);
      levels = [for (final y in shape.uprightLevels(cumulative)) y + topLeft.dy];
    } else {
      poly = [for (final p in shape.innerPoly) MatrixUtils.transformPoint(matrix, p)];
      clip = shape.inner.transform(Float64List.fromList(matrix.storage));
      levels = [for (final u in cumulative) _levelY(poly, u * shape.unitArea)];
    }

    double minX = double.infinity, maxX = -double.infinity, maxY = -double.infinity;
    for (final p in poly) {
      if (p.dx < minX) minX = p.dx;
      if (p.dx > maxX) maxX = p.dx;
      if (p.dy > maxY) maxY = p.dy;
    }

    canvas.save();
    canvas.clipPath(clip);
    double prevY = maxY + 2;
    for (int k = 0; k < segments.length; k++) {
      final y = levels[k];
      if (prevY - y < 0.2) continue;
      final rect = Rect.fromLTRB(minX - 2, y - 0.6, maxX + 2, prevY + 0.6);
      final c = waterColor(segments[k].color);
      // 층마다 위는 밝고 아래는 짙은 부드러운 그라데이션
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_shade(c, 0.10), c, _shade(c, -0.12)],
            stops: const [0, 0.45, 1],
          ).createShader(rect),
      );
      if (segments[k].color == kHiddenColor && prevY - y > 8) {
        // 가려진 칸: 줄무늬 + 물음표
        final stripe = Paint()
          ..color = Colors.white.withValues(alpha: 0.06)
          ..strokeWidth = 3;
        for (double sx = minX - 20; sx < maxX + 20; sx += 9) {
          canvas.drawLine(Offset(sx, prevY), Offset(sx + (prevY - y), y), stripe);
        }
        final tp = _questionMark(math.min(18.0, (prevY - y) * 0.75));
        final cx = (minX + maxX) / 2;
        final cy = (y + prevY) / 2;
        tp.paint(canvas, Offset(cx - tp.width / 2, cy - tp.height / 2));
      }
      prevY = y;
    }
    // 액체 전체에 좌우 입체감(가운데 밝고 양 끝 어둡게)
    final liquidRect = Rect.fromLTRB(minX, levels.last, maxX, maxY);
    if (liquidRect.height > 0.5) {
      canvas.drawRect(
        liquidRect,
        Paint()
          ..shader = LinearGradient(
            colors: [
              Colors.black.withValues(alpha: 0.22),
              Colors.transparent,
              Colors.white.withValues(alpha: 0.06),
              Colors.black.withValues(alpha: 0.25),
            ],
            stops: const [0, 0.3, 0.55, 1],
          ).createShader(liquidRect),
      );
    }

    // 맨 위 수면의 입체 타원 (메니스커스)
    final topY = levels.last;
    final chord = _chord(poly, topY);
    if (chord != null) {
      final (x0, x1) = chord;
      final wdt = x1 - x0;
      if (wdt > 6) {
        final ovalH = math.min(9.0, wdt * 0.24);
        final oval = Rect.fromCenter(center: Offset((x0 + x1) / 2, topY), width: wdt, height: ovalH);
        final topColor = waterColor(segments.last.color);
        canvas.drawOval(
          oval,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(-0.3, -0.4),
              radius: 0.9,
              colors: [_shade(topColor, 0.28), _shade(topColor, 0.08)],
            ).createShader(oval),
        );
        canvas.drawArc(
          oval.deflate(1),
          math.pi * 1.05,
          math.pi * 0.9,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = Colors.white.withValues(alpha: 0.55),
        );
      }
    }
    canvas.restore();
  }

  static void _paintGlassFront(Canvas canvas, _SkinShape shape, bool selected) {
    final outer = shape.outer;
    final b = outer.getBounds();

    canvas.save();
    canvas.clipPath(outer);
    // 왼쪽 세로 반사광
    final hl = RRect.fromRectAndRadius(
      Rect.fromLTWH(b.left + 6, BottleGeom.rimH + 8, 6, b.height * 0.62),
      const Radius.circular(3),
    );
    canvas.drawRRect(
      hl,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white.withValues(alpha: 0.65), Colors.white.withValues(alpha: 0.0)],
        ).createShader(hl.outerRect),
    );
    // 오른쪽 가는 반사광
    final hr = Rect.fromLTWH(b.right - 8, BottleGeom.rimH + 14, 2.2, b.height * 0.4);
    canvas.drawRRect(
      RRect.fromRectAndRadius(hr, const Radius.circular(1)),
      Paint()..color = Colors.white.withValues(alpha: 0.22),
    );
    // 바닥 쪽 반사
    canvas.drawOval(
      Rect.fromCenter(center: Offset(b.center.dx - 6, b.bottom - 14), width: 10, height: 5),
      Paint()..color = Colors.white.withValues(alpha: 0.18),
    );
    canvas.restore();

    // 다이아몬드 병의 깎인 면
    if (shape.skin == BottleSkin.diamond) {
      final facet = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.22);
      const w = BottleGeom.width;
      const h = BottleGeom.height;
      canvas.drawLine(const Offset(w / 2, 34), const Offset(w / 2, h - 6), facet);
      canvas.drawLine(const Offset(14, 54), const Offset(w / 2, 34), facet);
      canvas.drawLine(const Offset(w - 14, 54), const Offset(w / 2, 34), facet);
      canvas.drawLine(const Offset(14, h - 44), const Offset(w / 2, h - 6), facet);
      canvas.drawLine(const Offset(w - 14, h - 44), const Offset(w / 2, h - 6), facet);
    }

    _paintDecor(canvas, shape.skin);

    // 유리 두께감: 안쪽 가는 선
    canvas.drawPath(
      shape.inner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = Colors.white.withValues(alpha: 0.14),
    );
    // 유리 테두리 (양옆 가장자리가 더 밝게 빛나는 유리 느낌)
    canvas.drawPath(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..shader = selected
            ? null
            : LinearGradient(
                colors: [
                  Colors.white.withValues(alpha: 0.85),
                  Colors.white.withValues(alpha: 0.38),
                  Colors.white.withValues(alpha: 0.38),
                  const Color(0xFFC7D2FE).withValues(alpha: 0.8),
                ],
                stops: const [0, 0.3, 0.7, 1],
              ).createShader(b)
        ..color = selected ? const Color(0xFFFFE082) : Colors.white,
    );

    // 입체 입구(림)
    final rw = shape.rimWidth;
    final rim = RRect.fromRectAndRadius(
      Rect.fromLTWH((BottleGeom.width - rw) / 2, 0, rw, BottleGeom.rimH + 1),
      const Radius.circular(6),
    );
    canvas.drawRRect(
      rim,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: selected
              ? const [Color(0xFFFFF8E1), Color(0xFFFFCA28), Color(0xFFB8860B)]
              : const [Color(0xFFFFFFFF), Color(0xFFCBD5E1), Color(0xFF64748B)],
        ).createShader(rim.outerRect),
    );
    // 입구 안쪽 구멍
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH((BottleGeom.width - rw) / 2 + 4, 2.5, rw - 8, 3.5),
        const Radius.circular(2),
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.35),
    );
  }

  static const _gold = [Color(0xFF8D6E00), Color(0xFFFFE082), Color(0xFFFFC107), Color(0xFF8D6E00)];

  static Paint _goldPaint(Rect r) =>
      Paint()..shader = const LinearGradient(colors: _gold, stops: [0, 0.4, 0.7, 1]).createShader(r);

  /// 병마다 다른 장식 (금테, 끈, 반짝이 무늬)
  static void _paintDecor(Canvas canvas, BottleSkin skin) {
    const w = BottleGeom.width;
    const h = BottleGeom.height;
    switch (skin) {
      case BottleSkin.potion:
        // 목과 몸통이 만나는 곳의 금테 두 줄 + 별 무늬
        for (final y in [116.0, 121.0]) {
          final r = Rect.fromCenter(center: Offset(w / 2, y), width: 19, height: 3);
          canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(1.5)), _goldPaint(r));
        }
        _sparkle(canvas, const Offset(w / 2 + 11, 140), 4.2, Colors.white.withValues(alpha: 0.75));
        _sparkle(canvas, const Offset(w / 2 - 12, 160), 2.6, Colors.white.withValues(alpha: 0.5));
      case BottleSkin.hourglass:
        // 위아래 금판과 양옆 금기둥
        for (final r in [const Rect.fromLTWH(0, 20, w, 5), const Rect.fromLTWH(0, h - 6, w, 6)]) {
          canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(2.5)), _goldPaint(r));
        }
        for (final x in [1.0, w - 4.0]) {
          final r = Rect.fromLTWH(x, 24, 3, h - 30);
          canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(1.5)), _goldPaint(r));
        }
      case BottleSkin.vase:
        // 어깨의 금테와 물결무늬
        final band = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = const Color(0xFFFFD54F).withValues(alpha: 0.85);
        final wave = Path()..moveTo(6, 92);
        for (double x = 6; x <= w - 6; x += 1) {
          wave.lineTo(x, 92 + 2.2 * math.sin((x - 6) / 44 * math.pi * 4));
        }
        canvas.drawPath(wave, band);
        canvas.drawLine(const Offset(5, 84), const Offset(w - 5, 84), band);
        canvas.drawLine(const Offset(8, 100), const Offset(w - 8, 100), band..strokeWidth = 1);
      case BottleSkin.gourd:
        // 허리에 묶은 빨간 끈과 술
        final rope = Paint()
          ..color = const Color(0xFFE53935)
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(w / 2 - 10, 103), const Offset(w / 2 + 10, 103), rope);
        canvas.drawLine(const Offset(w / 2 + 8, 104), const Offset(w / 2 + 13, 116), rope..strokeWidth = 1.6);
        canvas.drawCircle(const Offset(w / 2 + 13, 118), 2.6, Paint()..color = const Color(0xFFFFC107));
      case BottleSkin.heart:
        _sparkle(canvas, const Offset(w / 2 - 15, 140), 3.6, Colors.white.withValues(alpha: 0.7));
      case BottleSkin.star:
        _sparkle(canvas, const Offset(w / 2 + 3, 118), 3.2, Colors.white.withValues(alpha: 0.7));
      default:
        break;
    }
  }

  /// 네 갈래 반짝이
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

  /// 완성된 병의 마개. 다이아몬드 병은 황금 캡, 나머지는 코르크.
  /// [t] 0→1 동안 위에서 떨어져 '퐁' 하고 튕기며 닫힘
  static void _paintCork(Canvas canvas, _SkinShape shape, double t) {
    final e = Curves.elasticOut.transform(t.clamp(0.0, 1.0));
    final drop = -56.0 * (1 - e);
    final alpha = (t * 4).clamp(0.0, 1.0);
    final cap = shape.skin.cap;
    if (cap == CapStyle.gem || cap == CapStyle.heart || cap == CapStyle.star) {
      _paintFancyStopper(canvas, shape, cap, drop, alpha);
      return;
    }
    final golden = cap == CapStyle.golden;
    final cw = shape.rimWidth * (golden ? 0.82 : 0.66);
    final rect = Rect.fromLTWH((BottleGeom.width - cw) / 2, -13 + drop, cw, 17);
    final rr = RRect.fromRectAndCorners(
      rect,
      topLeft: const Radius.circular(5),
      topRight: const Radius.circular(5),
      bottomLeft: const Radius.circular(2),
      bottomRight: const Radius.circular(2),
    );
    canvas.save();
    canvas.drawRRect(
      rr.shift(const Offset(0, 2)),
      Paint()..color = Colors.black.withValues(alpha: 0.25 * alpha),
    );
    canvas.drawRRect(
      rr,
      Paint()
        ..shader = LinearGradient(
          colors: golden
              ? const [Color(0xFFB8860B), Color(0xFFFFE082), Color(0xFFFFC107), Color(0xFF8D6E00)]
              : const [Color(0xFF8B5A2B), Color(0xFFD9A066), Color(0xFFC08552), Color(0xFF7A4A1F)],
          stops: const [0, 0.35, 0.6, 1],
        ).createShader(rect)
        ..color = Colors.white.withValues(alpha: alpha),
    );
    if (!golden) {
      // 코르크 알갱이
      final dot = Paint()..color = const Color(0xFF6D4321).withValues(alpha: 0.55 * alpha);
      const spots = [Offset(0.2, 0.3), Offset(0.55, 0.62), Offset(0.78, 0.28), Offset(0.38, 0.8), Offset(0.66, 0.85)];
      for (final s in spots) {
        canvas.drawCircle(Offset(rect.left + rect.width * s.dx, rect.top + rect.height * s.dy), 1.1, dot);
      }
    } else {
      canvas.drawRect(
        Rect.fromLTWH(rect.left + 3, rect.top + 3, rect.width - 6, 2.5),
        Paint()..color = Colors.white.withValues(alpha: 0.7 * alpha),
      );
    }
    // 윗면 타원
    canvas.drawOval(
      Rect.fromLTWH(rect.left + 1, rect.top - 2.5, rect.width - 2, 5),
      Paint()..color = (golden ? const Color(0xFFFFF3C4) : const Color(0xFFE8BE8A)).withValues(alpha: alpha),
    );
    canvas.restore();
  }

  /// 보석·하트·별 모양 마개 (금 받침 위에 장식)
  static void _paintFancyStopper(Canvas canvas, _SkinShape shape, CapStyle cap, double drop, double alpha) {
    const cx = BottleGeom.width / 2;
    final base = Rect.fromLTWH(cx - shape.rimWidth * 0.38, -6 + drop, shape.rimWidth * 0.76, 9);
    canvas.drawRRect(
      RRect.fromRectAndRadius(base, const Radius.circular(3)),
      _goldPaint(base)..color = Colors.white.withValues(alpha: alpha),
    );
    final c = Offset(cx, -15 + drop);
    final Path top;
    final List<Color> colors;
    switch (cap) {
      case CapStyle.heart:
        top = Path()
          ..moveTo(c.dx, c.dy + 8)
          ..cubicTo(c.dx - 13, c.dy - 1, c.dx - 7, c.dy - 12, c.dx, c.dy - 5)
          ..cubicTo(c.dx + 7, c.dy - 12, c.dx + 13, c.dy - 1, c.dx, c.dy + 8)
          ..close();
        colors = const [Color(0xFFFFCDD2), Color(0xFFFF4D8D), Color(0xFFC2185B)];
      case CapStyle.star:
        top = Path();
        for (int k = 0; k < 10; k++) {
          final r = k.isEven ? 10.0 : 4.4;
          final a = -math.pi / 2 + k * math.pi / 5;
          final p = c + Offset.fromDirection(a, r);
          k == 0 ? top.moveTo(p.dx, p.dy) : top.lineTo(p.dx, p.dy);
        }
        top.close();
        colors = const [Color(0xFFFFF8E1), Color(0xFFFFD54F), Color(0xFFFF8F00)];
      default:
        // 보석: 깎인 다이아몬드 모양
        top = Path()
          ..moveTo(c.dx, c.dy + 8)
          ..lineTo(c.dx - 9, c.dy - 2)
          ..lineTo(c.dx - 5, c.dy - 8)
          ..lineTo(c.dx + 5, c.dy - 8)
          ..lineTo(c.dx + 9, c.dy - 2)
          ..close();
        colors = const [Color(0xFFE1F5FE), Color(0xFFB388FF), Color(0xFF6200EA)];
    }
    final b = top.getBounds();
    canvas.drawPath(
      top.shift(const Offset(0, 1.5)),
      Paint()..color = Colors.black.withValues(alpha: 0.25 * alpha),
    );
    canvas.drawPath(
      top,
      Paint()
        ..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors).createShader(b)
        ..color = Colors.white.withValues(alpha: alpha),
    );
    canvas.drawPath(
      top,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = Colors.white.withValues(alpha: 0.7 * alpha),
    );
    _sparkle(canvas, Offset(b.left + b.width * 0.35, b.top + b.height * 0.35), 2.4,
        Colors.white.withValues(alpha: 0.9 * alpha));
  }

  /// 붓는 쪽 입구 끝의 캔버스 좌표
  static Offset lipWorld(BottleSkin skin, Offset topLeft, double angle) {
    final local = _SkinShape.of(skin).lip(angle >= 0);
    final r = local - BottleGeom.center;
    final rotated = Offset(
      r.dx * math.cos(angle) - r.dy * math.sin(angle),
      r.dx * math.sin(angle) + r.dy * math.cos(angle),
    );
    return topLeft + BottleGeom.center + rotated;
  }

  /// 기울였을 때 입구 끝이 [lip] 에 오게 하는 병 상자 왼쪽 위 좌표
  static Offset topLeftForLip(BottleSkin skin, Offset lip, double angle) {
    final local = _SkinShape.of(skin).lip(angle >= 0);
    final r = local - BottleGeom.center;
    final rotated = Offset(
      r.dx * math.cos(angle) - r.dy * math.sin(angle),
      r.dx * math.sin(angle) + r.dy * math.cos(angle),
    );
    return lip - rotated - BottleGeom.center;
  }

  /// 똑바로 선 병에서 [units] 칸만큼 찼을 때 수면 y (병 기준)
  static double surfaceY(BottleSkin skin, double units) {
    final shape = _SkinShape.of(skin);
    return _levelY(shape.innerPoly, units * shape.unitArea);
  }
}

/// 게임판·상점 미리보기용 병 위젯
class BottleView extends StatelessWidget {
  final BottleSkin skin;
  final List<WaterSegment> segments;
  final bool selected;
  final bool completed;
  final double corkT;

  const BottleView({
    super.key,
    required this.skin,
    required this.segments,
    this.selected = false,
    this.completed = false,
    this.corkT = 1,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: BottleGeom.size,
      painter: _BottleViewPainter(this),
    );
  }
}

class _BottleViewPainter extends CustomPainter {
  final BottleView v;
  _BottleViewPainter(this.v);

  @override
  void paint(Canvas canvas, Size size) {
    BottleRenderer.paint(
      canvas,
      skin: v.skin,
      topLeft: Offset.zero,
      segments: v.segments,
      selected: v.selected,
      completed: v.completed,
      corkT: v.corkT,
    );
  }

  @override
  bool shouldRepaint(covariant _BottleViewPainter old) => true;
}

/// 붓는 중인 병(포물선 이동·60도 기울기)과 물줄기
class PourPainter extends CustomPainter {
  final BottleSkin skin;
  final Offset topLeft;
  final double angle;
  final List<WaterSegment> segments;
  final bool streamOn;
  final Offset? streamFrom;
  final double streamToX;
  final double streamToY;
  final int streamColor;
  final double progress; // 붓기 진행 0..1

  PourPainter({
    required this.skin,
    required this.topLeft,
    required this.angle,
    required this.segments,
    required this.streamOn,
    required this.streamFrom,
    required this.streamToX,
    required this.streamToY,
    required this.streamColor,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (streamOn && streamFrom != null) {
      _paintStream(canvas);
    }
    BottleRenderer.paint(
      canvas,
      skin: skin,
      topLeft: topLeft,
      angle: angle,
      segments: segments,
      selected: true,
    );
  }

  void _paintStream(Canvas canvas) {
    final from = streamFrom!;
    // 처음엔 아래로 자라고, 끝날 땐 위에서부터 끊김
    final grow = (progress / 0.15).clamp(0.0, 1.0);
    final cut = ((progress - 0.85) / 0.15).clamp(0.0, 1.0);
    final end = Offset(streamToX, streamToY);
    final ctrl = Offset(from.dx + (end.dx - from.dx) * 0.15, from.dy + 6);
    Offset at(double t) {
      final a = Offset.lerp(from, ctrl, t)!;
      final b = Offset.lerp(ctrl, end, t)!;
      return Offset.lerp(a, b, t)!;
    }

    final c = waterColor(streamColor);
    final path = Path();
    const steps = 18;
    for (int k = 0; k <= steps; k++) {
      final t = cut + (grow - cut) * k / steps;
      final p = at(t);
      if (k == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    if (grow <= cut) return;
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 7
        ..color = _shade(c, -0.08),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2
        ..color = Colors.white.withValues(alpha: 0.35),
    );
    // 수면에 닿는 물보라
    if (grow >= 1 && cut == 0) {
      final splash = Paint()..color = _shade(c, 0.2).withValues(alpha: 0.8);
      final wobble = math.sin(progress * 60) * 2;
      canvas.drawCircle(end.translate(-7 + wobble, -3), 2.6, splash);
      canvas.drawCircle(end.translate(7 - wobble, -4), 2.2, splash);
      canvas.drawCircle(end.translate(0, -7 + wobble), 1.6, splash);
    }
  }

  @override
  bool shouldRepaint(covariant PourPainter old) => true;
}

/// 병 완성·클리어 때 터지는 반짝이 파티클
class Particle {
  final Offset origin;
  final Offset velocity;
  final Color color;
  final double size;
  final bool star;
  final double spin;
  Particle(this.origin, this.velocity, this.color, this.size, this.star, this.spin);
}

class ParticleBurst {
  final List<Particle> particles;
  final Duration start;
  final Duration life;
  ParticleBurst(this.particles, this.start, this.life);

  static ParticleBurst around(
    Offset center,
    Color baseColor,
    Duration start, {
    int count = 26,
    double speed = 220,
    Duration life = const Duration(milliseconds: 950),
    int seed = 0,
  }) {
    final r = math.Random(seed);
    const golds = [Color(0xFFFFE082), Color(0xFFFFD54F), Color(0xFFFFFFFF)];
    return ParticleBurst([
      for (int i = 0; i < count; i++)
        Particle(
          center,
          Offset.fromDirection(r.nextDouble() * math.pi * 2, speed * (0.35 + r.nextDouble() * 0.75)) +
              const Offset(0, -80),
          i.isEven ? golds[r.nextInt(golds.length)] : _shade(baseColor, 0.15),
          2 + r.nextDouble() * 3.5,
          r.nextBool(),
          r.nextDouble() * 10,
        ),
    ], start, life);
  }
}

class ParticlePainter extends CustomPainter {
  final List<ParticleBurst> bursts;
  final Duration now;
  ParticlePainter(this.bursts, this.now);

  @override
  void paint(Canvas canvas, Size size) {
    for (final b in bursts) {
      final t = (now - b.start).inMicroseconds / b.life.inMicroseconds;
      if (t < 0 || t > 1) continue;
      final secs = t * b.life.inMicroseconds / 1e6;
      for (final p in b.particles) {
        final pos = p.origin + p.velocity * secs + Offset(0, 320 * secs * secs);
        final alpha = (1 - t) * (1 - t);
        final paint = Paint()..color = p.color.withValues(alpha: alpha);
        if (p.star) {
          _star(canvas, pos, p.size * 1.4, p.spin * secs, paint);
        } else {
          canvas.drawCircle(pos, p.size * (1 - t * 0.4), paint);
        }
      }
    }
  }

  void _star(Canvas canvas, Offset c, double r, double rot, Paint paint) {
    final path = Path();
    for (int k = 0; k < 8; k++) {
      final rr = k.isEven ? r : r * 0.4;
      final a = rot + k * math.pi / 4;
      final p = c + Offset.fromDirection(a, rr);
      if (k == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant ParticlePainter old) => true;
}
