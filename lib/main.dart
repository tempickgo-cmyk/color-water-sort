import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'models/game_data.dart';
import 'screens/home_screen.dart';
import 'utils/ad_helper.dart';
import 'utils/notification_service.dart';
import 'utils/sound_manager.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await GameData.instance.load();
  // 스토어 스크린샷 전용 빌드: 광고 없이, 중반 진행 상태로 시작
  if (_storeShots) GameData.instance.prepareStoreShots();
  unawaited(SoundManager.init());
  // 알림 시각 맞추기 (앱을 열 때와 다시 돌아올 때마다)
  unawaited(NotificationService.reschedule());
  WidgetsBinding.instance.addObserver(_ResumeWatcher());
  runApp(const ColorWaterSortApp(adsEnabled: !_storeShots));
  // 광고 동의(필요한 지역만) 뒤 광고 SDK 시작. 실패해도 게임은 계속 실행
  if (!_storeShots) unawaited(AdHelper.initWithConsent());
}

const _storeShots = bool.fromEnvironment('STORE_SHOTS');

class _ResumeWatcher with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed || state == AppLifecycleState.paused) {
      unawaited(NotificationService.reschedule());
    }
  }
}

class ColorWaterSortApp extends StatelessWidget {
  final bool adsEnabled;
  const ColorWaterSortApp({super.key, this.adsEnabled = true});

  @override
  Widget build(BuildContext context) {
    AdHelper.enabled = adsEnabled;
    return MaterialApp(
      title: '컬러 워터 소트',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorSchemeSeed: const Color(0xFF6366F1),
        fontFamily: null,
        snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      ),
      home: HomeScreen(adsEnabled: adsEnabled),
    );
  }
}
