import 'package:color_water_sort/main.dart';
import 'package:color_water_sort/models/bottle_model.dart';
import 'package:color_water_sort/models/game_data.dart';
import 'package:color_water_sort/models/missions.dart';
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
  await _settle(tester, frames: 95); // 12차 보석 꺼내기까지. 10차: 큰 병 폭죽 연출까지 기다림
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

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
  }

  test('오늘의 미션: 날마다 3개, 종류가 겹치지 않고, 끝내면 보상과 보너스', () {
    final d = GameData.instance;
    final ms = d.todayMissions;
    expect(ms.length, 3);
    expect(ms.map((m) => m.stat).toSet().length, 3);
    // 1레벨에서는 얼음·자물쇠·물음표 미션이 나오지 않음
    expect(ms.any((m) => m.minLevel > 1), isFalse);
    expect(d.claimMission(0), 0, reason: '아직 못 끝냄');
    var announced = <String>[];
    for (final m in ms) {
      announced = [...announced, ...d.track(m.stat, m.goal)];
    }
    expect(announced.length, 3);
    expect(d.allMissionsDone, isTrue);
    final before = d.coins;
    var got = 0;
    for (int i = 0; i < 3; i++) {
      got += d.claimMission(i);
    }
    expect(got, ms.fold<int>(0, (s, m) => s + m.coins));
    expect(d.claimMission(0), 0, reason: '한 번만');
    expect(d.claimMissionBonus(), isTrue);
    expect(d.claimMissionBonus(), isFalse);
    expect(d.coins, before + got + MissionDef.bonusCoins);
    // 날짜가 바뀌면 새 미션, 오늘 기록은 비워짐
    GameData.now = () => DateTime.now().add(const Duration(days: 1));
    expect(d.missionProgress(0), 0);
    expect(d.canClaimMissionBonus, isFalse);
  });

  test('업적 배지: 단계마다 한 번씩 보상, 뒤 단계일수록 큼', () {
    final d = GameData.instance;
    final bottles = Achievement.all.firstWhere((a) => a.id == 'bottles');
    expect(d.canClaimAch(bottles), isFalse);
    d.track(Stat.bottles, 210);
    expect(d.achReached(bottles), 2);
    expect(d.claimAchievement(bottles), '50코인');
    expect(d.claimAchievement(bottles), '200코인');
    expect(d.claimAchievement(bottles), isNull);
    expect(d.coins, 250);
    final level = Achievement.all.firstWhere((a) => a.id == 'level');
    d.setLevel(26);
    expect(d.achReached(level), 2);
    // 오늘 뽑힌 미션 중 병 완성 미션이 있으면 그것도 받을 수 있으므로 미션 몫은 빼고 셈 (날짜마다 미션이 달라짐)
    var missions = 0;
    for (int i = 0; i < 3 && i < d.todayMissions.length; i++) {
      if (d.missionDone(i) && !d.missionClaimedAt(i)) missions++;
    }
    if (d.canClaimMissionBonus) missions++;
    expect(d.claimableRewards - missions, 1, reason: '레벨 업적 하나 (병 업적은 다 받음)');
  });

  test('저장한 미션·업적·튜토리얼·알림 값이 다시 불러와짐', () async {
    final d = GameData.instance;
    d.track(Stat.bottles, 60);
    d.claimAchievement(Achievement.all.firstWhere((a) => a.id == 'bottles'));
    d.tutorialDone = false;
    d.finishTutorial();
    d.setNotif(false);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    d.resetForTest();
    await d.load();
    expect(d.statOf(Stat.bottles), 60);
    expect(d.achClaimedTiers(Achievement.all.firstWhere((a) => a.id == 'bottles')), 1);
    expect(d.tutorialDone, isTrue);
    expect(d.notifOn, isFalse);
  });

  testWidgets('로비 미션 버튼: 끝낸 미션 보상을 받고 업적 탭을 봄', (tester) async {
    phone(tester);
    final d = GameData.instance;
    final m = d.todayMissions.first;
    d.track(m.stat, m.goal);
    await tester.pumpWidget(const ColorWaterSortApp(adsEnabled: false));
    await tester.pump();
    expect(find.text('미션'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('missions_button')));
    await _settle(tester, frames: 8);
    expect(find.text('미션과 업적'), findsOneWidget);
    expect(find.text(m.label), findsOneWidget);
    final coins = d.coins;
    await tester.tap(find.byKey(const ValueKey('mission_claim_0')));
    await _settle(tester, frames: 4);
    expect(d.coins, coins + m.coins);
    expect(d.missionClaimedAt(0), isTrue);
    await tester.tap(find.byKey(const ValueKey('missions_tab_1')));
    await _settle(tester, frames: 4);
    expect(find.byKey(const ValueKey('ach_summary')), findsOneWidget);
    expect(find.text('병 채우기 장인'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('1레벨 튜토리얼: 손가락이 가리키는 병만 눌리고, 따라 하면 다음 단계', (tester) async {
    phone(tester);
    GameData.instance.tutorialDone = false;
    await _playLevel(tester, 1);
    expect(find.byKey(const ValueKey('tutorial_bubble')), findsOneWidget);
    expect(find.byKey(const ValueKey('tutorial_finger')), findsOneWidget);
    final level = LevelGenerator.generateLevel(1);
    final path = HintSolver.solveInput(SolveInput.of(level));
    // 엉뚱한 병은 무시됨
    final wrong = [for (int i = 0; i < level.length; i++) i].firstWhere((i) => i != path[0] && i != path[1]);
    await tester.tap(find.byKey(ValueKey('bottle_$wrong')));
    await _settle(tester, frames: 3);
    expect(find.textContaining('이동 0'), findsOneWidget);
    // 가리키는 대로 두 번 붓기
    await _pour(tester, path[0], path[1]);
    await _pour(tester, path[2], path[3]);
    expect(find.text('알겠어요'), findsOneWidget);
    expect(find.byKey(const ValueKey('tutorial_finger')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('tutorial_skip')));
    await _settle(tester, frames: 3);
    expect(find.byKey(const ValueKey('tutorial_bubble')), findsNothing);
    expect(GameData.instance.tutorialDone, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('얼음 병: 누르면 안내, 다른 병을 채우면 녹고, 풀면 다음 레벨', (tester) async {
    phone(tester);
    final level = LevelGenerator.generateLevel(9);
    final ice = level.indexWhere((b) => b.frozen > 0);
    expect(ice, isNot(-1));
    await _playLevel(tester, 9);
    expect(find.byKey(ValueKey('ice_$ice')), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('bottle_$ice')));
    await _settle(tester, frames: 3);
    expect(find.textContaining('얼어 있어요'), findsOneWidget);
    await _solve(tester, level);
    expect(find.text('CLEAR!'), findsOneWidget);
    expect(GameData.instance.level, 10);
    expect(GameData.instance.statOf(Stat.ice), greaterThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('자물쇠 병: 그 색 병을 채우면 열리고 풀 수 있음', (tester) async {
    phone(tester);
    final level = LevelGenerator.generateLevel(19);
    final lock = level.indexWhere((b) => b.lockColor >= 0);
    expect(lock, isNot(-1));
    await _playLevel(tester, 19);
    expect(find.byKey(ValueKey('lock_$lock')), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('bottle_$lock')));
    await _settle(tester, frames: 3);
    expect(find.textContaining('잠겨 있어요'), findsOneWidget);
    await _solve(tester, level);
    expect(find.text('CLEAR!'), findsOneWidget);
    expect(GameData.instance.statOf(Stat.lock), 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('보스 스테이지: 이동 제한 안에 깨면 큰 보상', (tester) async {
    phone(tester);
    await _playLevel(tester, 20);
    expect(find.text('BOSS 20'), findsOneWidget);
    expect(find.textContaining('남은 이동'), findsOneWidget);
    final coins = GameData.instance.coins;
    final hints = GameData.instance.hintTokens;
    await _solve(tester, LevelGenerator.generateLevel(20));
    expect(find.textContaining('보스 격파!'), findsOneWidget);
    expect(find.byKey(const ValueKey('clear_extra')), findsOneWidget);
    expect(GameData.instance.level, 21);
    expect(GameData.instance.coins, greaterThanOrEqualTo(coins + GameData.bossCoins));
    expect(GameData.instance.hintTokens, hints + GameData.bossHints);
    expect(GameData.instance.statOf(Stat.boss), 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('설정에 알림 스위치, 붓는 시간은 칸 수에 맞춰 길어짐', (tester) async {
    phone(tester);
    await tester.pumpWidget(const ColorWaterSortApp(adsEnabled: false));
    await tester.pump();
    await tester.tap(find.byTooltip('설정'));
    await _settle(tester, frames: 4);
    expect(find.byKey(const ValueKey('set_notif')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('set_notif')));
    await _settle(tester, frames: 2);
    expect(GameData.instance.notifOn, isFalse);
    expect(GameScreenTiming.pourMsFor(1, 2), 900);
    expect(GameScreenTiming.pourMsFor(4, 2), 1800);
    // 붓기 속도: 느리게를 누르면 물줄기가 1칸 3.25초, 4칸 6.1초 (12차)
    await tester.tap(find.byKey(const ValueKey('set_speed_0')));
    await _settle(tester, frames: 2);
    expect(GameData.instance.pourSpeed, 0);
    expect(GameScreenTiming.pourMsFor(1), 3250);
    expect(GameScreenTiming.pourMsFor(4), 6100);
    expect(GameScreenTiming.moveMs, greaterThan(1100));
    await tester.tap(find.byKey(const ValueKey('set_speed_2')));
    await _settle(tester, frames: 2);
    expect(GameData.instance.pourSpeed, 2);
    expect(GameScreenTiming.pourMsFor(4), 1800);
    expect(tester.takeException(), isNull);
  });

  test('붓기 속도 기본값은 느리게이고 저장됨', () async {
    SharedPreferences.setMockInitialValues({});
    await GameData.instance.load();
    expect(GameData.instance.pourSpeed, 0);
    // 12차 이후에 고른 속도는 그대로 불러옴 (예전 판의 값은 round12_test 에서 확인)
    SharedPreferences.setMockInitialValues({'water_sort_pour_speed': 2, 'water_sort_pour_speed_reset12': true});
    await GameData.instance.load();
    expect(GameData.instance.pourSpeed, 2);
  });

  testWidgets('느리게 속도: 붓는 동안은 물이 다 옮겨지지 않고, 끝나면 옮겨짐', (tester) async {
    phone(tester);
    GameData.instance.setPourSpeed(0);
    await _playLevel(tester, 2);
    final level = LevelGenerator.generateLevel(2);
    final path = HintSolver.solveInput(SolveInput.of(level));
    await tester.tap(find.byKey(ValueKey('bottle_${path[0]}')));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(find.byKey(ValueKey('bottle_${path[1]}')));
    await _settle(tester, frames: 20); // 2초: 느리게는 아직 붓는 중
    expect(find.byKey(const ValueKey('pour_overlay')), findsOneWidget);
    await _settle(tester, frames: 40); // 6초 뒤엔 끝남
    expect(find.byKey(const ValueKey('pour_overlay')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
