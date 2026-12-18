import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/game_data.dart';
import '../models/world.dart';
import '../utils/level_generator.dart';
import '../utils/sound_manager.dart';
import '../widgets/game_ui.dart';
import '../widgets/region_background.dart';
import 'game_screen.dart';

/// 월드 맵: 지역마다 20레벨, 깬 레벨은 다시 하기, 현재 레벨에서 이어 하기
class WorldMapScreen extends StatefulWidget {
  final bool adsEnabled;
  const WorldMapScreen({super.key, this.adsEnabled = true});

  @override
  State<WorldMapScreen> createState() => _WorldMapScreenState();
}

class _WorldMapScreenState extends State<WorldMapScreen> with SingleTickerProviderStateMixin {
  static const double nodeGap = 84;
  static const double bannerH = 96;
  static const double areaH = Region.levelsPerRegion * nodeGap + bannerH;

  late final AnimationController _pulse = AnimationController(
      vsync: this, animationBehavior: AnimationBehavior.preserve, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);
  late final ScrollController _scroll;

  @override
  void initState() {
    super.initState();
    final level = GameData.instance.level;
    final area = areaIndexOf(level);
    final k = (level - 1) % Region.levelsPerRegion;
    _scroll = ScrollController(initialScrollOffset: math.max(0, area * areaH + nodeGap * (k + 0.5) - 260));
  }

  @override
  void dispose() {
    _pulse.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _play(int level) async {
    SoundManager.play(Sfx.tap);
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => GameScreen(adsEnabled: widget.adsEnabled, startLevel: level),
    ));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final data = GameData.instance;
    // 지금 지역 다음 지역 하나까지 보여 줌 (잠긴 미리보기)
    final areas = areaIndexOf(data.level) + 2;
    final region = regionForLevel(data.level);
    return Scaffold(
      body: RegionBackground(
        region: region,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                child: Row(
                  children: [
                    RoundIconButton(
                      key: const ValueKey('map_back'),
                      icon: Icons.arrow_back_rounded,
                      tooltip: '로비로',
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 12),
                    const Icon(Icons.map_rounded, color: Colors.white, size: 26),
                    const SizedBox(width: 6),
                    const Text('월드 맵',
                        style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
                    const Spacer(),
                    CoinPill(coins: data.coins),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  key: const ValueKey('map_list'),
                  controller: _scroll,
                  reverse: true,
                  itemCount: areas,
                  itemExtent: areaH,
                  itemBuilder: (context, a) => _area(a, data.level),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _area(int a, int current) {
    final region = Region.values[a % Region.values.length];
    final lap = a ~/ Region.values.length + 1;
    final first = a * Region.levelsPerRegion + 1;
    final last = first + Region.levelsPerRegion - 1;
    final locked = first > current;
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      double xOf(int k) => w / 2 + math.sin(k * 0.85) * w * 0.28;
      double yOf(int k) => areaH - nodeGap * (k + 0.5);
      return Stack(
        children: [
          // 지역 색 띠
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    region.top.withValues(alpha: 0.55),
                    region.bottom.withValues(alpha: 0.35),
                  ],
                ),
              ),
            ),
          ),
          // 길 (점선)
          Positioned.fill(
            child: CustomPaint(
              painter: _PathPainter(
                  [for (int k = 0; k < Region.levelsPerRegion; k++) Offset(xOf(k), yOf(k))], region.accent),
            ),
          ),
          // 지역 이름 배너
          Positioned(
            left: 16,
            right: 16,
            top: 14,
            height: bannerH - 24,
            child: Container(
              key: ValueKey('region_banner_$a'),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: LinearGradient(colors: [region.accent, Color.lerp(region.accent, Colors.black, 0.45)!]),
                border: Border.all(color: Colors.white.withValues(alpha: 0.4), width: 1.5),
                boxShadow: [BoxShadow(color: region.accent.withValues(alpha: 0.4), blurRadius: 18)],
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Icon(locked ? Icons.lock_rounded : region.icon, color: Colors.white, size: 34),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(lap > 1 ? '${region.label} $lap' : region.label,
                            style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                        Text(locked ? '레벨 ${first - 1}을 깨면 열려요' : '레벨 $first ~ $last',
                            style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          for (int k = 0; k < Region.levelsPerRegion; k++) _node(first + k, current, xOf(k), yOf(k), region),
        ],
      );
    });
  }

  Widget _node(int level, int current, double x, double y, Region region) {
    final cleared = level < current;
    final isCurrent = level == current;
    final locked = level > current;
    final special = GameData.isSpecialLevel(level);
    final mystery = LevelGenerator.isMysteryLevel(level);
    final boss = LevelGenerator.isBossLevel(level);
    final ice = LevelGenerator.isIceLevel(level);
    final lock = LevelGenerator.isLockLevel(level);
    final size = boss ? 66.0 : 56.0;
    Widget circle = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.3, -0.4),
          colors: locked
              ? [const Color(0xFF64748B), const Color(0xFF334155)]
              : cleared
                  ? [const Color(0xFFFFF59D), const Color(0xFFF59E0B)]
                  : boss
                      ? [const Color(0xFFFCA5A5), const Color(0xFFB91C1C)]
                      : [Color.lerp(region.accent, Colors.white, 0.4)!, region.accent],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: locked ? 0.3 : 0.9), width: 3),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 8, offset: const Offset(0, 4)),
          if (isCurrent) BoxShadow(color: region.accent.withValues(alpha: 0.8), blurRadius: 18, spreadRadius: 2),
        ],
      ),
      alignment: Alignment.center,
      child: locked
          ? const Icon(Icons.lock_rounded, color: Colors.white54, size: 22)
          : Text('$level',
              style: TextStyle(
                  color: cleared ? const Color(0xFF78350F) : Colors.white,
                  fontSize: level >= 100 ? 16 : 20,
                  fontWeight: FontWeight.w900)),
    );
    if (isCurrent) {
      circle = ScaleTransition(
        scale: Tween(begin: 1.0, end: 1.12).animate(CurvedAnimation(parent: _pulse, curve: Curves.easeInOut)),
        child: circle,
      );
    }
    return Positioned(
      left: x - size / 2,
      top: y - size / 2,
      width: size,
      height: size + 18,
      child: GestureDetector(
        key: ValueKey('map_node_$level'),
        behavior: HitTestBehavior.opaque,
        onTap: locked ? () => SoundManager.play(Sfx.error) : () => _play(level),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            circle,
            if (special || mystery || boss || ice || lock)
              Positioned(
                right: -6,
                top: -6,
                child: Container(
                  key: ValueKey('map_badge_$level'),
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: boss
                        ? const Color(0xFFDC2626)
                        : special
                            ? const Color(0xFFFFD54F)
                            : mystery
                                ? const Color(0xFF7C3AED)
                                : ice
                                    ? const Color(0xFF38BDF8)
                                    : const Color(0xFFB45309),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: boss
                      ? const Icon(Icons.whatshot_rounded, size: 16, color: Colors.white)
                      : special
                          ? const Icon(Icons.star_rounded, size: 14, color: Color(0xFF78350F))
                          : mystery
                              ? const Text('?',
                                  style: TextStyle(
                                      color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900, height: 1.1))
                              : Icon(ice ? Icons.ac_unit_rounded : Icons.lock_rounded, size: 13, color: Colors.white),
                ),
              ),
            if (cleared)
              Positioned(
                left: 0,
                right: 0,
                top: size - 4,
                child: const Icon(Icons.star_rounded, size: 18, color: Color(0xFFFFD54F)),
              ),
            if (isCurrent)
              Positioned(
                left: -20,
                right: -20,
                top: size + 2,
                child: const Text('지금 여기',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900)),
              ),
          ],
        ),
      ),
    );
  }
}

class _PathPainter extends CustomPainter {
  final List<Offset> points;
  final Color color;
  _PathPainter(this.points, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final dot = Paint()..color = Colors.white.withValues(alpha: 0.5);
    final glow = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    // 다음 지역으로 이어지는 길 (위쪽 끝까지)
    final all = [...points, Offset(size.width / 2, -_WorldMapScreenState.nodeGap / 2)];
    for (int i = 0; i < all.length - 1; i++) {
      final a = all[i], b = all[i + 1];
      final dist = (b - a).distance;
      for (double d = 0; d < dist; d += 12) {
        final p = Offset.lerp(a, b, d / dist)!;
        canvas.drawCircle(p, 5, glow);
        canvas.drawCircle(p, 3, dot);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PathPainter old) => old.color != color || old.points.length != points.length;
}
