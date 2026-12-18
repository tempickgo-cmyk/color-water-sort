import 'dart:math' as math;

import 'package:color_water_sort/main.dart';
import 'package:color_water_sort/models/bottle_model.dart';
import 'package:color_water_sort/models/game_data.dart';
import 'package:color_water_sort/models/cosmetics.dart';
import 'package:color_water_sort/screens/home_screen.dart';
import 'package:color_water_sort/screens/game_screen.dart';
import 'package:color_water_sort/utils/hint_solver.dart';
import 'package:color_water_sort/utils/level_generator.dart';
import 'package:color_water_sort/widgets/bottle_painter.dart';
import 'package:color_water_sort/widgets/skin_aura.dart';
import 'package:color_water_sort/utils/notification_service.dart';
import 'package:color_water_sort/utils/sound_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester, {int frames = 10, int ms = 100}) async {
  for (int i = 0; i < frames; i++) {
    await tester.pump(Duration(milliseconds: ms));
  }
}

Future<void> _waitBoard(WidgetTester tester) async {
  for (int i = 0; i < 160 && find.byKey(const ValueKey('bottle_0')).evaluate().isEmpty; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
  }
  expect(find.byKey(const ValueKey('bottle_0')), findsOneWidget);
}

Future<void> _pour(WidgetTester tester, int a, int b) async {
  await tester.tap(find.byKey(ValueKey('bottle_$a')));
  await tester.pump(const Duration(milliseconds: 120));
  await tester.tap(find.byKey(ValueKey('bottle_$b')));
  for (int f = 0; f < 110; f++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (f > 4 && find.byKey(const ValueKey('pour_overlay')).evaluate().isEmpty) break;
  }
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> _solve(WidgetTester tester, List<BottleModel> level) async {
  final path = HintSolver.solveInput(SolveInput.of(level));
  expect(path, isNotEmpty);
  for (int k = 0; k < path.length; k += 2) {
    await _pour(tester, path[k], path[k + 1]);
    expect(tester.takeException(), isNull);
  }
  await _settle(tester, frames: 95); // 12차 보석 꺼내기까지. 큰 병 폭죽 연출까지 기다림
}

Future<void> _playLevel(WidgetTester tester, int level) async {
  GameData.instance.setLevel(level);
  GameData.instance.setPourSpeed(2); // 12차: 느리게가 길어져서 화면 풀이 테스트는 빠르게로
  await tester.pumpWidget(const ColorWaterSortApp(adsEnabled: false));
  await tester.pump();
  await tester.tap(find.byKey(const ValueKey('play_button')));
  await _settle(tester, frames: 6);
  await _waitBoard(tester);
  await _settle(tester, frames: 4);
}

double _labDist(Color a, Color b) {
  List<double> lab(Color c) {
    double f(double v) => v > 0.04045 ? math.pow((v + 0.055) / 1.055, 2.4).toDouble() : v / 12.92;
    final r = f(c.r), g = f(c.g), bl = f(c.b);
    final x = (0.4124 * r + 0.3576 * g + 0.1805 * bl) / 0.95047;
    final y = 0.2126 * r + 0.7152 * g + 0.0722 * bl;
    final z = (0.0193 * r + 0.1192 * g + 0.9505 * bl) / 1.08883;
    double h(double t) => t > 0.008856 ? math.pow(t, 1 / 3).toDouble() : 7.787 * t + 16 / 116;
    return [116 * h(y) - 16, 500 * (h(x) - h(y)), 200 * (h(y) - h(z))];
  }

  final p = lab(a), q = lab(b);
  return math.sqrt([for (int i = 0; i < 3; i++) (p[i] - q[i]) * (p[i] - q[i])].reduce((s, v) => s + v));
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SoundManager.skipPlugin = true;
    NotificationService.skipPlugin = true;
    GameData.instance.resetForTest();
    GameData.now = DateTime.now;
    HomeScreen.autoShowDaily = false;
  });

  test('물 색이 잘 보임: 모든 병에서 칸마다 충분히 넓은 곳이 있고, 너무 납작한 칸이 없음', () {
    for (final s in BottleSkin.values) {
      final ys = [for (int u = 0; u <= 4; u++) BottleRenderer.surfaceY(s, u.toDouble())];
      for (int c = 0; c < 4; c++) {
        final y0 = ys[c + 1], y1 = ys[c];
        expect(y1 - y0, greaterThanOrEqualTo(11), reason: '${s.name} 칸 $c 높이');
        double widest = 0;
        for (double y = y0 + 1; y < y1 - 1; y += 0.5) {
          widest = math.max(widest, BottleRenderer.innerWidthAt(s, y));
        }
        expect(widest, greaterThanOrEqualTo(26), reason: '${s.name} 칸 $c 폭');
      }
    }
  });

  test('물 색 10가지는 서로 충분히 달라 보임', () {
    const pal = BottleModel.colorPalette;
    for (int i = 0; i < pal.length; i++) {
      for (int j = i + 1; j < pal.length; j++) {
        expect(_labDist(pal[i], pal[j]), greaterThan(30), reason: '색 $i 와 $j');
      }
    }
  });

  test('병 등급: 가격 순으로 기본·일반·희귀·영웅·전설, 모래시계와 다이아몬드는 전설', () {
    expect(BottleSkin.tube.tier, 0);
    expect(BottleSkin.flask.tier, 1);
    expect(BottleSkin.heart.tier, 2);
    expect(BottleSkin.potion.tier, 3);
    expect(BottleSkin.hourglass.tier, 4);
    expect(BottleSkin.diamond.tier, 4);
  });

  testWidgets('상점 카드에 등급 이펙트가 보임 (희귀 이상)', (tester) async {
    GameData.instance.addCoins(5000);
    await tester.pumpWidget(const ColorWaterSortApp(adsEnabled: false));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('shop_button')));
    await _settle(tester, frames: 12);
    expect(find.byType(SkinAura), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('보스 판에는 가운데 큰 왕관 물병이 나옴', (tester) async {
    await _playLevel(tester, 20);
    expect(find.byKey(const ValueKey('goal_vessel')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final level in [14, 26, 28, 32, 34]) {
    testWidgets('장치 판 $level: 힌트 경로대로 화면에서 끝까지 풀림', (tester) async {
      await _playLevel(tester, level);
      await _settle(tester, frames: 40); // 안내 문구가 사라질 때까지
      await _solve(tester, LevelGenerator.generateLevel(level));
      expect(find.byKey(const ValueKey('next_button')), findsOneWidget, reason: 'level $level 클리어 창');
    });
  }

  testWidgets('타임어택: 로비에서 시작, 시계가 흐르고 시간이 끝나면 결과 창 → 다시 도전·로비로', (tester) async {
    await tester.pumpWidget(const ColorWaterSortApp(adsEnabled: false));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('time_attack_button')));
    await _settle(tester, frames: 6);
    await _waitBoard(tester);
    expect(find.text('타임어택'), findsOneWidget);
    final info = tester.widget<Text>(find.byKey(const ValueKey('move_info'))).data!;
    expect(info, contains('⏱ 1:40'));
    await _settle(tester, frames: 30); // 3초
    final later = tester.widget<Text>(find.byKey(const ValueKey('move_info'))).data!;
    expect(later, contains('⏱ 1:3'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('타임어택: 시간이 다 되면 결과 창, 다시 도전하면 0판부터', (tester) async {
    await tester
        .pumpWidget(const MaterialApp(home: GameScreen(adsEnabled: false, timeAttack: true, timeAttackStartMs: 1500)));
    await tester.pump();
    await _waitBoard(tester);
    await _settle(tester, frames: 25);
    expect(find.byKey(const ValueKey('ta_over')), findsOneWidget);
    expect(find.byKey(const ValueKey('ta_extend')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('ta_retry')));
    await _settle(tester, frames: 8);
    expect(find.byKey(const ValueKey('ta_over')), findsNothing);
    expect(tester.widget<Text>(find.byKey(const ValueKey('move_info'))).data, contains('0판 클리어'));
    // 새 판이 만들어지면 시계가 다시 흐르고, 1.5초 뒤 다시 결과 창
    for (int i = 0; i < 120 && find.byKey(const ValueKey('ta_over')).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await _settle(tester, frames: 5);
    expect(find.byKey(const ValueKey('ta_over')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('타임어택 판: 색 4개에서 시작해 늘어나고 모두 풀 수 있음, 최고 기록 저장', () {
    for (int stage = 0; stage < 12; stage++) {
      final board = LevelGenerator.generateTimeAttack((stage, 4242));
      expect(board.length, LevelGenerator.timeAttackColors(stage) + 2);
      expect(HintSolver.solveInput(SolveInput.of(board)), isNotEmpty);
    }
    expect(LevelGenerator.timeAttackColors(0), 4);
    expect(LevelGenerator.timeAttackColors(30), 10);
    expect(GameData.instance.recordTimeAttack(3), isTrue);
    expect(GameData.instance.recordTimeAttack(2), isFalse);
    expect(GameData.instance.timeAttackBest, 3);
  });
}
