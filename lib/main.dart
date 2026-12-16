import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'screens/game_screen.dart';
import 'utils/sound_helper.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  // 광고 SDK 초기화가 늦거나 실패해도 게임은 바로 뜨도록 기다리지 않습니다.
  MobileAds.instance.initialize();
  SoundHelper.init();
  runApp(const ColorWaterSortApp());
}

class ColorWaterSortApp extends StatelessWidget {
  const ColorWaterSortApp({super.key, this.adsEnabled = true});

  /// 테스트에서는 광고를 끄고 실행할 수 있습니다.
  final bool adsEnabled;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '컬러 워터 소트',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6366F1),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: GameScreen(adsEnabled: adsEnabled),
    );
  }
}
