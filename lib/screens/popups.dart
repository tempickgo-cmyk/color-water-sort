import 'package:flutter/material.dart';
import '../models/game_data.dart';
import '../utils/ad_helper.dart';
import '../utils/notification_service.dart';
import 'game_screen.dart' show GameScreenTiming;
import '../utils/sound_manager.dart';
import '../widgets/game_ui.dart';

/// 설정 창: 효과음, 배경음악, 진동, 병 모양 섞기
Future<void> showSettingsSheet(BuildContext context) {
  return showDialog(
    context: context,
    barrierColor: Colors.black54,
    builder: (_) => const _SettingsDialog(),
  );
}

class _SettingsDialog extends StatelessWidget {
  const _SettingsDialog();

  @override
  Widget build(BuildContext context) {
    final data = GameData.instance;
    return ListenableBuilder(
      listenable: data,
      builder: (context, _) => Center(
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: GlassPanel(
              color: data.theme.panel,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.settings_rounded, color: Colors.white, size: 26),
                      SizedBox(width: 8),
                      Text('설정', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _row(Icons.volume_up_rounded, '효과음', data.soundOn, (v) => data.setSound(v), 'set_sound'),
                  _row(Icons.music_note_rounded, '배경음악', data.musicOn, (v) => data.setMusic(v), 'set_music'),
                  _row(Icons.vibration_rounded, '진동', data.vibrationOn, (v) {
                    data.setVibration(v);
                    SoundManager.haptic(HapticKind.medium);
                  }, 'set_vibration'),
                  _row(
                      Icons.category_rounded, '가진 병 모양 섞어서 내기', data.mixShapes, (v) => data.setMixShapes(v), 'set_mix'),
                  _row(Icons.map_rounded, '게임 중 월드 맵 지역 배경', data.mapBackground, (v) => data.setMapBackground(v),
                      'set_map_bg'),
                  _row(Icons.notifications_rounded, '알림 (오늘의 도전·룰렛)', data.notifOn, (v) {
                    if (v) {
                      NotificationService.enableFromSettings();
                    } else {
                      data.setNotif(false);
                      NotificationService.reschedule();
                    }
                  }, 'set_notif'),
                  _speedRow(data),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: GestureDetector(
                      key: const ValueKey('set_privacy_policy'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => showPrivacyPolicy(context),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Icon(Icons.description_rounded, color: Colors.white70, size: 22),
                            SizedBox(width: 12),
                            Expanded(
                              child: Text('개인정보처리방침',
                                  style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
                            ),
                            Icon(Icons.chevron_right_rounded, color: Colors.white54),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (AdHelper.privacyOptionsRequired)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: GestureDetector(
                        key: const ValueKey('set_privacy'),
                        onTap: AdHelper.showPrivacyOptions,
                        child: const Row(
                          children: [
                            Icon(Icons.privacy_tip_rounded, color: Colors.white70, size: 22),
                            SizedBox(width: 12),
                            Expanded(
                              child: Text('개인정보 보호 옵션 (광고 동의)',
                                  style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
                            ),
                            Icon(Icons.chevron_right_rounded, color: Colors.white54),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 6),
                  Text(
                    '5레벨마다 스페셜 스테이지, 20레벨마다 보스 스테이지가 나와요.',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.65), fontSize: 12.5),
                  ),
                  const SizedBox(height: 18),
                  Button3D(
                    onTap: () => Navigator.of(context).pop(),
                    color: data.theme.accent,
                    shadowColor: Color.lerp(data.theme.accent, Colors.black, 0.4)!,
                    height: 50,
                    width: double.infinity,
                    child: const Text('닫기',
                        style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 붓기 속도: 느리게·보통(기본)·빠르게
  Widget _speedRow(GameData data) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          const Icon(Icons.water_drop_rounded, color: Colors.white70, size: 22),
          const SizedBox(width: 12),
          const Expanded(
            child: Text('붓기 속도', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          for (int i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: GestureDetector(
                key: ValueKey('set_speed_$i'),
                onTap: () {
                  SoundManager.play(Sfx.tap);
                  data.setPourSpeed(i);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: data.pourSpeed == i ? const Color(0xFF22C55E) : Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    GameScreenTiming.speedNames[i],
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: data.pourSpeed == i ? 1 : 0.75),
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _row(IconData icon, String label, bool value, ValueChanged<bool> onChanged, String key) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(icon, color: Colors.white70, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          Switch(
            key: ValueKey(key),
            value: value,
            activeThumbColor: Colors.white,
            activeTrackColor: const Color(0xFF22C55E),
            onChanged: (v) {
              SoundManager.play(Sfx.tap);
              onChanged(v);
            },
          ),
        ],
      ),
    );
  }
}

/// 출석 보상 창 (7일 연속 출석)
Future<void> showDailyRewardSheet(BuildContext context) {
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: '닫기',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 380),
    pageBuilder: (_, __, ___) => const _DailyDialog(),
    transitionBuilder: (_, anim, __, child) => ScaleTransition(
      scale: CurvedAnimation(parent: anim, curve: Curves.easeOutBack),
      child: FadeTransition(opacity: anim, child: child),
    ),
  );
}

class _DailyDialog extends StatelessWidget {
  const _DailyDialog();

  @override
  Widget build(BuildContext context) {
    final data = GameData.instance;
    return ListenableBuilder(
      listenable: data,
      builder: (context, _) {
        final canClaim = data.canClaimDaily;
        final today = data.nextDailyIndex;
        return Center(
          child: Material(
            type: MaterialType.transparency,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: GlassPanel(
                color: data.theme.panel,
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.card_giftcard_rounded, color: Color(0xFFFFD54F), size: 44),
                    const SizedBox(height: 4),
                    const Text('출석 보상',
                        style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 4),
                    Text(canClaim ? '매일 들어오면 보상이 커져요!' : '오늘 보상은 받았어요. 내일 또 만나요!',
                        style: const TextStyle(color: Colors.white70, fontSize: 14)),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        for (int d = 0; d < GameData.dailyRewards.length; d++)
                          _dayTile(d, GameData.dailyRewards[d],
                              done: canClaim ? d < today : d <= today, now: canClaim && d == today),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (canClaim) ...[
                      Button3D(
                        key: const ValueKey('daily_claim'),
                        sound: false,
                        onTap: () {
                          final got = data.claimDaily();
                          SoundManager.play(Sfx.coin);
                          _done(context, got);
                        },
                        color: const Color(0xFF22C55E),
                        shadowColor: const Color(0xFF15803D),
                        height: 52,
                        width: double.infinity,
                        child: Text('받기 (+${GameData.dailyRewards[today]})',
                            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                      ),
                      const SizedBox(height: 10),
                      Button3D(
                        sound: false,
                        onTap: () => AdHelper.showRewarded(context, onRewardEarned: () {
                          final got = data.claimDaily(multiplier: 2);
                          SoundManager.play(Sfx.coin);
                          if (context.mounted) _done(context, got);
                        }),
                        color: const Color(0xFFF59E0B),
                        shadowColor: const Color(0xFFB45309),
                        height: 48,
                        width: double.infinity,
                        child: Text('광고 보고 2배 (+${GameData.dailyRewards[today] * 2})',
                            style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
                      ),
                    ] else
                      Button3D(
                        onTap: () => Navigator.of(context).pop(),
                        color: data.theme.accent,
                        shadowColor: Color.lerp(data.theme.accent, Colors.black, 0.4)!,
                        height: 50,
                        width: double.infinity,
                        child: const Text('닫기',
                            style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _done(BuildContext context, int got) {
    // 창을 닫기 전에 안내창(ScaffoldMessenger)을 잡아 둠 (닫힌 창의 context 를 쓰지 않게)
    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.of(context).maybePop();
    if (got <= 0) return;
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('🎁 코인 $got개를 받았어요!')));
  }

  Widget _dayTile(int d, int coins, {required bool done, required bool now}) {
    final last = d == GameData.dailyRewards.length - 1;
    return Container(
      width: last ? 140 : 66,
      height: 80,
      decoration: BoxDecoration(
        color:
            now ? const Color(0xFFF59E0B).withValues(alpha: 0.35) : Colors.white.withValues(alpha: done ? 0.05 : 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: now ? const Color(0xFFFFD54F) : Colors.white24, width: now ? 2.5 : 1),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('${d + 1}일',
                  style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              CoinIcon(size: last ? 26 : 20),
              const SizedBox(height: 2),
              Text('$coins', style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900)),
            ],
          ),
          if (done) const Icon(Icons.check_circle_rounded, color: Color(0xFF22C55E), size: 30),
        ],
      ),
    );
  }
}

/// 앱 안에서 보는 개인정보처리방침 (스토어 등록정보의 웹 페이지와 같은 내용)
const String privacyPolicyText = '''
「컬러 워터 소트」에는 회원가입·로그인이 없고 개발자가 운영하는 서버도 없어요. 레벨, 코인, 보물, 설정 같은 게임 기록은 이 기기 안에만 저장되고 개발자에게 전송되지 않아요. 앱을 지우면 함께 지워져요.

광고: 이 앱은 Google AdMob으로 광고를 보여 줘요. AdMob은 광고 제공, 성과 측정, 부정 사용 방지를 위해 광고 ID·앱 세트 ID 같은 기기 식별자, IP 주소와 이를 통한 대략적인 위치, 광고 보기·누르기 같은 앱 사용 정보, 비정상 종료 기록 같은 진단 정보를 수집할 수 있어요. 이 정보는 암호화되어 전송되며 Google 개인정보처리방침(policies.google.com/privacy)에 따라 처리돼요.

유럽경제지역·영국·스위스 등에서는 처음 실행할 때 동의 화면이 나오고, 설정의 '개인정보 보호 옵션'에서 언제든 바꿀 수 있어요. 휴대폰의 [설정 > Google > 광고]에서 광고 ID를 재설정하거나 삭제할 수 있어요.

알림: 오늘의 도전과 무료 룰렛 알림은 기기 안에서만 예약되며 정보를 보내지 않아요. 설정에서 끌 수 있어요.

이 앱은 만 13세 미만 아동을 주 대상으로 하지 않아요. 문의는 Google Play 스토어 앱 페이지의 개발자 연락처로 보내 주세요.
''';

Future<void> showPrivacyPolicy(BuildContext context) {
  return showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      key: const ValueKey('privacy_policy_dialog'),
      title: const Text('개인정보처리방침'),
      content: const SingleChildScrollView(child: Text(privacyPolicyText, style: TextStyle(height: 1.5))),
      actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('닫기'))],
    ),
  );
}
