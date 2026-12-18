import 'package:color_water_sort/main.dart';
import 'package:color_water_sort/models/cosmetics.dart';
import 'package:color_water_sort/models/game_data.dart';
import 'package:color_water_sort/models/gems.dart';
import 'package:color_water_sort/screens/game_screen.dart';
import 'package:color_water_sort/screens/home_screen.dart';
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

Future<void> _openApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(const ColorWaterSortApp(adsEnabled: false));
  await _settle(tester, frames: 3);
}

Future<void> _playLevel(WidgetTester tester, int level) async {
  GameData.instance.setLevel(level);
  await _openApp(tester);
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

  test('13차 붓기 시간: 느리게는 물줄기 1칸 1.575초, 4칸 3초 (소리 파일 길이와 같음)', () {
    GameData.instance.setPourSpeed(0);
    expect(GameScreenTiming.pourMsFor(1), 1575);
    expect(GameScreenTiming.pourMsFor(2), 2050);
    expect(GameScreenTiming.pourMsFor(3), 2525);
    expect(GameScreenTiming.pourMsFor(4), 3000);
  });

  test('예전 판에서 다른 속도로 저장돼 있어도 13차로 덮어 설치하면 한 번 보통(예전 빠르게)으로 돌아오고, 그 뒤 고른 속도는 지켜짐', () async {
    SharedPreferences.setMockInitialValues({'water_sort_pour_speed': 0, 'water_sort_level': 7});
    await GameData.instance.load();
    expect(GameData.instance.pourSpeed, 1);
    GameData.instance.setPourSpeed(0);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await GameData.instance.load();
    expect(GameData.instance.pourSpeed, 0);
  });

  testWidgets('휴대폰에서 애니메이션 줄이기를 켜도 물 붓기는 정해진 시간대로 천천히 흐름', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await _playLevel(tester, 3);
    GameData.instance.setPourSpeed(0);
    final board = LevelGenerator.generateLevel(3);
    final path = HintSolver.solveInput(SolveInput.of(board));
    final a = path[0], b = path[1];
    await tester.tap(find.byKey(ValueKey('bottle_$a')));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(find.byKey(ValueKey('bottle_$b')));
    await tester.pump(const Duration(milliseconds: 50));
    // 예전에는 0.3초도 안 돼 끝났음. 이제 2초가 지나도 아직 붓는 중
    await _settle(tester, frames: 20, ms: 100);
    expect(find.byKey(const ValueKey('pour_overlay')), findsOneWidget);
    // 1칸이면 약 5.4초, 4칸이어도 8.3초 안에 끝남
    await _settle(tester, frames: 70, ms: 100);
    expect(find.byKey(const ValueKey('pour_overlay')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('스테이지 보석: 1~72판은 모두 다른 보석, 72가지 = 보석 12가지 x 모양 6가지', () {
    final ids = {for (int l = 1; l <= 72; l++) StageGem.forLevel(l).id};
    expect(ids.length, 72);
    expect(StageGem.all.length, StageGem.total);
    expect(StageGem.total, 72);
    for (final g in StageGem.all) {
      expect(StageGem.fromId(g.id), g);
    }
    expect(StageGem.forLevel(73), StageGem.forLevel(1));
  });

  test('보석 모으기: 처음이면 새 보석, 한 보석의 모양 6개를 다 모으면 150코인, 저장됨', () async {
    final d = GameData.instance;
    final coins0 = d.coins;
    final first = d.collectGem(const StageGem(GemKind.ruby, GemCut.round));
    expect(first.$1, isTrue);
    expect(first.$2, isFalse);
    final again = d.collectGem(const StageGem(GemKind.ruby, GemCut.round));
    expect(again.$1, isFalse);
    expect(d.gemCount(const StageGem(GemKind.ruby, GemCut.round)), 2);
    (bool, bool) last = (false, false);
    for (final c in GemCut.values) {
      last = d.collectGem(StageGem(GemKind.ruby, c));
    }
    expect(last.$2, isTrue);
    expect(d.gemCutsOf(GemKind.ruby), 6);
    expect(d.coins, coins0 + GameData.gemRowBonus);
    expect(d.gemsFound, 6);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await d.load();
    expect(d.gemsFound, 6);
    expect(d.gemCount(const StageGem(GemKind.ruby, GemCut.round)), 3);
  });

  test('13차: 1판부터 병 10개, 11판 11병, 17판부터 12병, 모두 풀 수 있음', () {
    final want = {1: 10, 2: 10, 4: 10, 7: 10, 11: 11, 17: 12, 30: 12};
    want.forEach((level, n) {
      final b = LevelGenerator.generateLevel(level);
      expect(b.length, n, reason: 'level $level');
      expect(HintSolver.solveInput(SolveInput.of(b)), isNotEmpty, reason: 'level $level');
    });
  });

  test('상점 병은 모두 24종', () {
    expect(BottleSkin.values.length, 24);
  });

  testWidgets('첫 판부터 가운데 큰 병이 나오고, 다 채우면 보석이 나와서 눌러 꺼내면 도감에 들어감', (tester) async {
    await _playLevel(tester, 4);
    GameData.instance.setPourSpeed(2);
    expect(find.byKey(const ValueKey('goal_vessel')), findsOneWidget);
    await _settle(tester, frames: 40);
    final path = HintSolver.solveInput(SolveInput.of(LevelGenerator.generateLevel(4)));
    for (int k = 0; k < path.length; k += 2) {
      await tester.tap(find.byKey(ValueKey('bottle_${path[k]}')));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tap(find.byKey(ValueKey('bottle_${path[k + 1]}')));
      for (int f = 0; f < 110; f++) {
        await tester.pump(const Duration(milliseconds: 100));
        if (f > 4 && find.byKey(const ValueKey('pour_overlay')).evaluate().isEmpty) break;
      }
      await tester.pump(const Duration(milliseconds: 100));
    }
    bool tapped = false;
    for (int f = 0; f < 60 && !tapped; f++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.byKey(const ValueKey('stage_gem_tap')).evaluate().isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 700));
        await tester.tap(find.byKey(const ValueKey('stage_gem_tap')), warnIfMissed: false);
        tapped = true;
      }
    }
    expect(tapped, isTrue, reason: '보석이 병 밖으로 나와야 함');
    await _settle(tester, frames: 40);
    expect(GameData.instance.gemCount(StageGem.forLevel(4)), 1);
    expect(find.byKey(const ValueKey('next_button')), findsOneWidget);
    expect(find.byKey(const ValueKey('clear_gem')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final size in const [Size(360, 640), Size(393, 852), Size(800, 1280)]) {
    testWidgets('보물 도감: 보석 상자 12줄과 모두 82칸이 ${size.width.toInt()}x${size.height.toInt()}에서 깨지지 않음', (tester) async {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      GameData.instance.collectGem(StageGem.forLevel(1));
      await _openApp(tester);
      await tester.tap(find.byKey(const ValueKey('codex_button')));
      await _settle(tester, frames: 8);
      expect(find.byKey(const ValueKey('codex_found')), findsOneWidget);
      expect(find.text('1 / 82 발견'), findsOneWidget);
      await tester.scrollUntilVisible(find.byKey(const ValueKey('gem_row_diamond')), 300,
          scrollable:
              find.descendant(of: find.byKey(const ValueKey('codex_list')), matching: find.byType(Scrollable)).first);
      await _settle(tester, frames: 3);
      expect(find.byKey(const ValueKey('gem_row_diamond')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
