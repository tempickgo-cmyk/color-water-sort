import 'package:color_water_sort/main.dart';
import 'package:color_water_sort/models/cosmetics.dart';
import 'package:color_water_sort/models/game_data.dart';
import 'package:color_water_sort/screens/home_screen.dart';
import 'package:color_water_sort/utils/hint_solver.dart';
import 'package:color_water_sort/utils/level_generator.dart';
import 'package:color_water_sort/utils/notification_service.dart';
import 'package:color_water_sort/utils/sound_manager.dart';
import 'package:color_water_sort/widgets/bottle_painter.dart';
import 'package:color_water_sort/widgets/pour_trail.dart';
import 'package:color_water_sort/widgets/theme_background.dart';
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

int _bottleCount() {
  int n = 0;
  while (find.byKey(ValueKey('bottle_$n')).evaluate().isNotEmpty) {
    n++;
  }
  return n;
}

void _size(WidgetTester tester, Size physical, double dpr) {
  tester.view.physicalSize = physical;
  tester.view.devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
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

  test('11차 초반 병: 1레벨부터 4색(6병), 레벨이 오를수록 늘고 모두 풀림', () {
    // 12차에 다시 늘림 (round12_test)
    expect(LevelGenerator.colorCountFor(1), greaterThanOrEqualTo(4));
    expect(LevelGenerator.colorCountFor(2), greaterThanOrEqualTo(5));
    expect(LevelGenerator.colorCountFor(5), greaterThanOrEqualTo(6));
    expect(LevelGenerator.colorCountFor(10), greaterThanOrEqualTo(7));
    for (final level in [1, 2, 3, 5, 8, 12, 15, 22, 30]) {
      final board = LevelGenerator.generateLevel(level);
      expect(HintSolver.solveInput(SolveInput.of(board)), isNotEmpty, reason: 'level $level');
    }
    expect(LevelGenerator.generateLevel(1).length, greaterThanOrEqualTo(6));
  });

  test('마개·물줄기·아이템 구매와 저장', () async {
    final d = GameData.instance;
    d.addCoins(3000);
    expect(d.buyCap(CapPick.crown), isTrue);
    expect(d.capPick, CapPick.crown);
    expect(d.capPick.capFor(BottleSkin.tube), CapStyle.crown);
    expect(CapPick.auto.capFor(BottleSkin.heart), CapStyle.heart);
    expect(d.buyTrail(PourTrail.galaxy), isTrue);
    expect(d.trail, PourTrail.galaxy);
    expect(d.buyItem(ShopItem.hint5), isTrue);
    expect(d.buyItem(ShopItem.bottle3), isTrue);
    expect(d.buyItem(ShopItem.undo5), isTrue);
    expect(d.hintTokens, 5);
    expect(d.bottleCoupons, 3);
    expect(d.undoCoupons, 5);
    expect(d.coins, 3000 - 680 - 750 - 350 - 240 - 150);
    expect(d.buyCap(CapPick.crown), isFalse); // 이미 가짐
    await Future<void>.delayed(const Duration(milliseconds: 50));
    // 다시 불러와도 그대로
    d.resetForTest();
    await d.load();
    expect(d.ownedCaps, contains(CapPick.crown));
    expect(d.capPick, CapPick.crown);
    expect(d.trail, PourTrail.galaxy);
    expect(d.bottleCoupons, 3);
    expect(d.undoCoupons, 5);
    expect(d.hintTokens, 5);
  });

  test('코인이 모자라면 아무것도 바뀌지 않음', () {
    final d = GameData.instance;
    d.addCoins(100);
    expect(d.buyTrail(PourTrail.rainbow), isFalse);
    expect(d.buyItem(ShopItem.bottle3), isFalse);
    expect(d.coins, 100);
    expect(d.bottleCoupons, 0);
  });

  testWidgets('새 그림들이 오류 없이 그려짐: 마개 7종, 물줄기 6종, 배경 3종', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: SingleChildScrollView(
        child: Column(children: [
          Wrap(children: [
            for (final c in CapStyle.values)
              BottleView(skin: BottleSkin.flask, segments: const [WaterSegment(3, 4)], completed: true, cap: c),
          ]),
          Wrap(children: [
            for (final t in PourTrail.values)
              CustomPaint(painter: TrailPreviewPainter(t, 0.4), size: const Size(60, 80)),
          ]),
          Wrap(children: [
            for (final t in BgTheme.values) CustomPaint(painter: BackgroundPainter(t, 0.5), size: const Size(60, 100)),
          ]),
        ]),
      ),
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('상점 5개 탭: 마개를 사서 고르고, 아이템을 사면 개수가 늘어남', (tester) async {
    _size(tester, const Size(1080, 2340), 3);
    GameData.instance.addCoins(5000);
    await _openApp(tester);
    await tester.tap(find.byKey(const ValueKey('shop_button')));
    await _settle(tester, frames: 8);
    for (final tab in ['마개', '물줄기', '배경', '아이템', '병 스킨']) {
      await tester.tap(find.widgetWithText(Tab, tab));
      await _settle(tester, frames: 6);
      expect(tester.takeException(), isNull, reason: tab);
    }
    await tester.tap(find.widgetWithText(Tab, '마개'));
    await _settle(tester, frames: 6);
    final heart = find.byKey(const ValueKey('shop_cap_heart'));
    await tester.ensureVisible(heart);
    await tester.pump();
    await tester.tap(find.descendant(of: heart, matching: find.text('380')));
    await _settle(tester, frames: 4);
    expect(GameData.instance.capPick, CapPick.heart);
    await tester.tap(find.widgetWithText(Tab, '아이템'));
    await _settle(tester, frames: 6);
    await tester.tap(find.byKey(const ValueKey('shop_buy_bottle3')));
    await _settle(tester, frames: 4);
    expect(GameData.instance.bottleCoupons, 3);
    expect(find.text('가진 개수 3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('빈 병 쿠폰: 광고 없이 빈 병이 바로 하나 생김', (tester) async {
    GameData.instance.bottleCoupons = 2;
    await _playLevel(tester, 3);
    final before = _bottleCount();
    expect(find.text('2장'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('add_bottle_button')));
    await _settle(tester, frames: 6);
    expect(_bottleCount(), before + 1);
    expect(GameData.instance.bottleCoupons, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('되돌리기 쿠폰: 5번을 다 쓴 뒤에도 쿠폰으로 한 번 더 되돌림', (tester) async {
    GameData.instance.undoCoupons = 1;
    await _playLevel(tester, 3);
    final board = LevelGenerator.generateLevel(3);
    final path = HintSolver.solveInput(SolveInput.of(board));
    for (int k = 0; k < 6; k++) {
      await _pour(tester, path[0], path[1]);
      await tester.tap(find.byKey(const ValueKey('undo_button')));
      await _settle(tester, frames: 4);
    }
    expect(GameData.instance.undoCoupons, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('물줄기 효과와 왕관 마개를 쓴 채 한 판 붓기', (tester) async {
    GameData.instance
      ..addCoins(3000)
      ..buyTrail(PourTrail.rainbow)
      ..buyCap(CapPick.crown);
    await _playLevel(tester, 3);
    final board = LevelGenerator.generateLevel(3);
    final path = HintSolver.solveInput(SolveInput.of(board));
    for (int k = 0; k < 6 && k < path.length; k += 2) {
      await _pour(tester, path[k], path[k + 1]);
      expect(tester.takeException(), isNull);
    }
  });

  // 작은 폰, 큰 폰, 태블릿에서 화면이 넘치지 않는지
  for (final (name, physical, dpr) in [
    ('작은 폰 360x640', const Size(720, 1280), 2.0),
    ('큰 폰 412x915', const Size(1440, 3200), 3.5),
    ('태블릿 800x1280', const Size(1600, 2560), 2.0),
  ]) {
    testWidgets('$name: 로비, 상점 5탭, 지도, 미션, 도감, 룰렛, 설정, 게임', (tester) async {
      _size(tester, physical, dpr);
      GameData.instance.addCoins(1000);
      await _openApp(tester);
      expect(tester.takeException(), isNull, reason: 'home');

      Future<void> sheet(String key, {List<String> tabs = const []}) async {
        await _openApp(tester);
        await tester.tap(find.byKey(ValueKey(key)));
        await _settle(tester, frames: 8);
        expect(tester.takeException(), isNull, reason: key);
        for (final t in tabs) {
          await tester.tap(find.widgetWithText(Tab, t));
          await _settle(tester, frames: 6);
          expect(tester.takeException(), isNull, reason: '$key $t');
        }
      }

      await sheet('shop_button', tabs: ['마개', '물줄기', '배경', '아이템']);
      await sheet('theme_button');
      await sheet('map_button');
      await sheet('missions_button');
      await sheet('codex_button');
      await sheet('roulette_button');
      await sheet('settings_button');
      for (final level in [1, 20, 45]) {
        await _playLevel(tester, level);
        expect(tester.takeException(), isNull, reason: 'level $level');
      }
    });
  }
}
