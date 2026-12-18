import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import '../models/bottle_model.dart';
import '../models/cosmetics.dart';
import 'pour_trail.dart';
import 'skin_aura.dart';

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

  /// 7차 유리 광택: 병 안쪽 왼쪽 벽을 따라 휘는 긴 반사광, 그 옆 가는 반사광, 오른쪽 벽 빛
  /// 8차: 모래시계 병은 허리에서 반사광이 엇갈려 선처럼 보여서, 위·아래 방에 따로 짧게 그림
  bool get _waisted => skin == BottleSkin.hourglass;
  late final Path glossMain = _waisted
      ? (Path()
        ..addPath(_edgeStrip(left: true, from: 3.2, to: 7.4, yFrom: 34, taper: 1, yEnd: 80), Offset.zero)
        ..addPath(_edgeStrip(left: true, from: 3.2, to: 7.4, yFrom: 118, taper: 1, yEnd: 160), Offset.zero))
      : _edgeStrip(left: true, from: 3.2, to: 8.6, yFrom: BottleGeom.rimH + 6, taper: 0.78);
  late final Path glossThin =
      _waisted ? Path() : _edgeStrip(left: true, from: 10.4, to: 11.8, yFrom: BottleGeom.rimH + 16, taper: 0.5);
  late final Path rimLight = _waisted
      ? (Path()
        ..addPath(_edgeStrip(left: false, from: 1.2, to: 3.0, yFrom: 36, taper: 1, yEnd: 82), Offset.zero)
        ..addPath(_edgeStrip(left: false, from: 1.2, to: 3.0, yFrom: 116, taper: 1, yEnd: 162), Offset.zero))
      : _edgeStrip(left: false, from: 1.2, to: 3.4, yFrom: BottleGeom.rimH + 10, taper: 0.9);

  /// 안쪽 벽에서 [from]~[to] 만큼 들어온 띠 (병 모양대로 휨). [taper] 는 위에서부터 띠가 이어지는 비율
  Path _edgeStrip(
      {required bool left,
      required double from,
      required double to,
      required double yFrom,
      required double taper,
      double? yEnd}) {
    final b = inner.getBounds();
    final yTo = yEnd ?? yFrom + (b.bottom - 6 - yFrom) * taper;
    final a = <Offset>[], c = <Offset>[];
    for (double y = yFrom; y <= yTo; y += 2) {
      final ch = _chord(innerPoly, y);
      if (ch == null) continue;
      final (x0, x1) = ch;
      final wdt = x1 - x0;
      // 위아래 끝은 가늘게
      final u = (y - yFrom) / math.max(1, yTo - yFrom);
      final k = math.sin(math.pi * u.clamp(0.0, 1.0)).clamp(0.15, 1.0);
      final f = math.min(from, wdt * 0.25), t = math.min(to, wdt * 0.25 + (to - from) * k);
      final mid = (f + t) / 2, half = (t - f) / 2 * k;
      if (left) {
        a.add(Offset(x0 + mid - half, y));
        c.add(Offset(x0 + mid + half, y));
      } else {
        a.add(Offset(x1 - mid + half, y));
        c.add(Offset(x1 - mid - half, y));
      }
    }
    final path = Path();
    if (a.length < 2) return path;
    path.moveTo(a.first.dx, a.first.dy);
    for (final q in a.skip(1)) {
      path.lineTo(q.dx, q.dy);
    }
    for (final q in c.reversed) {
      path.lineTo(q.dx, q.dy);
    }
    return path..close();
  }

  /// 4칸이 가득 찼을 때의 수면 높이 (하트·별 병은 몸통 위 목 일부까지만)
  double get fillTop => switch (skin) {
        BottleSkin.heart => 70,
        BottleSkin.star => 60,
        BottleSkin.potion => 104,
        BottleSkin.gourd => 64,
        BottleSkin.vase => 40,
        // 12차: 목이 긴 병은 몸통 위까지만 채워 색이 잘 보이게
        BottleSkin.snowman => 44,
        BottleSkin.pumpkin => 100,
        BottleSkin.moon => 84,
        BottleSkin.planet => 70,
        BottleSkin.perfume => 36,
        _ => BottleGeom.fillTopY,
      };
  final Map<String, List<double>> _uprightCache = {};

  _SkinShape(this.skin);

  /// 입구 테두리 폭
  double get rimWidth => switch (skin) {
        BottleSkin.tube => BottleGeom.width,
        BottleSkin.flask => 40,
        BottleSkin.diamond => 40,
        BottleSkin.heart => 30,
        BottleSkin.star => 32,
        BottleSkin.drop => 30,
        BottleSkin.gourd => 22,
        BottleSkin.vase => 28,
        BottleSkin.potion => 28,
        BottleSkin.hourglass => 34,
        BottleSkin.bell => 30,
        BottleSkin.lantern => 28,
        BottleSkin.rocket => 28,
        BottleSkin.crystal => 30,
        BottleSkin.pear => 24,
        BottleSkin.milk => 28,
        BottleSkin.cloud => 28,
        BottleSkin.snowman => 24,
        BottleSkin.tower => 28,
        BottleSkin.pumpkin => 22,
        BottleSkin.perfume => 20,
        BottleSkin.moon => 26,
        BottleSkin.phoenix => 26,
        BottleSkin.planet => 26,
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
        final nl = w / 2 - 15.5 + i, nr = w / 2 + 15.5 - i;
        const neckBottom = 62.0;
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
        final nl = w / 2 - 12 + i, nr = w / 2 + 12 - i;
        final rr = 15.5 - i;
        const cxL = w / 2 - 12.5, cxR = w / 2 + 12.5;
        final tipY = h - 2 - i * 1.7;
        final lobeY = h - 2 - 60.0;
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
        // 7차: 짧은 목 + 넓게 벌어지는 어깨 + 아래로 큰 오각별 (별 모양으로 깎은 향수병)
        final nl = w / 2 - 13 + i, nr = w / 2 + 13 - i;
        final rx = 28.0 - i * 1.3, ry = 48.0 - i * 1.5;
        const inner = 0.76;
        final cy = h - 2 - 46.0;
        Offset pt(double deg, double k) {
          final a = deg * math.pi / 180;
          return Offset(w / 2 + rx * k * math.cos(a), cy + ry * k * math.sin(a));
        }
        const neckEnd = 40.0;
        final shoulderL = pt(234, 1);
        final path = Path()
          ..moveTo(nl, top)
          ..lineTo(nl, neckEnd)
          ..quadraticBezierTo(nl, neckEnd + 14, (nl + shoulderL.dx) / 2 - 2, (neckEnd + shoulderL.dy) / 2 + 4)
          ..lineTo(shoulderL.dx, shoulderL.dy);
        // 왼쪽 위 꼭짓점부터 화면 기준 반시계로 별 아래쪽 외곽
        const seq = [198.0, 162.0, 126.0, 90.0, 54.0, 18.0, 342.0, 306.0];
        for (int k = 0; k < seq.length; k++) {
          final q = pt(seq[k], k.isEven ? inner : 1);
          path.lineTo(q.dx, q.dy);
        }
        final shoulderR = pt(306, 1);
        path
          ..lineTo((nr + shoulderR.dx) / 2 + 2, (neckEnd + shoulderR.dy) / 2 + 4)
          ..quadraticBezierTo(nr, neckEnd + 14, nr, neckEnd)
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
          final up = math.sqrt(math.max(0.0, 22 * 22 - (y - 80) * (y - 80)));
          final low = math.sqrt(math.max(0.0, 26 * 26 - (y - 147) * (y - 147)));
          const link = 15.0;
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
          // 8차: 목을 넓히고 몸통을 세로로 긴 큰 구슬로 (좁은 목에 물이 갇혀 색이 안 보이던 문제)
          final dy = (y - 136) / 38;
          final ball = 27 * math.sqrt(math.max(0.0, 1 - dy * dy));
          return math.max(11.0, ball);
        }, top, h - 3, i);
      case BottleSkin.hourglass:
        // 모래시계: 위아래 두 방 + 가운데 잘록한 허리
        return _revolve((y) {
          if (y < 22) return 14.0;
          if (y < 30) return 14 + 12 * Curves.easeOut.transform((y - 22) / 8);
          if (y < 98) {
            final u = (y - 30) / 68;
            return 12 + 14 * math.pow(1 - u * u, 0.9).toDouble();
          }
          if (y < 168) {
            final u = (168 - y) / 70;
            return 12 + 14 * math.pow(1 - u * u, 0.9).toDouble();
          }
          return 26 - 3 * Curves.easeIn.transform((y - 168) / 8);
        }, top, h - 2, i);
      case BottleSkin.bell:
        // 10차: 종 병. 가는 목에서 아래로 갈수록 넓게 퍼지는 종 모양
        return _revolve((y) {
          if (y < 26) return 14.0;
          final u = ((y - 26) / 146).clamp(0.0, 1.0);
          return 14 + 15 * math.pow(u, 0.72).toDouble();
        }, top, h - 2, i);
      case BottleSkin.lantern:
        // 10차: 등불 병. 짧은 목 + 둥근 어깨 + 살짝 배부른 통 + 둥근 바닥
        return _revolve((y) {
          if (y < 24) return 13.0;
          if (y < 42) return 13 + 14 * math.sin(math.pi / 2 * (y - 24) / 18);
          if (y < 162) return 27 + 1.2 * math.sin(math.pi * (y - 42) / 120);
          final u = (y - 162) / 14;
          return 27 - 9 * u * u;
        }, top, h - 2, i);
      case BottleSkin.rocket:
        // 10차: 로켓 병. 원통 몸통 + 아래쪽에 퍼지는 날개
        return _revolve((y) {
          if (y < 24) return 13.0;
          if (y < 52) return 13 + 9 * Curves.easeOut.transform((y - 24) / 28);
          if (y < 136) return 22.0;
          if (y < 168) return 22 + 7 * Curves.easeIn.transform((y - 136) / 32);
          return 29.0;
        }, top, h - 2, i);
      case BottleSkin.crystal:
        // 10차: 크리스탈 병. 깎은 보석처럼 각진 어깨와 바닥
        return _revolve((y) {
          if (y < 26) return 13.0;
          if (y < 46) return 13 + 14 * (y - 26) / 20;
          if (y < 140) return 27.0;
          if (y < 166) return 27 - 9 * (y - 140) / 26;
          return 18 - 6 * (y - 166) / 10;
        }, top, h - 2, i);
      case BottleSkin.pear:
        // 12차: 서양배. 가는 목 + 살짝 부푼 윗부분 + 크고 둥근 아랫부분
        return _revolve((y) {
          if (y < 30) return 11.0;
          final up = 11 + 9 * math.sin(math.pi / 2 * ((y - 30) / 58).clamp(0.0, 1.0));
          final low = math.sqrt(math.max(0.0, 27 * 27 - (y - 145) * (y - 145)));
          return math.max(up * (y > 150 ? 0 : 1), low).clamp(1.5, 30.0);
        }, top, h - 6, i);
      case BottleSkin.milk:
        // 12차: 우유병. 둥근 어깨 + 곧은 몸통 + 둥근 바닥
        return _revolve((y) {
          if (y < 30) return 13.0;
          if (y < 52) return 13 + 12 * Curves.easeInOut.transform((y - 30) / 22);
          if (y < 166) return 25.0;
          final u = (y - 166) / 10;
          return 25 - 5 * u * u;
        }, top, h - 2, i);
      case BottleSkin.cloud:
        // 12차: 구름 병. 몽글몽글한 옆선
        return _revolve((y) {
          if (y < 28) return 13.0;
          if (y < 44) return 13 + 9 * Curves.easeOut.transform((y - 28) / 16);
          final bump = 4.5 * math.sin(math.pi * ((y - 44) / 22)).abs();
          if (y < 166) return 21.5 + bump;
          final u = (y - 166) / 10;
          return 21.5 + bump * (1 - u) - 5 * u * u;
        }, top, h - 2, i);
      case BottleSkin.snowman:
        // 12차: 눈사람 병. 작은 머리, 가운데 몸, 큰 아래 몸
        return _revolve((y) {
          double ball(double cy, double r) => math.sqrt(math.max(0.0, r * r - (y - cy) * (y - cy)));
          if (y < 34) return 11.0;
          return math.max(12.0, math.max(ball(54, 17), math.max(ball(96, 21.5), ball(146, 27))));
        }, top, h - 5, i);
      case BottleSkin.tower:
        // 12차: 성탑 병. 넓은 성벽 머리 + 한 단 좁아지는 탑 몸통
        return _revolve((y) {
          if (y < 26) return 13.0;
          if (y < 31) return 13 + 14 * Curves.easeOut.transform((y - 26) / 5);
          if (y < 48) return 27.0;
          if (y < 54) return 27 - 4 * Curves.easeInOut.transform((y - 48) / 6);
          return 23 + 3 * (y - 54) / 122;
        }, top, h - 2, i);
      case BottleSkin.pumpkin:
        // 12차: 호박 병. 꼭지 같은 목 + 넓적하고 둥근 몸
        return _revolve((y) {
          final dy = (y - 137) / 40;
          return math.max(10.0, 27.5 * math.pow(math.max(0.0, 1 - dy * dy), 0.42).toDouble());
        }, top, h - 2, i);
      case BottleSkin.perfume:
        // 12차: 향수병. 아주 가는 목 + 넓고 평평한 어깨 + 모서리를 깎은 네모 몸통
        return _revolve((y) {
          if (y < 30) return 9.0;
          if (y < 40) return 9 + 18 * Curves.easeOut.transform((y - 30) / 10);
          if (y < 160) return 27.0;
          return 27 - 6 * (y - 160) / 16;
        }, top, h - 2, i);
      case BottleSkin.moon:
        // 12차: 달빛 병. 긴 목 + 둥근 달 같은 몸
        // 아래가 평평하고 위가 둥근 반달 지붕 모양
        return _revolve((y) {
          final dy = (176 - y) / 98;
          final dome = 27 * math.sqrt(math.max(0.0, 1 - dy * dy));
          final foot = y > 170 ? 4 * math.pow((y - 170) / 6, 2).toDouble() : 0.0;
          return math.max(12.0, dome - foot);
        }, top, h - 2, i);
      case BottleSkin.phoenix:
        // 12차: 불사조 병. 불꽃처럼 일렁이며 아래로 넓어지는 몸
        return _revolve((y) {
          if (y < 26) return 13.0;
          final u = ((y - 26) / 150).clamp(0.0, 1.0);
          final flame = 13 + 13 * math.pow(u, 0.55).toDouble() + 2.6 * math.sin(u * math.pi * 5) * (1 - u);
          if (y < 164) return flame;
          final v = (y - 164) / 12;
          return flame - 7 * v * v;
        }, top, h - 2, i);
      case BottleSkin.planet:
        // 12차: 행성 구슬병. 긴 목 + 큰 구슬 몸
        return _revolve((y) {
          final dy = (y - 124) / 52;
          return math.max(12.0, 27.5 * math.sqrt(math.max(0.0, 1 - dy * dy)));
        }, top, h - 3, i);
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
  /// 병 바깥 모양 (얼음·자물쇠 덮개를 병 모양대로 자를 때)
  static Path outerPath(BottleSkin skin) => _SkinShape.of(skin).outer;

  /// 8차: 똑바로 선 병 안쪽의 [y] 높이 폭 (물 색이 잘 보이는지 점검용)
  static double innerWidthAt(BottleSkin skin, double y) {
    final ch = _chord(_SkinShape.of(skin).innerPoly, y);
    return ch == null ? 0 : ch.$2 - ch.$1;
  }

  /// 입구 테두리 폭 (8차 뚜껑·깔때기 그리기용)
  static double rimWidth(BottleSkin skin) => _SkinShape.of(skin).rimWidth;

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
    double ripple = 0,
    double ripplePhase = 0,
    CapStyle? cap,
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
    // 유리 몸통: 가장자리는 두껍게 빛나고 가운데는 투명한 원통 유리
    canvas.drawPath(
      shape.outer,
      Paint()
        ..shader = LinearGradient(
          colors: [
            const Color(0xFFE0F2FE).withValues(alpha: 0.30),
            Colors.white.withValues(alpha: 0.07),
            Colors.white.withValues(alpha: 0.02),
            Colors.white.withValues(alpha: 0.05),
            const Color(0xFFC7D2FE).withValues(alpha: 0.28),
          ],
          stops: const [0, 0.18, 0.5, 0.8, 1],
        ).createShader(bounds),
    );
    // 안쪽 벽 그림자 (유리 두께가 보이도록)
    canvas.save();
    canvas.clipPath(shape.inner);
    canvas.drawPath(
      shape.inner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = const Color(0xFF0F172A).withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    // 뒷벽에 비친 흐린 빛
    canvas.drawPath(shape.rimLight.shift(const Offset(-2, 0)), Paint()..color = Colors.white.withValues(alpha: 0.10));
    canvas.restore();
    canvas.restore();

    // 2) 액체 (항상 수평 수면, 캔버스 좌표에서 계산)
    if (segments.isNotEmpty) {
      _paintLiquid(canvas, shape, matrix, topLeft, angle, segments, ripple: ripple, phase: ripplePhase);
    }

    // 3) 유리 앞면: 반사광, 테두리, 입구, 마개
    canvas.save();
    canvas.transform(matrix.storage);
    _paintGlassFront(canvas, shape, selected);
    if (completed) _paintCork(canvas, shape, corkT, cap ?? skin.cap);
    canvas.restore();
  }

  static void _paintLiquid(
    Canvas canvas,
    _SkinShape shape,
    Matrix4 matrix,
    Offset topLeft,
    double angle,
    List<WaterSegment> segments, {
    double ripple = 0,
    double phase = 0,
  }) {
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
    // 층 경계를 부드럽게: 아래·위 색이 3px 정도 섞이고, 경계에 얇은 빛
    for (int k = 1; k < segments.length; k++) {
      final y = levels[k - 1];
      if (segments[k].color == segments[k - 1].color) continue;
      final below = waterColor(segments[k - 1].color), above = waterColor(segments[k].color);
      final band = Rect.fromLTRB(minX - 2, y - 3.2, maxX + 2, y + 3.2);
      canvas.drawRect(
        band,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_shade(above, -0.04), Color.lerp(above, below, 0.5)!, _shade(below, 0.06)],
          ).createShader(band),
      );
      canvas.drawLine(
        Offset(minX, y - 0.4),
        Offset(maxX, y - 0.4),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.16)
          ..strokeWidth = 0.9,
      );
    }
    // 액체 전체 원통 음영: 양 끝은 짙게, 왼쪽 가운데는 밝게 (빛이 왼쪽 위에서)
    final liquidRect = Rect.fromLTRB(minX, levels.last, maxX, maxY);
    if (liquidRect.height > 0.5) {
      canvas.drawRect(
        liquidRect,
        Paint()
          ..shader = LinearGradient(
            colors: [
              Colors.black.withValues(alpha: 0.34),
              Colors.black.withValues(alpha: 0.04),
              Colors.white.withValues(alpha: 0.12),
              Colors.transparent,
              Colors.black.withValues(alpha: 0.10),
              Colors.black.withValues(alpha: 0.40),
            ],
            stops: const [0, 0.16, 0.34, 0.55, 0.8, 1],
          ).createShader(liquidRect),
      );
      if (angle == 0) {
        final w = maxX - minX;
        // 굴절 빛: 오른쪽 안쪽에 밝은 세로 띠 (빛이 물을 통과해 모인 자리)
        final band = Rect.fromLTRB(minX + w * 0.66, liquidRect.top + 3, minX + w * 0.84, maxY - 4);
        if (band.height > 4) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(band, Radius.circular(band.width / 2)),
            Paint()
              ..shader = LinearGradient(
                colors: [
                  Colors.white.withValues(alpha: 0),
                  Colors.white.withValues(alpha: 0.16),
                  Colors.white.withValues(alpha: 0)
                ],
              ).createShader(band)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
          );
        }
        // 바닥에 모인 빛 (커스틱)
        final caustic = Rect.fromCenter(center: Offset(minX + w * 0.55, maxY - 7), width: w * 0.62, height: 10);
        canvas.drawOval(
          caustic,
          Paint()
            ..shader = RadialGradient(colors: [
              Colors.white.withValues(alpha: 0.28),
              Colors.white.withValues(alpha: 0),
            ]).createShader(caustic),
        );
        // 물속 작은 공기 방울 (병마다 위치가 다르고, 물을 받을 땐 천천히 올라감)
        var seed = segments.length * 31 + (liquidRect.height * 7).round();
        for (final sg in segments) {
          seed = seed * 17 + sg.color + 3;
        }
        final rnd = math.Random(seed);
        final count = 2 + rnd.nextInt(3);
        for (int b = 0; b < count; b++) {
          final bx = minX + w * (0.25 + 0.55 * rnd.nextDouble());
          final r = 0.9 + 1.4 * rnd.nextDouble();
          final span = liquidRect.height - 10;
          if (span < 6) break;
          final rise = ripple > 0.01 ? (phase * (18 + 10 * rnd.nextDouble())) % span : 0.0;
          final by = maxY - 5 - ((rnd.nextDouble() * span + rise) % span);
          final bubble = Offset(bx, by);
          canvas.drawCircle(bubble, r, Paint()..color = Colors.white.withValues(alpha: 0.12));
          canvas.drawCircle(
            bubble,
            r,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 0.7
              ..color = Colors.white.withValues(alpha: 0.55),
          );
          canvas.drawCircle(
              bubble + Offset(-r * 0.35, -r * 0.35), r * 0.3, Paint()..color = Colors.white.withValues(alpha: 0.8));
        }
      }
    }

    // 맨 위 수면의 입체 타원 (메니스커스)
    final topY = levels.last;
    final chord = _chord(poly, topY);
    if (chord != null) {
      final (x0, x1) = chord;
      final wdt = x1 - x0;
      // 물을 받는 중: 수면이 출렁이고 물결이 퍼짐
      final rip = angle == 0 ? ripple.clamp(0.0, 1.0) : 0.0;
      if (rip > 0.01 && wdt > 6) {
        final amp = 2.6 * rip;
        final topColor = waterColor(segments.last.color);
        final wave = Path()..moveTo(x0 - 2, topY + 3);
        for (double x = x0 - 2; x <= x1 + 2; x += 2) {
          final k = (x - x0) / wdt;
          final h = 0.5 +
              0.5 * (0.6 * math.sin(k * math.pi * 3 + phase * 9) + 0.4 * math.sin(k * math.pi * 5.2 - phase * 13));
          wave.lineTo(x, topY - amp * h);
        }
        wave
          ..lineTo(x1 + 2, topY + 3)
          ..close();
        canvas.drawPath(wave, Paint()..color = _shade(topColor, 0.10));
      }
      if (wdt > 6) {
        final ovalH = math.min(9.0, wdt * 0.24);
        final lift = rip > 0.01 ? 1.3 * rip * (1 + math.sin(phase * 11)) : 0.0;
        final oval = Rect.fromCenter(center: Offset((x0 + x1) / 2, topY - lift), width: wdt, height: ovalH);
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
        // 물이 떨어지는 자리에서 퍼지는 동그란 물결
        if (rip > 0.01) {
          for (int i = 0; i < 2; i++) {
            final r = (phase * 1.6 + i * 0.5) % 1.0;
            canvas.drawOval(
              Rect.fromCenter(center: oval.center, width: wdt * (0.25 + 0.7 * r), height: ovalH * (0.25 + 0.7 * r)),
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.1
                ..color = Colors.white.withValues(alpha: 0.45 * rip * (1 - r)),
            );
          }
        }
      }
    }
    canvas.restore();
  }

  static void _paintGlassFront(Canvas canvas, _SkinShape shape, bool selected) {
    final outer = shape.outer;
    final b = outer.getBounds();

    canvas.save();
    canvas.clipPath(outer);
    // 왼쪽 벽을 따라 휘는 긴 반사광 (병 모양대로), 바로 옆 가는 반사광
    canvas.drawPath(
      shape.glossMain,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.85),
            Colors.white.withValues(alpha: 0.45),
            Colors.white.withValues(alpha: 0.0),
          ],
          stops: const [0, 0.45, 1],
        ).createShader(b),
    );
    canvas.drawPath(shape.glossThin, Paint()..color = Colors.white.withValues(alpha: 0.32));
    // 오른쪽 벽 가장자리 빛 (뒤에서 돌아 나오는 빛)
    canvas.drawPath(
      shape.rimLight,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFFBAE6FD).withValues(alpha: 0.10),
            const Color(0xFFE0E7FF).withValues(alpha: 0.55),
            const Color(0xFFBAE6FD).withValues(alpha: 0.15),
          ],
        ).createShader(b),
    );
    // 어깨 쪽 반짝 점 (반질반질한 광택)
    final glint = Offset(b.left + b.width * 0.3, shape.fillTop + 14);
    canvas.drawOval(
      Rect.fromCenter(center: glint, width: 7, height: 11),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6),
    );
    canvas.drawCircle(glint + const Offset(0.5, -1.5), 1.3, Paint()..color = Colors.white);
    // 두꺼운 유리 바닥: 아래로 둥근 반사
    final base = Rect.fromCenter(center: Offset(b.center.dx, b.bottom - 5), width: b.width * 0.62, height: 7);
    canvas.drawArc(
      base,
      0.15,
      math.pi - 0.3,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.38),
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

    // 유리 두께감: 안쪽 벽 선 (밝은 선 + 그 안쪽의 짙은 선 = 굴절된 유리 가장자리)
    canvas.drawPath(
      shape.inner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = Colors.white.withValues(alpha: 0.22),
    );
    canvas.drawPath(
      shape.inner.shift(const Offset(0, 0.3)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.6
        ..color = const Color(0xFF1E293B).withValues(alpha: 0.30),
    );
    // 유리 바깥 테두리 (양옆 가장자리가 밝게, 아래는 살짝 푸르게)
    canvas.drawPath(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..shader = selected
            ? null
            : LinearGradient(
                colors: [
                  Colors.white.withValues(alpha: 0.95),
                  Colors.white.withValues(alpha: 0.42),
                  const Color(0xFFE0E7FF).withValues(alpha: 0.30),
                  const Color(0xFFA5B4FC).withValues(alpha: 0.85),
                ],
                stops: const [0, 0.3, 0.7, 1],
              ).createShader(b)
        ..color = selected ? const Color(0xFFFFE082) : Colors.white,
    );

    // 입체 유리 입구(림): 둥글게 말린 두꺼운 유리 테
    final rw = shape.rimWidth + 3;
    final rim = RRect.fromRectAndRadius(
      Rect.fromLTWH((BottleGeom.width - rw) / 2, -0.5, rw, BottleGeom.rimH + 1.5),
      const Radius.circular(6),
    );
    canvas.drawRRect(
      rim.shift(const Offset(0, 1.6)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
    );
    canvas.drawRRect(
      rim,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: selected
              ? const [Color(0xFFFFFDE7), Color(0xFFFFD54F), Color(0xFFB8860B)]
              : const [Color(0xFFFFFFFF), Color(0xFFE2E8F0), Color(0xFF94A3B8), Color(0xFFCBD5E1)],
          stops: selected ? null : const [0, 0.35, 0.8, 1],
        ).createShader(rim.outerRect),
    );
    // 림 위쪽 하이라이트 줄
    canvas.drawLine(
      Offset((BottleGeom.width - rw) / 2 + 5, 1.6),
      Offset((BottleGeom.width + rw) / 2 - 9, 1.6),
      Paint()
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.95),
    );
    // 입구 안쪽 구멍
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH((BottleGeom.width - rw) / 2 + 4.5, 3, rw - 9, 3.5),
        const Radius.circular(2),
      ),
      Paint()..color = const Color(0xFF0F172A).withValues(alpha: 0.42),
    );
  }

  static const _gold = [Color(0xFF8D6E00), Color(0xFFFFE082), Color(0xFFFFC107), Color(0xFF8D6E00)];

  static Paint _goldPaint(Rect r) =>
      Paint()..shader = const LinearGradient(colors: _gold, stops: [0, 0.4, 0.7, 1]).createShader(r);

  /// 병마다 다른 장식 (금테, 끈, 반짝이 무늬)
  static void _paintDecor(Canvas canvas, BottleSkin skin) {
    const w = BottleGeom.width;
    switch (skin) {
      case BottleSkin.potion:
        // 목과 몸통이 만나는 곳의 금테 두 줄 + 별 무늬
        for (final y in [95.0, 100.0]) {
          final r = Rect.fromCenter(center: Offset(w / 2, y), width: 27, height: 3);
          canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(1.5)), _goldPaint(r));
        }
        _sparkle(canvas, const Offset(w / 2 + 11, 140), 4.2, Colors.white.withValues(alpha: 0.75));
        _sparkle(canvas, const Offset(w / 2 - 12, 160), 2.6, Colors.white.withValues(alpha: 0.5));
      case BottleSkin.hourglass:
        // 8차: 장식 선 없이 유리 외곽선만 (금판·금기둥 뺌)
        break;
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
        canvas.drawLine(const Offset(w / 2 - 15, 111), const Offset(w / 2 + 15, 111), rope);
        canvas.drawLine(const Offset(w / 2 + 13, 112), const Offset(w / 2 + 18, 124), rope..strokeWidth = 1.6);
        canvas.drawCircle(const Offset(w / 2 + 18, 126), 2.6, Paint()..color = const Color(0xFFFFC107));
      case BottleSkin.heart:
        _sparkle(canvas, const Offset(w / 2 - 15, 140), 3.6, Colors.white.withValues(alpha: 0.7));
      case BottleSkin.star:
        _sparkle(canvas, const Offset(w / 2 + 3, 118), 3.2, Colors.white.withValues(alpha: 0.7));
      case BottleSkin.bell:
        // 종 아래 금테
        final r = Rect.fromCenter(center: const Offset(w / 2, 171), width: 50, height: 3);
        canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(1.5)), _goldPaint(r));
        _sparkle(canvas, const Offset(w / 2 + 12, 128), 3.0, Colors.white.withValues(alpha: 0.6));
      case BottleSkin.lantern:
        // 등불 틀: 위아래 금테
        for (final y in [41.0, 165.0]) {
          final r = Rect.fromCenter(center: Offset(w / 2, y), width: y < 100 ? 50 : 48, height: 3.2);
          canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(1.6)), _goldPaint(r));
        }
      case BottleSkin.rocket:
        // 날개 쪽 빨간 띠와 작은 창 테두리
        final band = Rect.fromCenter(center: const Offset(w / 2, 150), width: 50, height: 3);
        canvas.drawRRect(RRect.fromRectAndRadius(band, const Radius.circular(1.5)),
            Paint()..color = const Color(0xFFEF4444).withValues(alpha: 0.85));
        _sparkle(canvas, const Offset(w / 2 - 10, 70), 2.8, Colors.white.withValues(alpha: 0.6));
      case BottleSkin.crystal:
        _sparkle(canvas, const Offset(w / 2 + 12, 60), 4.0, Colors.white.withValues(alpha: 0.8));
        _sparkle(canvas, const Offset(w / 2 - 13, 150), 2.8, Colors.white.withValues(alpha: 0.6));
      case BottleSkin.pear:
        // 꼭지와 잎사귀
        final stem = Paint()
          ..color = const Color(0xFF7C4A1E)
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(w / 2 + 8, 34), const Offset(w / 2 + 13, 28), stem);
        final leaf = Path()
          ..moveTo(w / 2 + 13, 28)
          ..quadraticBezierTo(w / 2 + 24, 20, w / 2 + 25, 30)
          ..quadraticBezierTo(w / 2 + 18, 34, w / 2 + 13, 28)
          ..close();
        canvas.drawPath(leaf, Paint()..color = const Color(0xFF22C55E).withValues(alpha: 0.9));
        _sparkle(canvas, const Offset(w / 2 - 12, 146), 3.0, Colors.white.withValues(alpha: 0.6));
      case BottleSkin.milk:
        // 하늘색 띠 두 줄
        final band = Paint()
          ..color = const Color(0xFF60A5FA).withValues(alpha: 0.75)
          ..strokeWidth = 2.2;
        canvas.drawLine(const Offset(w / 2 - 22, 70), const Offset(w / 2 + 22, 70), band);
        canvas.drawLine(const Offset(w / 2 - 22, 75), const Offset(w / 2 + 22, 75), band..strokeWidth = 1.2);
      case BottleSkin.cloud:
        _sparkle(canvas, const Offset(w / 2 + 11, 62), 3.0, Colors.white.withValues(alpha: 0.7));
        _sparkle(canvas, const Offset(w / 2 - 10, 120), 2.4, Colors.white.withValues(alpha: 0.55));
      case BottleSkin.snowman:
        // 빨간 목도리와 단추
        final scarf = RRect.fromRectAndRadius(
            Rect.fromCenter(center: const Offset(w / 2, 73), width: 28, height: 5), const Radius.circular(2.5));
        canvas.drawRRect(scarf, Paint()..color = const Color(0xFFE11D48).withValues(alpha: 0.9));
        final tail = Path()
          ..moveTo(w / 2 + 8, 74)
          ..lineTo(w / 2 + 14, 90)
          ..lineTo(w / 2 + 9, 91)
          ..lineTo(w / 2 + 5, 75)
          ..close();
        canvas.drawPath(tail, Paint()..color = const Color(0xFFBE123C).withValues(alpha: 0.9));
        for (final y in [90.0, 102.0]) {
          canvas.drawCircle(Offset(w / 2, y), 1.8, Paint()..color = const Color(0xFF1E293B).withValues(alpha: 0.6));
        }
      case BottleSkin.tower:
        // 성벽 톱니와 벽돌 줄
        final stone = Paint()..color = const Color(0xFFE2E8F0).withValues(alpha: 0.85);
        for (int k = 0; k < 5; k++) {
          canvas.drawRect(Rect.fromLTWH(w / 2 - 27 + k * 11.5, 23, 6, 7), stone);
        }
        final brick = Paint()
          ..color = Colors.white.withValues(alpha: 0.28)
          ..strokeWidth = 1;
        for (double y = 70; y < 170; y += 16) {
          canvas.drawLine(Offset(w / 2 - 21, y), Offset(w / 2 + 21, y), brick);
        }
        final r = Rect.fromCenter(center: const Offset(w / 2, 48), width: 54, height: 3);
        canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(1.5)), _goldPaint(r));
      case BottleSkin.pumpkin:
        // 세로 골과 초록 덩굴
        final rib = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..color = Colors.white.withValues(alpha: 0.32);
        for (final k in [-0.55, 0.0, 0.55]) {
          final x = w / 2 + k * 27;
          canvas.drawPath(
              Path()
                ..moveTo(w / 2 + k * 10, 104)
                ..quadraticBezierTo(x + k * 6, 138, w / 2 + k * 10, 173),
              rib);
        }
        final vine = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF16A34A);
        canvas.drawPath(
            Path()
              ..moveTo(w / 2 + 9, 92)
              ..cubicTo(w / 2 + 18, 90, w / 2 + 16, 80, w / 2 + 22, 78),
            vine);
        final leaf = Path()
          ..moveTo(w / 2 - 9, 94)
          ..quadraticBezierTo(w / 2 - 22, 84, w / 2 - 24, 96)
          ..quadraticBezierTo(w / 2 - 16, 100, w / 2 - 9, 94)
          ..close();
        canvas.drawPath(leaf, Paint()..color = const Color(0xFF22C55E).withValues(alpha: 0.9));
      case BottleSkin.perfume:
        // 금 목걸이 띠 + 깎은 면 + 반짝이
        final r = Rect.fromCenter(center: const Offset(w / 2, 31), width: 22, height: 3.2);
        canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(1.6)), _goldPaint(r));
        final facet = Paint()
          ..strokeWidth = 1
          ..color = Colors.white.withValues(alpha: 0.35);
        canvas.drawLine(const Offset(w / 2 - 22, 44), const Offset(w / 2 - 14, 60), facet);
        canvas.drawLine(const Offset(w / 2 + 22, 44), const Offset(w / 2 + 14, 60), facet);
        canvas.drawLine(const Offset(w / 2 - 22, 158), const Offset(w / 2 - 14, 168), facet);
        canvas.drawLine(const Offset(w / 2 + 22, 158), const Offset(w / 2 + 14, 168), facet);
        _sparkle(canvas, const Offset(w / 2 + 12, 80), 4.0, Colors.white.withValues(alpha: 0.8));
      case BottleSkin.moon:
        // 금빛 초승달과 작은 별
        final moon = Path()
          ..addOval(Rect.fromCircle(center: const Offset(w / 2 - 8, 128), radius: 9))
          ..fillType = PathFillType.evenOdd;
        final cut = Path()..addOval(Rect.fromCircle(center: const Offset(w / 2 - 4, 125), radius: 8));
        final crescent = Path.combine(PathOperation.difference, moon, cut);
        canvas.drawPath(crescent, _goldPaint(const Rect.fromLTWH(w / 2 - 17, 119, 18, 18)));
        _sparkle(canvas, const Offset(w / 2 + 10, 116), 3.2, const Color(0xFFFFF7CC));
        _sparkle(canvas, const Offset(w / 2 + 6, 156), 2.4, Colors.white.withValues(alpha: 0.7));
      case BottleSkin.phoenix:
        // 불꽃 깃털 무늬 (양옆) + 금빛 소용돌이
        final flame = Paint()
          ..shader = const LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [Color(0xFFF97316), Color(0xFFFACC15), Color(0x00FACC15)],
          ).createShader(const Rect.fromLTWH(0, 90, w, 80));
        for (final s in [-1.0, 1.0]) {
          canvas.drawPath(
              Path()
                ..moveTo(w / 2 + s * 22, 168)
                ..quadraticBezierTo(w / 2 + s * 28, 130, w / 2 + s * 14, 96)
                ..quadraticBezierTo(w / 2 + s * 20, 132, w / 2 + s * 14, 168)
                ..close(),
              flame);
        }
        final swirl = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFFFD54F).withValues(alpha: 0.9);
        canvas.drawPath(
            Path()
              ..moveTo(w / 2 - 8, 60)
              ..cubicTo(w / 2 - 2, 50, w / 2 + 10, 56, w / 2 + 4, 66)
              ..cubicTo(w / 2, 72, w / 2 - 6, 66, w / 2, 62),
            swirl);
      case BottleSkin.planet:
        // 금빛 고리와 작은 위성
        final ring = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..shader = const LinearGradient(colors: _gold, stops: [0, 0.4, 0.7, 1])
              .createShader(const Rect.fromLTWH(-6, 110, w + 12, 28));
        canvas.save();
        canvas.translate(w / 2, 126);
        canvas.rotate(-0.22);
        canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: w + 14, height: 16), ring);
        canvas.restore();
        canvas.drawCircle(const Offset(w / 2 + 19, 84), 3.2, Paint()..color = const Color(0xFFE2E8F0));
        _sparkle(canvas, const Offset(w / 2 - 12, 100), 3.4, Colors.white.withValues(alpha: 0.75));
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
  static void _paintCork(Canvas canvas, _SkinShape shape, double t, CapStyle cap) {
    final e = Curves.elasticOut.transform(t.clamp(0.0, 1.0));
    final drop = -56.0 * (1 - e);
    final alpha = (t * 4).clamp(0.0, 1.0);
    if (cap != CapStyle.cork && cap != CapStyle.golden) {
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
      case CapStyle.flower:
        // 꽃잎 다섯 장
        top = Path();
        for (int k = 0; k < 5; k++) {
          final a = -math.pi / 2 + k * 2 * math.pi / 5;
          top.addOval(Rect.fromCircle(center: c + Offset.fromDirection(a, 5.2), radius: 4.6));
        }
        colors = const [Color(0xFFFFE4F1), Color(0xFFF9A8D4), Color(0xFFDB2777)];
      case CapStyle.crown:
        // 뾰족한 봉우리 셋의 왕관
        top = Path()
          ..moveTo(c.dx - 11, c.dy + 7)
          ..lineTo(c.dx - 12, c.dy - 6)
          ..lineTo(c.dx - 5.5, c.dy)
          ..lineTo(c.dx, c.dy - 10)
          ..lineTo(c.dx + 5.5, c.dy)
          ..lineTo(c.dx + 12, c.dy - 6)
          ..lineTo(c.dx + 11, c.dy + 7)
          ..close();
        colors = const [Color(0xFFFFF8E1), Color(0xFFFFD54F), Color(0xFFB8860B)];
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
    if (cap == CapStyle.flower) {
      // 노란 꽃술
      canvas.drawCircle(c, 3.4, Paint()..color = const Color(0xFFFDE047).withValues(alpha: alpha));
      canvas.drawCircle(c.translate(-0.8, -0.8), 1.2, Paint()..color = Colors.white.withValues(alpha: 0.8 * alpha));
    } else if (cap == CapStyle.crown) {
      // 봉우리 끝 보석 구슬과 가운데 루비
      final gem = Paint()..color = const Color(0xFFFFF3C4).withValues(alpha: alpha);
      for (final o in const [Offset(-12, -6), Offset(0, -10), Offset(12, -6)]) {
        canvas.drawCircle(c + o, 1.8, gem);
      }
      canvas.drawCircle(c.translate(0, 2.5), 2.6, Paint()..color = const Color(0xFFE11D48).withValues(alpha: alpha));
      canvas.drawCircle(c.translate(-0.7, 1.8), 0.9, Paint()..color = Colors.white.withValues(alpha: 0.85 * alpha));
    }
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
  final double ripple; // 물을 받는 중 수면 출렁임 0..1
  final double ripplePhase;
  final CapStyle? cap; // 11차: 상점에서 고른 마개 (없으면 병에 맞춤)

  const BottleView({
    this.cap,
    super.key,
    required this.skin,
    required this.segments,
    this.selected = false,
    this.completed = false,
    this.corkT = 1,
    this.ripple = 0,
    this.ripplePhase = 0,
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
      ripple: v.ripple,
      ripplePhase: v.ripplePhase,
      cap: v.cap,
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
  final double progress; // 붓는 시간 진행 0..1 (물줄기가 자라고 끊기는 데 씀)
  final double flow; // 지금 흐르는 세기 0..1 (물줄기 굵기)
  final double phase; // 초 단위 시계 (물줄기 일렁임)
  final int dustTier; // 8차: 영웅·전설 병은 물줄기를 따라 반짝이가 흩날림
  final PourTrail trail; // 11차: 상점에서 산 물줄기 효과
  final CapStyle? cap;

  PourPainter({
    this.dustTier = 0,
    this.trail = PourTrail.none,
    this.cap,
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
    this.flow = 1,
    this.phase = 0,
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
    // 처음엔 입구에서 아래로 자라고, 끝날 땐 위에서부터 가늘어지며 끊김
    final grow = Curves.easeOutQuad.transform((progress / 0.10).clamp(0.0, 1.0));
    final cut = Curves.easeInQuad.transform(((progress - 0.90) / 0.10).clamp(0.0, 1.0));
    if (grow <= cut) return;
    final end = Offset(streamToX, streamToY);
    // 입구에서 살짝 앞으로 나갔다가 떨어지는 포물선
    final ctrl = Offset(from.dx + (end.dx - from.dx) * 0.55, from.dy + 4);
    Offset at(double t) {
      final a = Offset.lerp(from, ctrl, t)!;
      final b = Offset.lerp(ctrl, end, t)!;
      return Offset.lerp(a, b, t)!;
    }

    // 굵기: 흐름이 셀수록 굵고, 떨어지며 조금 가늘어짐. 끊길 때는 점점 가늘게
    final base = 2.6 + 4.4 * math.pow(flow.clamp(0.0, 1.0), 0.7);
    final thin = 1 - 0.65 * cut;
    const steps = 26;
    final left = <Offset>[];
    final right = <Offset>[];
    final centers = <Offset>[];
    for (int k = 0; k <= steps; k++) {
      final t = cut + (grow - cut) * k / steps;
      final p = at(t);
      final q = at(math.min(1.0, t + 0.01));
      var dir = q - p;
      if (dir.distance < 1e-6) dir = const Offset(0, 1);
      final nrm = Offset(-dir.dy, dir.dx) / dir.distance;
      // 물줄기가 가볍게 일렁임 (아래로 갈수록 조금 더)
      final sway = math.sin(t * 16 - phase * 18) * (0.4 + 0.9 * t);
      final w = base * thin * (1.05 - 0.35 * t) / 2;
      final c = p + nrm * sway * 0.5;
      centers.add(c);
      left.add(c + nrm * w);
      right.add(c - nrm * w);
    }
    final path = Path()..moveTo(left.first.dx, left.first.dy);
    for (final p in left.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    for (final p in right.reversed) {
      path.lineTo(p.dx, p.dy);
    }
    path.close();
    final c = waterColor(streamColor);
    canvas.drawPath(path, Paint()..color = _shade(c, -0.06));
    // 가운데 빛 반사 (흐르는 느낌이 나게 조금씩 끊어진 줄)
    final hl = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(0.8, base * 0.28 * thin)
      ..color = Colors.white.withValues(alpha: 0.38);
    for (int k = 0; k < steps; k++) {
      final on = math.sin(k * 0.9 - phase * 26) > -0.35;
      if (!on) continue;
      final a = centers[k];
      final b = centers[k + 1];
      canvas.drawLine(a.translate(-base * 0.12, 0), b.translate(-base * 0.12, 0), hl);
    }
    if (dustTier >= 2 && cut < 0.6) SkinAuraPainter.pourDust(canvas, at(cut), at(grow), phase, dustTier);
    if (trail != PourTrail.none) {
      PourTrailPainter.paint(canvas, trail, at, cut, grow, phase, c, strength: 1 - cut, width: base * thin);
    }
    // 수면에 닿는 곳: 작은 물보라와 거품
    if (grow >= 1 && cut < 0.5) {
      final splash = Paint()..color = _shade(c, 0.22).withValues(alpha: 0.85);
      final s = (0.5 + 0.5 * flow) * (1 - cut * 2);
      for (int i = 0; i < 4; i++) {
        final a = phase * (5 + i) + i * 1.7;
        final dx = math.sin(a) * (4 + i * 2.2);
        final dy = -2 - (0.5 + 0.5 * math.sin(a * 1.3)) * (3 + i);
        canvas.drawCircle(end.translate(dx, dy), (2.4 - i * 0.4) * s, splash);
      }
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
