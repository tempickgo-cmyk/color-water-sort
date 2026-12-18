import 'package:color_water_sort/main.dart';
import 'package:color_water_sort/models/cosmetics.dart';
import 'package:color_water_sort/models/game_data.dart';
import 'package:color_water_sort/screens/home_screen.dart';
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

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SoundManager.skipPlugin = true;
    NotificationService.skipPlugin = true;
    GameData.instance.resetForTest();
    HomeScreen.autoShowDaily = false;
  });

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0; // 360dp 폭의 좁은 폰
    addTearDown(tester.view.reset);
  }

  testWidgets('로비 → PLAY → 물 붓기 애니메이션 → 되돌리기', (tester) async {
    phone(tester);
    await tester.pumpWidget(const ColorWaterSortApp(adsEnabled: false));
    await tester.pump();
    expect(find.text('WATER SORT'), findsOneWidget);
    expect(find.text('LEVEL 1'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('play_button')));
    await _settle(tester, frames: 6);
    // 레벨 생성(별도 Isolate)이 끝날 때까지 기다림
    for (int i = 0; i < 60 && find.byKey(const ValueKey('bottle_0')).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(tester.takeException(), isNull);
    final level = LevelGenerator.generateLevel(1);
    expect(find.byType(BottleView), findsNWidgets(level.length));

    int from = -1, to = -1;
    for (int a = 0; a < level.length && from < 0; a++) {
      for (int b = 0; b < level.length; b++) {
        if (a != b && level[a].canPourInto(level[b])) {
          from = a;
          to = b;
          break;
        }
      }
    }
    expect(from, isNot(-1));

    await tester.tap(find.byKey(ValueKey('bottle_$from')));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(ValueKey('bottle_$to')));
    await tester.pump(const Duration(milliseconds: 700));

    // 붓는 중: 출발 병은 판에서 빠지고 떠 있는 병(물줄기 포함)이 그려짐
    expect(find.byKey(const ValueKey('pour_overlay')), findsOneWidget);
    expect(find.byKey(ValueKey('bottle_$from')), findsNothing);
    // 애니메이션 중 다른 병을 눌러도 무시됨 (잠금)
    await tester.tap(find.byKey(ValueKey('bottle_$to')), warnIfMissed: false);
    // 붓는 시간은 칸 수에 따라 0.9~1.8초, 들고 가기·돌아오기 포함 최대 약 2.7초
    await _settle(tester, frames: 26);

    expect(find.byKey(const ValueKey('pour_overlay')), findsNothing);
    expect(find.byType(BottleView), findsNWidgets(level.length));
    expect(find.textContaining('이동 1'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('undo_button')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('이동 0'), findsOneWidget);
    expect(find.text('4'), findsOneWidget); // 되돌리기 남은 횟수 배지 5 → 4

    // 광고 끈 상태에서 빈 병 +1 은 바로 지급
    await tester.tap(find.byKey(const ValueKey('add_bottle_button')));
    await _settle(tester, frames: 3);
    expect(find.byType(BottleView), findsNWidgets(level.length + 1));
    expect(tester.takeException(), isNull);

    // 힌트: 무료 1회, 부을 병 위에 화살표 표시
    await tester.tap(find.byKey(const ValueKey('hint_button')));
    for (int i = 0; i < 60 && find.byKey(const ValueKey('hint_arrow')).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byKey(const ValueKey('hint_arrow')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('출석 보상 받기와 설정 창', (tester) async {
    phone(tester);
    await tester.pumpWidget(const ColorWaterSortApp(adsEnabled: false));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('daily_button')));
    await _settle(tester, frames: 6);
    await tester.tap(find.byKey(const ValueKey('daily_claim')));
    await _settle(tester, frames: 6);
    expect(GameData.instance.coins, GameData.dailyRewards.first);
    expect(GameData.instance.canClaimDaily, isFalse);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('settings_button')));
    await _settle(tester, frames: 6);
    await tester.tap(find.byKey(const ValueKey('set_music')));
    await _settle(tester, frames: 3);
    expect(GameData.instance.musicOn, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('상점에서 코인으로 스킨을 사고 바로 적용', (tester) async {
    phone(tester);
    GameData.instance.addCoins(1000);
    await tester.pumpWidget(const ColorWaterSortApp(adsEnabled: false));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('shop_button')));
    await _settle(tester, frames: 6);
    expect(find.text('둥근 플라스크'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('300').first);
    await _settle(tester, frames: 4);
    expect(GameData.instance.skin, BottleSkin.flask);
    expect(GameData.instance.coins, 700);

    await tester.tap(find.widgetWithText(Tab, '배경'));
    await _settle(tester, frames: 6);
    expect(find.text('몽환적 오로라'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('병을 다 채우면 보물이 되어 진열대로 날아가고, 다 모으면 클리어', (tester) async {
    phone(tester);
    await tester.pumpWidget(const ColorWaterSortApp(adsEnabled: false));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('play_button')));
    await _settle(tester, frames: 6);
    for (int i = 0; i < 60 && find.byKey(const ValueKey('bottle_0')).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(find.byKey(const ValueKey('goal_vessel')), findsOneWidget); // 12차: 첫 판부터 큰 병
    final level = LevelGenerator.generateLevel(1);
    final colors = {for (final b in level) ...b.layers}.length;
    final path = HintSolver.solve([for (final b in level) List<int>.from(b.layers)]);
    expect(path, isNotEmpty);

    bool sawFlight = false;
    for (int k = 0; k < path.length; k += 2) {
      await tester.tap(find.byKey(ValueKey('bottle_${path[k]}')));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tap(find.byKey(ValueKey('bottle_${path[k + 1]}')));
      // 붓기 + 마개 + 날아오르기까지 조금씩 지켜봄
      for (int f = 0; f < 45; f++) {
        await tester.pump(const Duration(milliseconds: 80));
        if (find.byKey(ValueKey('pedestal_${path[k + 1]}')).evaluate().isNotEmpty) sawFlight = true;
      }
      expect(tester.takeException(), isNull);
    }
    expect(sawFlight, isTrue);
    await _settle(tester, frames: 65);
    expect(GameData.instance.treasures, colors);
    expect(find.text('CLEAR!'), findsOneWidget);
    expect(find.text('보물 $colors개 수집!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
