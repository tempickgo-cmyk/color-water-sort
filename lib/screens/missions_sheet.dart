import 'package:flutter/material.dart';
import '../models/game_data.dart';
import '../models/missions.dart';
import '../utils/sound_manager.dart';
import '../widgets/game_ui.dart';

/// 오늘의 미션(매일 3개)과 업적 배지
Future<void> showMissionsSheet(BuildContext context, {int initialTab = 0}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _MissionsSheet(initialTab: initialTab),
  );
}

class _MissionsSheet extends StatefulWidget {
  final int initialTab;
  const _MissionsSheet({required this.initialTab});

  @override
  State<_MissionsSheet> createState() => _MissionsSheetState();
}

class _MissionsSheetState extends State<_MissionsSheet> {
  late int _tab = widget.initialTab;

  void _snack(String text) {
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 2)));
  }

  @override
  Widget build(BuildContext context) {
    final data = GameData.instance;
    return ListenableBuilder(
      listenable: data,
      builder: (context, _) => DraggableScrollableSheet(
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
            key: const ValueKey('missions_list'),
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
              const Row(
                children: [
                  Icon(Icons.track_changes_rounded, color: Color(0xFFFFD54F), size: 28),
                  SizedBox(width: 8),
                  Text('미션과 업적', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
                ],
              ),
              const SizedBox(height: 12),
              // 탭
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    for (final (i, label) in [(0, '오늘의 미션'), (1, '업적 배지')])
                      Expanded(
                        child: GestureDetector(
                          key: ValueKey('missions_tab_$i'),
                          onTap: () {
                            SoundManager.play(Sfx.tap);
                            setState(() => _tab = i);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: _tab == i ? data.theme.accent : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.center,
                            child: Text(label,
                                style: TextStyle(
                                    color: _tab == i ? Colors.white : Colors.white60,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800)),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (_tab == 0) ..._missions(data) else ..._achievements(data),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _missions(GameData data) {
    final missions = data.todayMissions;
    return [
      const Text('날마다 새 미션 3개가 나와요. 모두 끝내면 보너스!', style: TextStyle(color: Colors.white60, fontSize: 13)),
      const SizedBox(height: 10),
      for (int i = 0; i < missions.length; i++) _missionCard(data, i, missions[i]),
      const SizedBox(height: 6),
      _bonusCard(data),
    ];
  }

  Widget _missionCard(GameData data, int i, MissionDef m) {
    final progress = data.missionProgress(i);
    final done = data.missionDone(i);
    final claimed = data.missionClaimedAt(i);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: done && !claimed ? 0.14 : 0.07),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color: done && !claimed
                ? const Color(0xFFFFD54F).withValues(alpha: 0.8)
                : Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: (claimed ? Colors.white24 : const Color(0xFF6366F1)).withValues(alpha: 0.6),
            ),
            child: Icon(claimed ? Icons.check_rounded : _iconOf(m.stat), color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.label,
                    key: ValueKey('mission_label_$i'),
                    style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: progress / m.goal,
                    minHeight: 8,
                    backgroundColor: Colors.black.withValues(alpha: 0.35),
                    valueColor: AlwaysStoppedAnimation(done ? const Color(0xFF22C55E) : const Color(0xFF60A5FA)),
                  ),
                ),
                const SizedBox(height: 3),
                Text('$progress / ${m.goal}  ·  ${m.coins}코인',
                    style: const TextStyle(color: Colors.white60, fontSize: 12, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          _claimButton(
            key: ValueKey('mission_claim_$i'),
            label: claimed ? '받음' : (done ? '받기' : '진행 중'),
            enabled: done && !claimed,
            onTap: () {
              final got = data.claimMission(i);
              if (got > 0) {
                SoundManager.play(Sfx.coin);
                _snack('+$got코인을 받았어요!');
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _bonusCard(GameData data) {
    final can = data.canClaimMissionBonus;
    final got = data.missionBonus;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(colors: [
          const Color(0xFFF59E0B).withValues(alpha: can ? 0.45 : 0.18),
          const Color(0xFFDB2777).withValues(alpha: can ? 0.45 : 0.18),
        ]),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          const Icon(Icons.redeem_rounded, color: Color(0xFFFFD54F), size: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '3개 모두 끝내면 보너스\n${MissionDef.bonusCoins}코인 + 힌트 ${MissionDef.bonusHints}개',
              style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800),
            ),
          ),
          _claimButton(
            key: const ValueKey('mission_bonus'),
            label: got ? '받음' : '받기',
            enabled: can,
            onTap: () {
              if (data.claimMissionBonus()) {
                SoundManager.play(Sfx.jackpot);
                _snack('보너스 ${MissionDef.bonusCoins}코인과 힌트 ${MissionDef.bonusHints}개를 받았어요!');
              }
            },
          ),
        ],
      ),
    );
  }

  List<Widget> _achievements(GameData data) {
    final total = Achievement.all.fold<int>(0, (s, a) => s + a.tiers.length);
    final reached = Achievement.all.fold<int>(0, (s, a) => s + data.achReached(a));
    return [
      Text('배지 $reached / $total 획득 · 단계마다 보상을 받을 수 있어요',
          key: const ValueKey('ach_summary'), style: const TextStyle(color: Colors.white60, fontSize: 13)),
      const SizedBox(height: 10),
      for (final a in Achievement.all) _achCard(data, a),
    ];
  }

  Widget _achCard(GameData data, Achievement a) {
    final value = data.achValue(a);
    final reached = data.achReached(a);
    final claimed = data.achClaimedTiers(a);
    final can = data.canClaimAch(a);
    final next = reached < a.tiers.length ? a.tiers[reached] : a.tiers.last;
    final prev = reached == 0 ? 0 : a.tiers[reached - 1];
    final frac = reached >= a.tiers.length ? 1.0 : ((value - prev) / (next - prev)).clamp(0.0, 1.0);
    final badgeColor = reached == 0 ? Colors.white24 : tierColors[reached - 1];
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: can ? 0.14 : 0.07),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color: can ? const Color(0xFFFFD54F).withValues(alpha: 0.8) : Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        children: [
          // 배지 (단계 색)
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [Color.lerp(badgeColor, Colors.white, 0.4)!, badgeColor]),
              boxShadow: reached > 0 ? [BoxShadow(color: badgeColor.withValues(alpha: 0.6), blurRadius: 12)] : null,
              border: Border.all(color: Colors.white.withValues(alpha: 0.7), width: 2),
            ),
            child: Icon(a.icon, color: reached > 0 ? const Color(0xFF1E293B) : Colors.white54, size: 26),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(a.name,
                          style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
                    ),
                    const SizedBox(width: 6),
                    for (int t = 0; t < a.tiers.length; t++)
                      Padding(
                        padding: const EdgeInsets.only(right: 2),
                        child: Icon(Icons.star_rounded,
                            size: 13, color: t < reached ? tierColors[t] : Colors.white.withValues(alpha: 0.18)),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: frac,
                    minHeight: 7,
                    backgroundColor: Colors.black.withValues(alpha: 0.35),
                    valueColor:
                        AlwaysStoppedAnimation(reached >= a.tiers.length ? tierColors.last : const Color(0xFFA78BFA)),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  reached >= a.tiers.length
                      ? '모든 단계 달성! ($value${a.unit})'
                      : '$value / $next${a.unit} · 다음 배지 ${tierNames[reached]}',
                  style: const TextStyle(color: Colors.white60, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          _claimButton(
            key: ValueKey('ach_claim_${a.id}'),
            label: can ? '받기' : (claimed > 0 ? '${tierNames[claimed - 1]} 배지' : '잠김'),
            enabled: can,
            onTap: () {
              final got = data.claimAchievement(a);
              if (got != null) {
                SoundManager.play(Sfx.setComplete);
                _snack('${a.name} 배지! $got');
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _claimButton({required Key key, required String label, required bool enabled, required VoidCallback onTap}) {
    return Button3D(
      key: key,
      onTap: enabled ? onTap : null,
      color: enabled ? const Color(0xFF22C55E) : const Color(0xFF475569),
      shadowColor: enabled ? const Color(0xFF15803D) : const Color(0xFF1E293B),
      height: 40,
      width: 74,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800)),
      ),
    );
  }

  static IconData _iconOf(Stat s) => switch (s) {
        Stat.bottles => Icons.local_drink_rounded,
        Stat.clears => Icons.flag_rounded,
        Stat.noHint => Icons.lightbulb_outline_rounded,
        Stat.combo3 => Icons.bolt_rounded,
        Stat.boss => Icons.whatshot_rounded,
        Stat.daily => Icons.emoji_events_rounded,
        Stat.spin => Icons.casino_rounded,
        Stat.ice => Icons.ac_unit_rounded,
        Stat.lock => Icons.lock_open_rounded,
        Stat.mystery => Icons.help_outline_rounded,
      };
}
