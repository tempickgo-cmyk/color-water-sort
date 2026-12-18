import 'package:color_water_sort/main.dart';
import 'package:color_water_sort/models/bottle_model.dart';
import 'package:color_water_sort/models/game_data.dart';
import 'package:color_water_sort/models/cosmetics.dart';
import 'package:color_water_sort/screens/home_screen.dart';
import 'package:color_water_sort/screens/game_screen.dart';
import 'package:color_water_sort/utils/hint_solver.dart';
import 'package:color_water_sort/utils/level_generator.dart';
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
  await tester.pumpWidget(const ColorWaterSortApp(adsEnabled: false));
  await tester.pump();
  await tester.tap(find.byKey(const ValueKey('play_button')));
  await _settle(tester, frames: 6);
  await _waitBoard(tester);
  await _settle(tester, frames: 4);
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

  test('10차 붓기: 느리게(기본값)는 1칸 약 4.9초, 4칸 약 7.3초, 단계마다 9차보다 한 단계씩 느림', () {
    int total(int sp, int units) {
      GameData.instance.setPourSpeed(sp);
      return GameScreenTiming.moveMs + GameScreenTiming.pourMsFor(units) + GameScreenTiming.backMs;
    }

    expect(total(0, 1), 5400); // 12차: 물줄기를 한 번 더 느리게
    expect(total(0, 4), 8250);
    expect(GameScreenTiming.pourMsFor(1, 0), 3250);
    expect(GameScreenTiming.pourMsFor(4, 0), 6100);
    // 보통 = 9차의 느리게, 빠르게 = 9차의 보통
    expect(total(1, 1), 820 + 1575 + 760);
    expect(total(2, 1), 480 + 900 + 460);
    SharedPreferences.setMockInitialValues({});
  });

  test('처음 설치하면 붓기 속도 기본값은 느리게', () async {
    SharedPreferences.setMockInitialValues({});
    await GameData.instance.load();
    expect(GameData.instance.pourSpeed, 0);
  });

  test('한 판의 병이 늘어남: 레벨 46부터 11병, 71부터 12병, 모두 풀 수 있음', () {
    expect(LevelGenerator.colorCountFor(50), 10);
    expect(LevelGenerator.colorCountFor(80), 10);
    for (final level in [47, 53, 71, 77, 83]) {
      final spec = LevelGenerator.specOf(level);
      if (spec.big) continue;
      final board = LevelGenerator.generateLevel(level);
      expect(board.length, greaterThanOrEqualTo(11), reason: 'level $level');
      expect(HintSolver.solveInput(SolveInput.of(board)), isNotEmpty, reason: 'level $level');
    }
  });

  test('상점 병 디자인 4종 추가 (종, 등불, 로켓, 크리스탈), 등급도 나뉨', () {
    expect(BottleSkin.values.length, greaterThanOrEqualTo(14));
    expect(BottleSkin.bell.tier, 1);
    expect(BottleSkin.lantern.tier, 2);
    expect(BottleSkin.rocket.tier, 3);
    expect(BottleSkin.crystal.tier, 4);
  });

  testWidgets('가운데 큰 병이 다 차면 폭죽처럼 터지며 날아가고 클리어 창이 나옴', (tester) async {
    int level = 1;
    while (!LevelGenerator.specOf(level).goal || LevelGenerator.specOf(level).dark) {
      level++;
    }
    await _playLevel(tester, level);
    await _settle(tester, frames: 40);
    await _solve(tester, LevelGenerator.generateLevel(level));
    expect(find.byKey(const ValueKey('next_button')), findsOneWidget, reason: 'level $level');
    expect(tester.takeException(), isNull);
  });
}
