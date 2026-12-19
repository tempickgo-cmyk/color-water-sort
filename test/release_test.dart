import 'package:color_water_sort/main.dart';
import 'package:color_water_sort/models/game_data.dart';
import 'package:color_water_sort/utils/ad_helper.dart';
import 'package:color_water_sort/utils/notification_service.dart';
import 'package:color_water_sort/utils/sound_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester t, [int n = 20]) async {
  for (int i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SoundManager.skipPlugin = true;
    NotificationService.skipPlugin = true;
    GameData.instance.resetForTest();
  });

  testWidgets('출시: 설정 창에서 개인정보처리방침을 볼 수 있음', (t) async {
    t.view.devicePixelRatio = 2.625;
    t.view.physicalSize = const Size(1080, 2400);
    addTearDown(t.view.reset);
    final d = DateTime.now();
    GameData.instance.dailyDate =
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    await t.pumpWidget(const ColorWaterSortApp(adsEnabled: false));
    await _settle(t);
    await t.tap(find.byKey(const ValueKey('settings_button')));
    await _settle(t);
    await t.tap(find.byKey(const ValueKey('set_privacy_policy')));
    await _settle(t);
    expect(find.byKey(const ValueKey('privacy_policy_dialog')), findsOneWidget);
    expect(find.textContaining('Google AdMob'), findsOneWidget);
  });

  test('출시: 광고 동의 전에는 광고를 요청하지 않음, 스크린샷 설정은 진행 상태를 채움', () {
    expect(AdHelper.canRequest, isFalse);
    expect(AdHelper.bannerAdUnitId, isNotEmpty);
    GameData.instance.prepareStoreShots();
    expect(GameData.instance.level, 22);
    expect(GameData.instance.tutorialDone, isTrue);
    expect(GameData.instance.canClaimDaily, isFalse);
  });
}
