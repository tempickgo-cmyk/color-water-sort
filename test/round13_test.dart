import 'package:color_water_sort/main.dart';
import 'package:color_water_sort/models/bottle_model.dart';
import 'package:color_water_sort/models/game_data.dart';
import 'package:color_water_sort/models/gems.dart';
import 'package:color_water_sort/screens/game_screen.dart';
import 'package:color_water_sort/screens/home_screen.dart';
import 'package:color_water_sort/utils/hint_solver.dart';
import 'package:color_water_sort/utils/level_generator.dart';
import 'package:color_water_sort/utils/notification_service.dart';
import 'package:color_water_sort/utils/sound_manager.dart';
import 'package:color_water_sort/widgets/goal_vessel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester, {int frames = 10, int ms = 100}) async {
  for (int i = 0; i < frames; i++) {
    await tester.pump(Duration(milliseconds: ms));
  }
}

Future<void> _playLevel(WidgetTester tester, int level) async {
  GameData.instance.setLevel(level);
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(const ColorWaterSortApp(adsEnabled: false));
  await _settle(tester, frames: 3);
  await tester.tap(find.byKey(const ValueKey('play_button')));
  await _settle(tester, frames: 6);
  for (int i = 0; i < 160 && find.byKey(const ValueKey('bottle_0')).evaluate().isEmpty; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
  }
  expect(find.byKey(const ValueKey('bottle_0')), findsOneWidget);
  await _settle(tester, frames: 8);
}

/// 서로 다른 병 4개로 이뤄진 두 붓기 (파이프로 함께 차는 병까지 겹치지 않음)
(int, int, int, int)? _twoMoves(List<BottleModel> b) {
  final moves = <(int, int, Set<int>)>[];
  for (int a = 0; a < b.length; a++) {
    for (int c = 0; c < b.length; c++) {
      if (a == c) continue;
      final flow = BottleModel.flowOf(b, a, c);
      if (flow.isEmpty) continue;
      moves.add((a, c, {a, c, for (final (k, _) in flow) k}));
    }
  }
  for (final m in moves) {
    for (final n in moves) {
      if (m.$3.intersection(n.$3).isEmpty) return (m.$1, m.$2, n.$1, n.$2);
    }
  }
  return null;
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

  test('13차: 붓기 속도 기본값은 보통이고, 보통은 12차의 빠르게와 같은 빠르기', () async {
    SharedPreferences.setMockInitialValues({});
    await GameData.instance.load();
    expect(GameData.instance.pourSpeed, 1);
    expect(GameScreenTiming.speedNames[1], '보통');
    expect(GameScreenTiming.pourMsFor(1, 1), 900);
    expect(GameScreenTiming.pourMsFor(4, 1), 1800);
    expect(GameScreenTiming.pourMsFor(4, 2), lessThan(GameScreenTiming.pourMsFor(4, 1)));
    expect(GameScreenTiming.pourMsFor(4, 0), greaterThan(GameScreenTiming.pourMsFor(4, 1)));
  });

  test('13차: 처음 60판은 모두 병 10개 이상이고 풀 수 있음', () {
    for (int level = 1; level <= 60; level++) {
      final spec = LevelGenerator.specOf(level);
      final b = LevelGenerator.generateLevel(level);
      if (!spec.big) expect(b.length, greaterThanOrEqualTo(10), reason: 'level $level');
      expect(HintSolver.solveInput(SolveInput.of(b)), isNotEmpty, reason: 'level $level');
    }
  });

  testWidgets('13차: 붓는 동안에도 다른 병을 골라 동시에 부을 수 있음', (tester) async {
    tester.view.physicalSize = const Size(393, 802) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    const level = 3;
    await _playLevel(tester, level);
    final board = LevelGenerator.generateLevel(level);
    final pair = _twoMoves(board);
    expect(pair, isNotNull);
    final (a, b, c, d) = pair!;
    await tester.tap(find.byKey(ValueKey('bottle_$a')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(ValueKey('bottle_$b')));
    await tester.pump(const Duration(milliseconds: 100));
    // 첫 병이 붓는 중에 다른 두 병을 골라 바로 부음
    expect(find.byKey(const ValueKey('pour_overlay')), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('bottle_$c')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(ValueKey('bottle_$d')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('pour_overlay')), findsOneWidget);
    expect(find.byKey(ValueKey('pour_overlay_$c')), findsOneWidget);
    // 붓는 중인 병(받는 병)을 눌러도 아무 일 없음
    await tester.tap(find.byKey(ValueKey('bottle_$b')));
    await tester.pump(const Duration(milliseconds: 100));
    for (int f = 0; f < 60; f++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.byKey(const ValueKey('pour_overlay')).evaluate().isEmpty &&
          find.byKey(ValueKey('pour_overlay_$c')).evaluate().isEmpty) {
        break;
      }
    }
    expect(find.byKey(const ValueKey('pour_overlay')), findsNothing);
    expect(find.byKey(ValueKey('pour_overlay_$c')), findsNothing);
    await _settle(tester, frames: 5);
    expect(find.textContaining('이동 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('13차: 416dp 폭의 낮은 화면에서도 병이 크게 보임 (12차보다 약 1.3배)', (tester) async {
    tester.view.physicalSize = const Size(416, 607) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await _playLevel(tester, 3);
    expect(find.byKey(const ValueKey('goal_vessel')), findsOneWidget);
    final w = tester.getSize(find.byKey(const ValueKey('bottle_0'))).width;
    // 12차에는 이 화면에서 병 폭이 약 26dp
    expect(w, greaterThan(32));
    expect(tester.takeException(), isNull);
  });

  testWidgets('13차: 가운데 큰 병과 퐁이는 모든 모양, 물 높이, 시간에서 문제없이 그려짐', (tester) async {
    for (final shape in [0, 1, 2]) {
      for (final lv in [0.0, 0.3, 0.7, 1.0]) {
        for (final t in [0.0, 1.9, 3.72]) {
          await tester.pumpWidget(Center(
            child: SizedBox(
              width: GoalVesselPainter.size.width,
              height: GoalVesselPainter.size.height,
              child: CustomPaint(
                painter: GoalVesselPainter(
                  shape: shape,
                  colors: const [1, 2, 3, 4, 5, 6],
                  slots: 6,
                  level: lv,
                  clock: t,
                  gem: StageGem.forLevel(shape + 1),
                  emblem: shape,
                ),
              ),
            ),
          ));
          expect(tester.takeException(), isNull);
        }
      }
    }
  });
}
