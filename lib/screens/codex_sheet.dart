import 'package:flutter/material.dart';
import '../models/game_data.dart';
import '../utils/sound_manager.dart';
import '../widgets/game_ui.dart';
import '../widgets/treasure.dart';

/// 보물 도감: 색깔별 보물 10가지와 세트 보상
Future<void> showCodexSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _CodexSheet(),
  );
}

class _CodexSheet extends StatelessWidget {
  const _CodexSheet();

  @override
  Widget build(BuildContext context) {
    final data = GameData.instance;
    return ListenableBuilder(
      listenable: data,
      builder: (context, _) {
        final found = data.treasureCounts.where((c) => c > 0).length;
        return DraggableScrollableSheet(
          initialChildSize: 0.86,
          maxChildSize: 0.95,
          minChildSize: 0.5,
          expand: false,
          builder: (context, scroll) => Container(
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [data.theme.panel, Color.lerp(data.theme.panel, Colors.black, 0.45)!],
              ),
              border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
            ),
            child: ListView(
              key: const ValueKey('codex_list'),
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.auto_stories_rounded, color: Color(0xFFFFD54F), size: 28),
                    const SizedBox(width: 8),
                    const Text('보물 도감',
                        style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
                    const Spacer(),
                    Text('$found / ${GameData.treasureColors} 발견',
                        key: const ValueKey('codex_found'),
                        style: const TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 4),
                const Text('병을 한 색으로 채우면 그 색의 보물이 생겨요. 세트를 모으면 특별한 선물!',
                    style: TextStyle(color: Colors.white60, fontSize: 13)),
                const SizedBox(height: 14),
                GridView.count(
                  crossAxisCount: 5,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 6,
                  childAspectRatio: 0.72,
                  children: [
                    for (int c = 0; c < GameData.treasureColors; c++)
                      _TreasureCell(color: c, count: data.treasureCounts[c]),
                  ],
                ),
                const SizedBox(height: 18),
                const Text('세트 보상', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                for (final set in TreasureSet.all) _SetCard(set: set),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TreasureCell extends StatelessWidget {
  final int color;
  final int count;
  const _TreasureCell({required this.color, required this.count});

  @override
  Widget build(BuildContext context) {
    final have = count > 0;
    return Container(
      key: ValueKey('codex_cell_$color'),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: have ? const Color(0xFFFFD54F).withValues(alpha: 0.55) : Colors.white.withValues(alpha: 0.1)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(
            child: Opacity(
              opacity: have ? 1 : 0.22,
              child: ColorFiltered(
                colorFilter: have
                    ? const ColorFilter.mode(Colors.transparent, BlendMode.dst)
                    : const ColorFilter.mode(Colors.black, BlendMode.srcATop),
                child: FittedBox(child: TreasureIcon(color: color, size: 44)),
              ),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(have ? treasureName(color) : '???',
                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
          ),
          Text('x$count',
              style: TextStyle(
                  color: have ? const Color(0xFFFFE082) : Colors.white38, fontSize: 11, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

class _SetCard extends StatelessWidget {
  final TreasureSet set;
  const _SetCard({required this.set});

  String get _rewardText {
    final parts = <String>[
      if (set.skin != null) set.skin!.label,
      if (set.theme != null) '${set.theme!.label} 배경',
      '${set.coins}코인',
    ];
    return parts.join(' + ');
  }

  @override
  Widget build(BuildContext context) {
    final data = GameData.instance;
    final progress = set.progressOf(data.treasureCounts);
    final claimed = data.claimedSets.contains(set.id);
    final ready = data.canClaimSet(set);
    return Container(
      key: ValueKey('set_${set.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: ready ? 0.15 : 0.28),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color: ready ? const Color(0xFFFFD54F) : Colors.white.withValues(alpha: 0.12), width: ready ? 2 : 1),
        boxShadow: ready ? [BoxShadow(color: const Color(0xFFFFD54F).withValues(alpha: 0.3), blurRadius: 16)] : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(set.name, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)),
              const SizedBox(width: 8),
              Expanded(
                child: Text('색마다 ${set.need}개',
                    style: const TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.w600)),
              ),
              if (claimed)
                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.check_circle_rounded, color: Color(0xFF4ADE80), size: 20),
                    SizedBox(width: 4),
                    Text('받음', style: TextStyle(color: Color(0xFF4ADE80), fontWeight: FontWeight.w800)),
                  ],
                )
              else
                Button3D(
                  key: ValueKey('claim_${set.id}'),
                  onTap: ready
                      ? () {
                          final got = data.claimSet(set);
                          if (got == null) return;
                          SoundManager.play(Sfx.setComplete);
                          SoundManager.haptic(HapticKind.heavy);
                          ScaffoldMessenger.maybeOf(context)
                            ?..hideCurrentSnackBar()
                            ..showSnackBar(SnackBar(content: Text('${set.name} 완성! $got 받았어요')));
                        }
                      : null,
                  color: ready ? const Color(0xFFF59E0B) : const Color(0xFF475569),
                  shadowColor: ready ? const Color(0xFFB45309) : const Color(0xFF1E293B),
                  height: 36,
                  width: 74,
                  depth: 4,
                  radius: BorderRadius.circular(12),
                  child: Text(ready ? '받기' : '${(progress * 100).floor()}%',
                      style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final c in set.colors)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Opacity(opacity: data.treasureCounts[c] > 0 ? 1 : 0.3, child: TreasureIcon(color: c, size: 24)),
                    Text(' ${data.treasureCounts[c].clamp(0, set.need)}/${set.need}',
                        style: TextStyle(
                            color: data.treasureCounts[c] >= set.need ? const Color(0xFF4ADE80) : Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: Colors.white12,
              color: claimed ? const Color(0xFF4ADE80) : const Color(0xFFFFD54F),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.card_giftcard_rounded, color: Color(0xFFF9A8D4), size: 16),
              const SizedBox(width: 4),
              Expanded(
                child: Text(_rewardText,
                    style: const TextStyle(color: Color(0xFFF9A8D4), fontSize: 12.5, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
