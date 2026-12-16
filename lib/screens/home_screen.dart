import 'package:flutter/material.dart';
import '../models/cosmetics.dart';
import '../models/game_data.dart';
import '../utils/sound_manager.dart';
import '../widgets/bottle_painter.dart';
import '../widgets/game_ui.dart';
import '../widgets/theme_background.dart';
import 'game_screen.dart';
import 'shop_sheet.dart';

/// 메인 로비: 타이틀 로고, 현재 레벨, PLAY, 상점, 배경 테마
class HomeScreen extends StatefulWidget {
  final bool adsEnabled;
  const HomeScreen({super.key, this.adsEnabled = true});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  Future<void> _play() async {
    SoundManager.play(Sfx.select);
    SoundManager.haptic(HapticKind.light);
    await Navigator.of(context).push(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 380),
      pageBuilder: (_, __, ___) => GameScreen(adsEnabled: widget.adsEnabled),
      transitionsBuilder: (_, anim, __, child) => FadeTransition(
        opacity: anim,
        child: ScaleTransition(
          scale: Tween(begin: 1.06, end: 1.0).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
          child: child,
        ),
      ),
    ));
  }

  void _openShop(int tab) {
    SoundManager.play(Sfx.select);
    SoundManager.haptic(HapticKind.select);
    showShopSheet(context, initialTab: tab);
  }

  @override
  Widget build(BuildContext context) {
    final data = GameData.instance;
    return ListenableBuilder(
      listenable: data,
      builder: (context, _) => Scaffold(
        body: ThemeBackground(
          theme: data.theme,
          child: SafeArea(
            child: Column(
              children: [
                // 상단 바: 코인, 소리, 진동
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: Row(
                    children: [
                      CoinPill(coins: data.coins),
                      const Spacer(),
                      _toggle(
                        icon: data.soundOn ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                        on: data.soundOn,
                        tooltip: '효과음',
                        onTap: () => data.setSound(!data.soundOn),
                      ),
                      const SizedBox(width: 10),
                      _toggle(
                        icon: data.vibrationOn ? Icons.vibration_rounded : Icons.mobile_off_rounded,
                        on: data.vibrationOn,
                        tooltip: '진동',
                        onTap: () {
                          data.setVibration(!data.vibrationOn);
                          SoundManager.haptic(HapticKind.medium);
                        },
                      ),
                    ],
                  ),
                ),
                const Spacer(flex: 2),
                // 타이틀 로고
                AnimatedBuilder(
                  animation: _float,
                  builder: (context, child) => Transform.translate(
                    offset: Offset(0, -8 * Curves.easeInOut.transform(_float.value)),
                    child: child,
                  ),
                  child: _TitleLogo(skin: data.skin, accent: data.theme.accent),
                ),
                const Spacer(flex: 2),
                // 현재 레벨
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Text(
                    'LEVEL ${data.level}',
                    key: const ValueKey('home_level'),
                    style: const TextStyle(
                        color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 2),
                  ),
                ),
                const SizedBox(height: 22),
                // PLAY 버튼
                ScaleTransition(
                  scale: Tween(begin: 1.0, end: 1.04).animate(CurvedAnimation(parent: _float, curve: Curves.easeInOut)),
                  child: Button3D(
                    key: const ValueKey('play_button'),
                    onTap: _play,
                    color: const Color(0xFF22C55E),
                    shadowColor: const Color(0xFF15803D),
                    height: 78,
                    width: 250,
                    depth: 9,
                    radius: BorderRadius.circular(28),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.play_arrow_rounded, color: Colors.white, size: 44),
                        SizedBox(width: 4),
                        Text('PLAY',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 34,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 3,
                              shadows: [Shadow(color: Color(0x66000000), offset: Offset(0, 3), blurRadius: 4)],
                            )),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 26),
                // 상점 · 배경 테마
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _menuButton(
                      key: const ValueKey('shop_button'),
                      icon: Icons.storefront_rounded,
                      label: '상점',
                      color: const Color(0xFFF59E0B),
                      onTap: () => _openShop(0),
                    ),
                    const SizedBox(width: 16),
                    _menuButton(
                      key: const ValueKey('theme_button'),
                      icon: Icons.palette_rounded,
                      label: '배경 테마',
                      color: data.theme.accent,
                      onTap: () => _openShop(1),
                    ),
                  ],
                ),
                const Spacer(flex: 3),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _toggle({required IconData icon, required bool on, required String tooltip, required VoidCallback onTap}) {
    return RoundIconButton(
      icon: icon,
      tooltip: tooltip,
      color: on ? const Color(0xFF334155) : const Color(0xFF7F1D1D),
      onTap: onTap,
    );
  }

  Widget _menuButton({
    required Key key,
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Button3D(
      key: key,
      onTap: onTap,
      color: color,
      shadowColor: Color.lerp(color, Colors.black, 0.4)!,
      height: 58,
      width: 140,
      depth: 6,
      radius: BorderRadius.circular(20),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 24),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }
}

/// 병 네 개와 그라데이션 글자로 된 타이틀
class _TitleLogo extends StatelessWidget {
  final BottleSkin skin;
  final Color accent;
  const _TitleLogo({required this.skin, required this.accent});

  @override
  Widget build(BuildContext context) {
    const fills = [
      [WaterSegment(0, 2), WaterSegment(3, 2)],
      [WaterSegment(1, 3), WaterSegment(6, 1)],
      [WaterSegment(2, 1), WaterSegment(4, 2)],
      [WaterSegment(5, 4)],
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 130,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (int i = 0; i < fills.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Transform.rotate(
                      angle: (i - 1.5) * 0.12,
                      child: SizedBox(
                        height: 112 + (i == 1 || i == 2 ? 14 : 0),
                        child: FittedBox(
                          child: BottleView(skin: skin, segments: fills[i], completed: i == 3),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ShaderMask(
            shaderCallback: (r) => const LinearGradient(
              colors: [Color(0xFF67E8F9), Color(0xFFA78BFA), Color(0xFFF472B6), Color(0xFFFBBF24)],
            ).createShader(r),
            child: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'WATER SORT',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 46,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2,
                  height: 1,
                  shadows: [Shadow(color: Color(0x88000000), offset: Offset(0, 4), blurRadius: 6)],
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '컬러 워터 소트',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.9),
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: 3,
            ),
          ),
        ],
      ),
    );
  }
}
