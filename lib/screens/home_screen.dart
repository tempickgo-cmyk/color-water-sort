import 'package:flutter/material.dart';
import '../models/cosmetics.dart';
import '../models/game_data.dart';
import '../models/world.dart';
import '../utils/level_generator.dart';
import '../widgets/bottle_painter.dart';
import '../widgets/game_ui.dart';
import '../widgets/theme_background.dart';
import '../widgets/treasure.dart';
import '../utils/notification_service.dart';
import 'codex_sheet.dart';
import 'game_screen.dart';
import 'missions_sheet.dart';
import 'popups.dart';
import 'roulette_sheet.dart';
import 'shop_sheet.dart';
import 'world_map_screen.dart';

/// 메인 로비: 타이틀 로고, 현재 레벨, PLAY, 상점, 배경 테마
class HomeScreen extends StatefulWidget {
  final bool adsEnabled;
  const HomeScreen({super.key, this.adsEnabled = true});

  /// 앱을 켰을 때 출석 보상을 받을 수 있으면 자동으로 창을 띄움 (테스트에서는 끔)
  static bool autoShowDaily = true;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(
      vsync: this, animationBehavior: AnimationBehavior.preserve, duration: const Duration(milliseconds: 2600))
    ..repeat(reverse: true);

  static bool _dailyShownThisRun = false;

  @override
  void initState() {
    super.initState();
    if (HomeScreen.autoShowDaily && !_dailyShownThisRun && GameData.instance.canClaimDaily) {
      _dailyShownThisRun = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showDailyRewardSheet(context);
      });
    }
  }

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  Future<void> _play() => _open(GameScreen(adsEnabled: widget.adsEnabled));

  Future<void> _playChallenge() => _open(GameScreen(adsEnabled: widget.adsEnabled, dailyChallenge: true));
  Future<void> _playTimeAttack() => _open(GameScreen(adsEnabled: widget.adsEnabled, timeAttack: true));

  /// 룰렛을 닫은 뒤, 아직 남은 회전이 있으면 알림을 한 번 권함
  Future<void> _openRoulette() async {
    await showRouletteSheet(context);
    if (!mounted) return;
    final data = GameData.instance;
    if (data.freeSpinReady || data.adSpinReady) return;
    await NotificationService.askOnce(context, reason: '내일 무료 룰렛이 다시 열리면 알려 드릴까요?');
  }

  static String _levelNote(int level) {
    if (LevelGenerator.isBossLevel(level)) {
      return '👑 보스 스테이지: ${regionForLevel(level).bossName} (이동 제한, 큰 보상)';
    }
    if (GameData.isSpecialLevel(level)) return '★ 스페셜 스테이지: 모든 병 모양 등장';
    if (LevelGenerator.isMysteryLevel(level)) return '❓ 물음표 레벨: 아래 칸 색이 숨어 있어요';
    final base =
        '${regionForLevel(level).label} · ${(level - 1) % Region.levelsPerRegion + 1}/${Region.levelsPerRegion}';
    if (LevelGenerator.isIceLevel(level)) return '$base · ❄ 얼음 병';
    if (LevelGenerator.isLockLevel(level)) return '$base · 🔒 자물쇠 병';
    return base;
  }

  Future<void> _openMap() => _open(WorldMapScreen(adsEnabled: widget.adsEnabled));

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 380),
      pageBuilder: (_, __, ___) => page,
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
                      const SizedBox(width: 8),
                      // 지금까지 모은 보물 수
                      Container(
                        padding: const EdgeInsets.fromLTRB(4, 2, 12, 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(color: const Color(0xFFC4B5FD).withValues(alpha: 0.6)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const TreasureIcon(color: 3, size: 26),
                            const SizedBox(width: 4),
                            Text('${data.treasures}',
                                key: const ValueKey('treasure_count'),
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                          ],
                        ),
                      ),
                      const Spacer(),
                      RoundIconButton(
                        key: const ValueKey('daily_button'),
                        icon: Icons.card_giftcard_rounded,
                        tooltip: '출석 보상',
                        badge: data.canClaimDaily ? '!' : null,
                        color: const Color(0xFFDB2777),
                        onTap: () => showDailyRewardSheet(context),
                      ),
                      const SizedBox(width: 10),
                      RoundIconButton(
                        key: const ValueKey('settings_button'),
                        icon: Icons.settings_rounded,
                        tooltip: '설정',
                        onTap: () => showSettingsSheet(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                // 다시 찾게 만드는 기능들
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    RoundIconButton(
                      key: const ValueKey('map_button'),
                      icon: Icons.map_rounded,
                      label: '월드 맵',
                      color: const Color(0xFF0EA5E9),
                      onTap: _openMap,
                    ),
                    RoundIconButton(
                      key: const ValueKey('challenge_button'),
                      icon: Icons.emoji_events_rounded,
                      label: '오늘의 도전',
                      badge: data.challengeDoneToday ? null : '!',
                      color: const Color(0xFFEA580C),
                      onTap: _playChallenge,
                    ),
                    RoundIconButton(
                      key: const ValueKey('missions_button'),
                      icon: Icons.track_changes_rounded,
                      label: '미션',
                      badge: data.claimableRewards > 0 ? '${data.claimableRewards}' : null,
                      color: const Color(0xFF16A34A),
                      onTap: () => showMissionsSheet(context),
                    ),
                    RoundIconButton(
                      key: const ValueKey('codex_button'),
                      icon: Icons.auto_stories_rounded,
                      label: '보물 도감',
                      badge: TreasureSet.all.any(data.canClaimSet) ? '!' : null,
                      color: const Color(0xFF7C3AED),
                      onTap: () => showCodexSheet(context),
                    ),
                    RoundIconButton(
                      key: const ValueKey('roulette_button'),
                      icon: Icons.casino_rounded,
                      label: '행운 룰렛',
                      badge: data.freeSpinReady ? '!' : null,
                      color: const Color(0xFFDB2777),
                      onTap: _openRoulette,
                    ),
                  ],
                ),
                const Spacer(flex: 2),
                // 타이틀 로고 (작은 화면에서는 로고가 줄어들어 버튼이 모두 들어감)
                Flexible(
                  flex: 12,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: AnimatedBuilder(
                      animation: _float,
                      builder: (context, child) => Transform.translate(
                        offset: Offset(0, -8 * Curves.easeInOut.transform(_float.value)),
                        child: child,
                      ),
                      child: _TitleLogo(skin: data.skin, accent: data.theme.accent),
                    ),
                  ),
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
                const SizedBox(height: 8),
                Text(
                  _levelNote(data.level),
                  key: const ValueKey('home_level_note'),
                  style: TextStyle(
                      color: LevelGenerator.isBossLevel(data.level)
                          ? const Color(0xFFFF8A80)
                          : GameData.isSpecialLevel(data.level)
                              ? const Color(0xFFFFD54F)
                              : Colors.white70,
                      fontSize: 14,
                      fontWeight: FontWeight.w800),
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
                      onTap: () => _openShop(ShopTabs.skins),
                    ),
                    const SizedBox(width: 16),
                    _menuButton(
                      key: const ValueKey('theme_button'),
                      icon: Icons.palette_rounded,
                      label: '배경 테마',
                      color: data.theme.accent,
                      onTap: () => _openShop(ShopTabs.themes),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                // 8차: 타임어택
                Button3D(
                  key: const ValueKey('time_attack_button'),
                  onTap: _playTimeAttack,
                  color: const Color(0xFFE11D48),
                  shadowColor: const Color(0xFF881337),
                  height: 54,
                  width: 296,
                  depth: 6,
                  radius: BorderRadius.circular(20),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.timer_rounded, color: Colors.white, size: 24),
                      const SizedBox(width: 6),
                      const Text('타임어택',
                          style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)),
                      if (data.timeAttackBest > 0) ...[
                        const SizedBox(width: 8),
                        Text('최고 ${data.timeAttackBest}판',
                            style:
                                const TextStyle(color: Color(0xFFFFE4E6), fontSize: 13, fontWeight: FontWeight.w800)),
                      ],
                    ],
                  ),
                ),
                const Spacer(flex: 3),
              ],
            ),
          ),
        ),
      ),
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
