// 스토어 스크린샷 그리기 (로컬 전용): flutter test tool/store_shots_test.dart
// 앱 화면을 Flutter 렌더러로 1080x1920 PNG 로 저장. 글꼴 경로(fd)와 저장 경로는 각자 환경에 맞게 바꿀 것.
// CI 에뮬레이터가 앱 실행 직후 꺼지는 문제(2026-12-17~19) 때문에 만든 대안.
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:color_water_sort/main.dart';
import 'package:color_water_sort/models/game_data.dart';
import 'package:color_water_sort/utils/sound_manager.dart';
import 'package:color_water_sort/utils/notification_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const fd = '/home/claude/fonts/x/usr/share/fonts/opentype/noto/';
Future<void> loadFont(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

Future<void> settle(WidgetTester t, [int n = 30, int ms = 100]) async {
  for (int i = 0; i < n; i++) { await t.pump(Duration(milliseconds: ms)); }
}

Future<void> snap(WidgetTester t, String name) async {
  final ro = t.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot_root')));
  await t.runAsync(() async {
    final img = await ro.toImage(pixelRatio: 2.625);
    final bd = await img.toByteData(format: ui.ImageByteFormat.png);
    File('/home/claude/shots/$name.png').writeAsBytesSync(bd!.buffer.asUint8List());
  });
}

Future<void> openKey(WidgetTester t, String key, [int frames = 30]) async {
  await t.tap(find.byKey(ValueKey(key)));
  await settle(t, frames);
}

Future<void> closeTop(WidgetTester t) async {
  final nav = t.state<NavigatorState>(find.byType(Navigator).first);
  nav.pop();
  await settle(t, 20);
}

void main() {
  setUpAll(() async {
    final ws = ['Light', 'Regular', 'Medium', 'Bold', 'Black'];
    final files = [for (final w in ws) '${fd}NotoSansCJK-$w.ttc'];
    for (final fam in ['Roboto', '.SF UI Text', 'NotoSansKR']) { await loadFont(fam, files); }
    await loadFont('MaterialIcons', ['/home/claude/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
  });
  testWidgets('store shots', (t) async {
    SharedPreferences.setMockInitialValues({});
    SoundManager.skipPlugin = true;
    NotificationService.skipPlugin = true;
    GameData.instance.resetForTest();
    GameData.instance.prepareStoreShots();
    GameData.instance.pourSpeed = 0; // 물줄기를 찍기 쉽게 느리게
    t.view.devicePixelRatio = 2.625;
    t.view.physicalSize = const Size(1080, 1920);
    addTearDown(t.view.reset);
    await t.pumpWidget(const RepaintBoundary(key: ValueKey('shot_root'), child: ColorWaterSortApp(adsEnabled: false)));
    await settle(t, 40);
    await snap(t, 's1_lobby');
    await openKey(t, 'shop_button'); await snap(t, 's4_shop'); await closeTop(t);
    await openKey(t, 'map_button', 40); await snap(t, 's5_map'); await closeTop(t);
    await openKey(t, 'codex_button'); await snap(t, 's6_codex'); await closeTop(t);
    await openKey(t, 'missions_button'); await snap(t, 's7_missions'); await closeTop(t);
    await openKey(t, 'roulette_button'); await snap(t, 's8_roulette');
    await closeTop(t);
    await t.tap(find.byKey(const ValueKey('play_button')));
    for (int i = 0; i < 120 && find.byKey(const ValueKey('bottle_0')).evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump();
    }
    await settle(t, 40);
    await snap(t, 's2_board');
    await t.tap(find.byKey(const ValueKey('bottle_0')));
    await settle(t, 3);
    await t.tap(find.byKey(const ValueKey('bottle_10')));
    for (final ms in [900, 500, 500, 500]) {
      await t.pump(Duration(milliseconds: ms));
    }
    await snap(t, 's3_pour');
    await settle(t, 60);
    await snap(t, 's3b_after');
  });
}
