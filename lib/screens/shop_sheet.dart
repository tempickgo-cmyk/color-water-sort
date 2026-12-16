import 'package:flutter/material.dart';
import '../models/cosmetics.dart';
import '../models/game_data.dart';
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

class _ShopSheet extends StatelessWidget {
  final int initialTab;
  const _ShopSheet({required this.initialTab});

  @override
  Widget build(BuildContext context) {
    final data = GameData.instance;
    return ListenableBuilder(
      listenable: data,
      builder: (context, _) => DefaultTabController(
        length: 2,
        initialIndex: initialTab,
        child: Container(
          height: MediaQuery.of(context).size.height * 0.78,
          decoration: BoxDecoration(
            color: data.theme.panel,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(color: Colors.white24),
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
                padding: const EdgeInsets.fromLTRB(20, 14, 16, 6),
                child: Row(
                  children: [
                    const Icon(Icons.storefront_rounded, color: Colors.white, size: 26),
                    const SizedBox(width: 8),
                    const Text('상점', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
                    const Spacer(),
                    CoinPill(coins: data.coins),
                  ],
                ),
              ),
              TabBar(
                indicatorColor: data.theme.accent,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white54,
                labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                tabs: const [Tab(text: '병 스킨'), Tab(text: '배경 테마')],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _grid([
                      for (final s in BottleSkin.values)
                        _ShopItem(
                          title: s.label,
                          price: s.price,
                          owned: data.ownedSkins.contains(s),
                          inUse: data.skin == s,
                          preview: FittedBox(
                            child: BottleView(
                              skin: s,
                              segments: const [
                                WaterSegment(1, 1),
                                WaterSegment(2, 1),
                                WaterSegment(0, 1),
                                WaterSegment(3, 1)
                              ],
                            ),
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
                          title: t.label,
                          price: t.price,
                          owned: data.ownedThemes.contains(t),
                          inUse: data.theme == t,
                          preview: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: CustomPaint(painter: BackgroundPainter(t, 0.25), size: const Size(110, 150)),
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
      padding: const EdgeInsets.all(16),
      crossAxisCount: 2,
      mainAxisSpacing: 14,
      crossAxisSpacing: 14,
      childAspectRatio: 0.62,
      children: items,
    );
  }

  void _buy(BuildContext context, bool ok) {
    if (ok) {
      SoundManager.play(Sfx.corkPop);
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
  final String title;
  final int price;
  final bool owned;
  final bool inUse;
  final Widget preview;
  final VoidCallback onSelect;
  final VoidCallback onBuy;
  final VoidCallback onAd;

  const _ShopItem({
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
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: inUse ? const Color(0xFFFFD54F) : Colors.white.withValues(alpha: 0.15),
          width: inUse ? 2.5 : 1,
        ),
      ),
      child: Column(
        children: [
          Expanded(child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Center(child: preview))),
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
          const SizedBox(height: 8),
          if (inUse)
            _tag('사용 중', const Color(0xFF16A34A))
          else if (owned)
            _action('선택', const Color(0xFF6366F1), onSelect)
          else ...[
            _action('', const Color(0xFFF59E0B), onBuy, coins: price),
            const SizedBox(height: 4),
            _action('🎬 광고로 열기', const Color(0xFF0EA5E9), onAd, small: true),
          ],
        ],
      ),
    );
  }

  Widget _tag(String text, Color c) => Container(
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: c.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(12)),
        child: Text(text, style: TextStyle(color: c, fontWeight: FontWeight.w900)),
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
