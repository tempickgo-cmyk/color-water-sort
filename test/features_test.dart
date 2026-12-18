import 'dart:math' as math;

import 'package:color_water_sort/main.dart';
import 'package:color_water_sort/models/bottle_model.dart';
import 'package:color_water_sort/models/cosmetics.dart';
import 'package:color_water_sort/models/game_data.dart';
import 'package:color_water_sort/screens/home_screen.dart';
import 'package:color_water_sort/screens/roulette_sheet.dart';
import 'package:color_water_sort/utils/hint_solver.dart';
import 'package:color_water_sort/utils/level_generator.dart';
import 'package:color_water_sort/utils/sound_manager.dart';
import 'package:color_water_sort/utils/notification_service.dart';
import 'package:color_water_sort/widgets/bottle_painter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester, {int frames = 10, int ms = 100}) async {
  for (int i = 0; i < frames; i++) {
    await tester.pump(Duration(milliseconds: ms));
  }
}

/// 판 생성(별도 Isolate)이 끝나 병이 보일 때까지
Future<void> _waitBoard(WidgetTester tester) async {
  for (int i = 0; i < 120 && find.byKey(const ValueKey('bottle_0')).evaluate().isEmpty; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
  }
  expect(find.byKey(const ValueKey('bottle_0')), findsOneWidget);
}

/// 병 a → b 로 붓고 애니메이션을 끝까지
Future<void> _pour(WidgetTester tester, int a, int b) async {
  await tester.tap(find.byKey(ValueKey('bottle_$a')));
  await tester.pump(const Duration(milliseconds: 120));
  await tester.tap(find.byKey(ValueKey('bottle_$b')));
  // 붓기는 칸 수에 따라 0.9~1.8초: 떠 있는 병이 사라질 때까지 기다림
  for (int f = 0; f < 40; f++) {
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
  await _settle(tester, frames: 70); // 12차: 큰 병 폭죽과 보석 꺼내기까지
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

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
  }

  test('도감 세트: 다 모으면 병과 코인, 이미 가진 병은 코인으로', () {
    final d = GameData.instance;
    final gems = TreasureSet.all.firstWhere((s) => s.id == 'gems');
    expect(d.canClaimSet(gems), isFalse);
    d.collectTreasures([0, 0, 0, 6, 6, 6, 8, 8]);
    expect(d.canClaimSet(gems), isFalse);
    expect(gems.progressOf(d.treasureCounts), closeTo(8 / 9, 1e-9));
    d.collectTreasures([8, 8]); // 넘치게 모아도 세트는 3개까지만 셈
    expect(d.treasures, 10);
    expect(d.canClaimSet(gems), isTrue);
    expect(d.claimSet(gems), isNotNull);
    expect(d.ownedSkins, contains(BottleSkin.diamond));
    expect(d.coins, 200);
    expect(d.claimSet(gems), isNull, reason: '한 번만 받음');

    final royal = TreasureSet.all.firstWhere((s) => s.id == 'royal');
    d.unlockSkin(BottleSkin.hourglass);
    d.collectTreasures([
      for (final c in royal.colors) ...[c, c, c]
    ]);
    d.claimSet(royal);
    expect(d.coins, 200 + BottleSkin.hourglass.price + 200);
  });

  test('저장한 값이 다시 불러와짐 (도감, 룰렛, 힌트, 도전)', () async {
    final d = GameData.instance;
    d.collectTreasures([2, 2, 9]);
    d.addHintTokens(2);
    d.useFreeSpin();
    d.completeChallenge();
    d.setMapBackground(false);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    d.resetForTest();
    await d.load();
    expect(d.treasureCounts[2], 2);
    expect(d.treasureCounts[9], 1);
    expect(d.treasures, 3);
    expect(d.hintTokens, 2);
    expect(d.freeSpinReady, isFalse);
    expect(d.challengeDoneToday, isTrue);
    expect(d.coins, GameData.challengeReward);
    expect(d.mapBackground, isFalse);
  });

  test('룰렛 칸 고르기는 비중대로, 모든 칸이 나옴', () {
    final r = math.Random(3);
    final hits = List.filled(RouletteSlot.all.length, 0);
    for (int i = 0; i < 20000; i++) {
      hits[RouletteSlot.pick(r)]++;
    }
    expect(hits.every((h) => h > 0), isTrue);
    expect(hits[0], greaterThan(hits[7] * 3)); // 20코인이 200코인보다 훨씬 자주
  });

  testWidgets('로비 새 버튼: 보물 도감에서 세트 보상 받기', (tester) async {
    phone(tester);
    GameData.instance.collectTreasures([4, 4, 4, 5, 5, 5, 7, 7, 7]);
    await tester.pumpWidget(const ColorWaterSortApp(adsEnabled: false));
    await tester.pump();
    for (final k in ['map_button', 'challenge_button', 'codex_button', 'roulette_button', 'play_button']) {
      expect(find.byKey(ValueKey(k)), findsOneWidget, reason: k);
    }
    await tester.tap(find.byKey(const ValueKey('codex_button')));
    await _settle(tester, frames: 8);
    expect(find.byKey(const ValueKey('codex_cell_9')), findsOneWidget);
    expect(find.text('3 / 82 발견'), findsOneWidget);
    final claim = find.byKey(const ValueKey('claim_magic'));
    await tester.scrollUntilVisible(claim, 200,
        scrollable:
            find.descendant(of: find.byKey(const ValueKey('codex_list')), matching: find.byType(Scrollable)).first);
    await _settle(tester, frames: 3);
    await tester.tap(claim);
    await _settle(tester, frames: 4);
    expect(GameData.instance.ownedSkins, contains(BottleSkin.potion));
    expect(GameData.instance.claimedSets, contains('magic'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('행운 룰렛: 무료 1번 + 광고 1번, 그다음은 내일', (tester) async {
    phone(tester);
    await tester.pumpWidget(const ColorWaterSortApp(adsEnabled: false));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('roulette_button')));
    await _settle(tester, frames: 6);
    int total() {
      final d = GameData.instance;
      return d.coins + d.hintTokens + d.treasures;
    }

    await tester.tap(find.byKey(const ValueKey('spin_free')));
    await _settle(tester, frames: 40);
    expect(find.byKey(const ValueKey('roulette_result')), findsOneWidget);
    expect(GameData.instance.freeSpinReady, isFalse);
    final afterFirst = total();
    expect(afterFirst, greaterThan(0));

    await tester.tap(find.byKey(const ValueKey('spin_ad')));
    await _settle(tester, frames: 40);
    expect(total(), greaterThan(afterFirst));
    expect(find.byKey(const ValueKey('spin_done')), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 다음 날이면 다시 무료
    GameData.now = () => DateTime.now().add(const Duration(days: 1));
    expect(GameData.instance.freeSpinReady, isTrue);
  });

  testWidgets('오늘의 도전: 이동 제한 안에 깨면 300코인, 다 쓰면 다시 도전 창', (tester) async {
    phone(tester);
    await tester.pumpWidget(const ColorWaterSortApp(adsEnabled: false));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('challenge_button')));
    await _settle(tester, frames: 6);
    await _waitBoard(tester);
    await _settle(tester, frames: 6);
    expect(find.text('오늘의 도전'), findsWidgets);
    final level = LevelGenerator.generateDaily(GameData.instance.todayNumber);
    final path = HintSolver.solve([for (final b in level) List<int>.from(b.layers)]);
    final limit = path.length ~/ 2 + 5;
    expect(find.text('남은 이동 $limit / $limit'), findsOneWidget);

    // 빈 병 두 개 사이에서 물을 왔다 갔다 하며 이동 횟수를 다 써 봄
    final e1 = level.length - 2, e2 = level.length - 1;
    await _pour(tester, 0, e1);
    var at = e1;
    for (int m = 1; m < limit; m++) {
      final to = at == e1 ? e2 : e1;
      await _pour(tester, at, to);
      at = to;
    }
    await _settle(tester, frames: 6);
    expect(find.text('이동 횟수를 다 썼어요'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('daily_retry')));
    await _settle(tester, frames: 8);
    expect(find.text('남은 이동 $limit / $limit'), findsOneWidget);

    await _solve(tester, level);
    expect(find.textContaining('오늘의 도전 성공!'), findsOneWidget);
    expect(GameData.instance.coins, GameData.challengeReward);
    expect(GameData.instance.challengeDoneToday, isTrue);
    expect(GameData.instance.level, 1, reason: '도전은 레벨 진행과 따로');
    await tester.tap(find.byKey(const ValueKey('next_button')));
    await _settle(tester, frames: 8);
    expect(find.byKey(const ValueKey('play_button')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('물음표 레벨: 아래 칸이 ? 로 그려지고, 풀면 다음 레벨', (tester) async {
    phone(tester);
    GameData.instance.setLevel(12);
    await tester.pumpWidget(const ColorWaterSortApp(adsEnabled: false));
    await tester.pump();
    expect(find.textContaining('물음표 레벨'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('play_button')));
    await _settle(tester, frames: 6);
    await _waitBoard(tester);
    final view = tester.widget<BottleView>(find.byKey(const ValueKey('bottle_0')));
    expect(view.segments.where((s) => s.color == kHiddenColor).length, 3);
    expect(view.segments.last.color, isNot(kHiddenColor));
    final level = LevelGenerator.generateLevel(12);
    final colors = {for (final b in level) ...b.layers};
    await _solve(tester, level);
    expect(find.text('CLEAR!'), findsOneWidget);
    expect(GameData.instance.level, 13);
    expect(GameData.instance.treasures, colors.length);
    for (final c in colors) {
      expect(GameData.instance.treasureCounts[c], 1);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('월드 맵: 지역 배너, 깬 레벨 다시 하기는 진행도를 내리지 않음', (tester) async {
    phone(tester);
    GameData.instance.setLevel(26);
    await tester.pumpWidget(const ColorWaterSortApp(adsEnabled: false));
    await tester.pump();
    expect(find.textContaining('반딧불 숲'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('map_button')));
    await _settle(tester, frames: 8);
    expect(find.byKey(const ValueKey('map_node_26')), findsOneWidget);
    expect(find.text('지금 여기'), findsOneWidget);
    final node = find.byKey(const ValueKey('map_node_2'));
    await tester.scrollUntilVisible(node, -300, scrollable: find.byType(Scrollable).first);
    await _settle(tester, frames: 3);
    expect(find.text('푸른 바다'), findsOneWidget);
    await tester.tap(node);
    await _settle(tester, frames: 6);
    await _waitBoard(tester);
    expect(find.text('LEVEL 2'), findsOneWidget);
    await _solve(tester, LevelGenerator.generateLevel(2));
    expect(find.text('CLEAR!'), findsOneWidget);
    expect(GameData.instance.level, 26);
    expect(tester.takeException(), isNull);
  });
}
