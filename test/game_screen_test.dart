import 'package:color_water_sort/screens/game_screen.dart';
import 'package:color_water_sort/utils/level_generator.dart';
import 'package:color_water_sort/utils/sound_helper.dart';
import 'package:color_water_sort/widgets/bottle_painter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'water_sort_level': 1});
    SoundHelper.skipPlugin = true;
  });

  testWidgets('물 붓기 애니메이션이 재생되고 끝나면 물이 옮겨짐', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0; // 360dp 폭의 좁은 폰
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: GameScreen(adsEnabled: false)));
    // 레벨 생성(별도 Isolate)이 끝날 때까지 기다림
    for (int i = 0; i < 50 && find.byType(BottleView).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(tester.takeException(), isNull); // 화면 넘침 같은 레이아웃 오류 없음
    final level = LevelGenerator.generateLevel(1);
    expect(find.byType(BottleView), findsNWidgets(level.length));

    // 처음 할 수 있는 이동 찾기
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

    await tester.tap(find.byType(BottleView).at(from));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byType(BottleView).at(to));
    await tester.pump(const Duration(milliseconds: 500));

    // 애니메이션 중에는 날아다니는 병이 하나 더 그려짐
    expect(find.byType(BottleView), findsNWidgets(level.length + 1));
    // 애니메이션 중 다른 병을 눌러도 무시됨 (잠금)
    await tester.tap(find.byType(BottleView).at(to), warnIfMissed: false);
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.byType(BottleView), findsNWidgets(level.length));
    expect(tester.takeException(), isNull);

    // 되돌리기 버튼이 다시 눌림 → 원래 판으로 돌아감
    await tester.tap(find.textContaining('되돌리기'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('되돌리기 (2)'), findsOneWidget);
  });
}
