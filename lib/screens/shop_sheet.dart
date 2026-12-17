import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/cosmetics.dart';
import '../models/game_data.dart';
import '../widgets/skin_aura.dart';
import '../utils/ad_helper.dart';
import '../utils/sound_manager.dart';
import '../widgets/bottle_painter.dart';
import '../widgets/game_ui.dart';
import '../widgets/theme_background.dart';

/// 상점 / 테마 팝업. [initialTab] 0 = 병 스킨, 1 = 배경 테마
Future<void> showShopSheet(BuildContext context, {int initialTab = 0}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ShopSheet(initialTab: initialTab),
  );
}

/// 7차: 가격으로 정하는 희귀도 (카드 테두리·빛 색)
enum Rarity {
  basic('기본', Color(0xFF94A3B8)),
  common('일반', Color(0xFF34D399)),
  rare('희귀', Color(0xFF38BDF8)),
  epic('영웅', Color(0xFFC084FC)),
  legend('전설', Color(0xFFFBBF24));

  const Rarity(this.label, this.color);
  final String label;
  final Color color;

  static Rarity ofPrice(int price) => price <= 0
      ? basic
      : price <= 350
          ? common
          : price <= 550
              ? rare
              : price <= 650
                  ? epic
                  : legend;
}

class _ShopSheet extends StatefulWidget {
  final int initialTab;
  const _ShopSheet({required this.initialTab});

  @override
  State<_ShopSheet> createState() => _ShopSheetState();
}

class _ShopSheetState extends State<_ShopSheet> with TickerProviderStateMixin {
  // 카드 미리보기 애니메이션 (병이 살짝 떠오르고 빛이 지나감)
  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(seconds: 3))
    ..repeat();
  // 8차: 등급 이펙트 (빛줄기·반짝이가 천천히 돎)
  late final AnimationController _aura = AnimationController(vsync: this, duration: const Duration(seconds: 6))
    ..repeat();

  @override
  void dispose() {
    _anim.dispose();
    _aura.dispose();
    super.dispose();
  }

  static const _previewWater = [WaterSegment(1, 1), WaterSegment(2, 1), WaterSegment(0, 1), WaterSegment(3, 1)];

  @override
  Widget build(BuildContext context) {
    final data = GameData.instance;
    return ListenableBuilder(
      listenable: data,
      builder: (context, _) => DefaultTabController(
        length: 2,
        initialIndex: widget.initialTab,
        child: Container(
          // 로비 버튼 이름이 반쯤 가려지지 않도록 화면 대부분을 덮음
          height: MediaQuery.of(context).size.height * 0.9,
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.lerp(data.theme.panel, data.theme.accent, 0.18)!,
                Color.lerp(data.theme.panel, Colors.black, 0.5)!
              ],
            ),
            border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 30)],
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(color: Colors.white30, borderRadius: BorderRadius.circular(3)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 16, 4),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(colors: [Color(0xFFFDE68A), Color(0xFFF59E0B)]),
                        boxShadow: [BoxShadow(color: const Color(0xFFF59E0B).withValues(alpha: 0.6), blurRadius: 12)],
                      ),
                      child: const Icon(Icons.storefront_rounded, color: Color(0xFF7C2D12), size: 22),
                    ),
                    const SizedBox(width: 10),
                    const Text('상점', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
                    const Spacer(),
                    CoinPill(coins: data.coins),
                  ],
                ),
              ),
              Container(
                margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: TabBar(
                  indicator: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    gradient:
                        LinearGradient(colors: [data.theme.accent, Color.lerp(data.theme.accent, Colors.white, 0.25)!]),
                  ),
                  indicatorSize: TabBarIndicatorSize.tab,
                  dividerColor: Colors.transparent,
                  labelColor: Colors.white,
                  unselectedLabelColor: Colors.white60,
                  labelStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                  tabs: const [Tab(text: '병 스킨', height: 40), Tab(text: '배경 테마', height: 40)],
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _grid([
                      for (final s in BottleSkin.values)
                        _ShopItem(
                          key: ValueKey('shop_skin_${s.name}'),
                          anim: _anim,
                          title: s.label,
                          price: s.price,
                          owned: data.ownedSkins.contains(s),
                          inUse: data.skin == s,
                          preview: (t) => Transform.translate(
                            offset: Offset(0, -5 * math.sin(t * 2 * math.pi)),
                            child: FittedBox(
                                child: SkinAura(
                                    skin: s,
                                    anim: _aura,
                                    strength: 1.15,
                                    child: BottleView(skin: s, segments: _previewWater))),
                          ),
                          onSelect: () => data.selectSkin(s),
                          onBuy: () => _buy(context, data.buySkin(s)),
                          onAd: () => AdHelper.showRewarded(context, onRewardEarned: () {
                            data.unlockSkin(s);
                            _celebrate(context, '${s.label} 획득!');
                          }),
                        ),
                    ]),
                    _grid([
                      for (final t in BgTheme.values)
                        _ShopItem(
                          key: ValueKey('shop_theme_${t.name}'),
                          anim: _anim,
                          title: t.label,
                          price: t.price,
                          owned: data.ownedThemes.contains(t),
                          inUse: data.theme == t,
                          preview: (v) => ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: CustomPaint(painter: BackgroundPainter(t, v), size: const Size(120, 170)),
                          ),
                          onSelect: () => data.selectTheme(t),
                          onBuy: () => _buy(context, data.buyTheme(t)),
                          onAd: () => AdHelper.showRewarded(context, onRewardEarned: () {
                            data.unlockTheme(t);
                            _celebrate(context, '${t.label} 획득!');
                          }),
                        ),
                    ]),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _grid(List<Widget> items) {
    return GridView.count(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      crossAxisCount: 2,
      mainAxisSpacing: 14,
      crossAxisSpacing: 12,
      childAspectRatio: 0.58,
      children: items,
    );
  }

  void _buy(BuildContext context, bool ok) {
    if (ok) {
      SoundManager.play(Sfx.unlock);
      SoundManager.haptic(HapticKind.medium);
      _celebrate(context, '구매 완료!');
    } else {
      SoundManager.haptic(HapticKind.heavy);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('코인이 부족해요. 레벨을 깨거나 광고로 열 수 있어요.')));
    }
  }

  void _celebrate(BuildContext context, String text) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('✨ $text')));
  }
}

class _ShopItem extends StatelessWidget {
  final Animation<double> anim;
  final String title;
  final int price;
  final bool owned;
  final bool inUse;
  final Widget Function(double t) preview;
  final VoidCallback onSelect;
  final VoidCallback onBuy;
  final VoidCallback onAd;

  const _ShopItem({
    super.key,
    required this.anim,
    required this.title,
    required this.price,
    required this.owned,
    required this.inUse,
    required this.preview,
    required this.onSelect,
    required this.onBuy,
    required this.onAd,
  });

  @override
  Widget build(BuildContext context) {
    final rarity = Rarity.ofPrice(price);
    final c = rarity.color;
    // 희귀도 색 그라데이션 테두리 + 안쪽 빛
    return Container(
      padding: EdgeInsets.all(inUse ? 2.5 : 1.6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: inUse
              ? const [Color(0xFFFFF59D), Color(0xFFFFB300), Color(0xFFFFF59D)]
              : [Color.lerp(c, Colors.white, 0.45)!, c.withValues(alpha: 0.5), Color.lerp(c, Colors.white, 0.3)!],
        ),
        boxShadow: [
          BoxShadow(
              color: (inUse ? const Color(0xFFFFC107) : c).withValues(alpha: inUse ? 0.55 : 0.28),
              blurRadius: inUse ? 18 : 10),
        ],
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: RadialGradient(
            center: const Alignment(0, -0.25),
            radius: 0.95,
            colors: [Color.lerp(c, const Color(0xFF0F172A), 0.45)!, const Color(0xFF0F172A).withValues(alpha: 0.92)],
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 26, 10, 10),
              child: Column(
                children: [
                  Expanded(
                    child: AnimatedBuilder(
                      animation: anim,
                      builder: (context, _) {
                        final t = anim.value;
                        return Stack(
                          alignment: Alignment.center,
                          children: [
                            // 받침 빛
                            Positioned(
                              bottom: 2,
                              child: Container(
                                width: 86,
                                height: 18,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(40),
                                  gradient: RadialGradient(colors: [c.withValues(alpha: 0.75), c.withValues(alpha: 0)]),
                                ),
                              ),
                            ),
                            Padding(padding: const EdgeInsets.only(bottom: 8), child: preview(t)),
                            // 반짝 지나가는 빛
                            Positioned.fill(
                              child: IgnorePointer(
                                child: CustomPaint(painter: _SweepPainter(t, owned || inUse ? 0.10 : 0.16)),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(title,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15)),
                  const SizedBox(height: 8),
                  if (inUse)
                    _tag('사용 중', const Color(0xFF4ADE80))
                  else if (owned)
                    _action('선택', const Color(0xFF6366F1), onSelect)
                  else ...[
                    _action('', const Color(0xFFF59E0B), onBuy, coins: price),
                    const SizedBox(height: 5),
                    _action('🎬 광고로 열기', const Color(0xFF0EA5E9), onAd, small: true),
                  ],
                ],
              ),
            ),
            // 희귀도 띠
            Positioned(
              left: 8,
              top: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: c.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: c.withValues(alpha: 0.8)),
                ),
                child: Text(rarity.label,
                    style:
                        TextStyle(color: Color.lerp(c, Colors.white, 0.35), fontSize: 11, fontWeight: FontWeight.w900)),
              ),
            ),
            // 착용 중 / 보유 표시
            if (inUse || owned)
              Positioned(
                right: 8,
                top: 7,
                child: Container(
                  key: inUse ? const ValueKey('shop_in_use') : null,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: inUse ? const Color(0xFF22C55E) : Colors.white24,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: Icon(inUse ? Icons.check_rounded : Icons.inventory_2_rounded, size: 13, color: Colors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _tag(String text, Color c) => Container(
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: c.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: c.withValues(alpha: 0.7)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.check_circle_rounded, color: c, size: 17),
          const SizedBox(width: 5),
          Text(text, style: TextStyle(color: c, fontWeight: FontWeight.w900)),
        ]),
      );

  Widget _action(String text, Color c, VoidCallback onTap, {int? coins, bool small = false}) {
    return Button3D(
      onTap: onTap,
      color: c,
      shadowColor: Color.lerp(c, Colors.black, 0.35)!,
      height: small ? 30 : 36,
      depth: 3,
      radius: BorderRadius.circular(12),
      child: coins != null
          ? Row(mainAxisSize: MainAxisSize.min, children: [
              const CoinIcon(size: 18),
              const SizedBox(width: 5),
              Text('$coins', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15)),
            ])
          : Text(text, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: small ? 12 : 14)),
    );
  }
}

/// 카드 위를 비스듬히 지나가는 반짝임
class _SweepPainter extends CustomPainter {
  final double t;
  final double alpha;
  _SweepPainter(this.t, this.alpha);

  @override
  void paint(Canvas canvas, Size size) {
    final u = (t * 1.6) % 1.6 - 0.3; // 쉬는 시간 포함
    if (u < -0.2 || u > 1.2) return;
    final x = size.width * u;
    final band = Path()
      ..moveTo(x - 14, size.height)
      ..lineTo(x + 6, size.height)
      ..lineTo(x + 46, 0)
      ..lineTo(x + 26, 0)
      ..close();
    canvas.drawPath(
      band,
      Paint()
        ..color = Colors.white.withValues(alpha: alpha)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
  }

  @override
  bool shouldRepaint(_SweepPainter old) => old.t != t;
}
