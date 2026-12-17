import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../models/game_data.dart';
import '../widgets/game_ui.dart';

/// 로컬 알림 (서버 없이 기기 안에서만)
///
/// - 오늘의 도전이 열렸어요: 다음 날 아침 9시
/// - 무료 룰렛: 오늘 안 돌렸으면 오늘 12시 30분, 돌렸으면 내일 12시 30분
/// - 오랜만이에요: 3일 동안 안 들어오면 저녁 7시
///
/// 정확한 시각 알람 권한(SCHEDULE_EXACT_ALARM)은 쓰지 않음. 알림은 몇 분 늦게 올 수 있음.
/// Android 13 이상의 알림 권한은 처음 필요할 때(레벨 3 클리어, 오늘의 도전, 룰렛 뒤) 앱 안 안내를 보여 준 뒤 요청.
class NotificationService {
  NotificationService._();

  /// 위젯 테스트에서 플러그인을 부르지 않게
  static bool skipPlugin = false;

  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static const int idChallenge = 1;
  static const int idSpin = 2;
  static const int idComeback = 3;

  static const AndroidNotificationDetails _android = AndroidNotificationDetails(
    'daily_reminders',
    '오늘의 도전·룰렛 알림',
    channelDescription: '오늘의 도전이 열리거나 무료 룰렛을 돌릴 수 있을 때 알려 줘요',
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
    icon: 'ic_notification',
    color: Color(0xFF6366F1),
  );

  static Future<void> init() async {
    if (_ready || skipPlugin || kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(android: AndroidInitializationSettings('ic_notification')),
      );
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  /// 앱을 열거나 다시 돌아올 때마다 알림 시각을 새로 맞춤
  static Future<void> reschedule() async {
    await init();
    if (!_ready) return;
    final data = GameData.instance;
    try {
      await _plugin.cancelAll();
      if (!data.notifOn) return;
      final now = DateTime.now();
      // 오늘의 도전: 내일 아침 9시 (오늘 아직 안 깼고 9시 전이면 오늘 9시)
      var challengeAt = DateTime(now.year, now.month, now.day, 9);
      if (!now.isBefore(challengeAt) || data.challengeDoneToday) {
        challengeAt = DateTime(now.year, now.month, now.day + 1, 9);
      }
      await _schedule(idChallenge, challengeAt, '오늘의 도전이 열렸어요 🏆', '새 판을 깨고 300코인을 받아 보세요!');
      // 무료 룰렛: 오늘 안 돌렸으면 오늘 12:30(지났으면 1시간 뒤), 돌렸으면 내일 12:30
      DateTime spinAt;
      if (data.freeSpinReady) {
        spinAt = DateTime(now.year, now.month, now.day, 12, 30);
        if (!now.isBefore(spinAt)) spinAt = now.add(const Duration(hours: 1));
        // 밤늦게는 보내지 않음
        if (spinAt.hour >= 22 || spinAt.day != now.day) spinAt = DateTime(now.year, now.month, now.day + 1, 12, 30);
      } else {
        spinAt = DateTime(now.year, now.month, now.day + 1, 12, 30);
      }
      if ((spinAt.difference(challengeAt).inMinutes).abs() > 30) {
        await _schedule(idSpin, spinAt, '무료 룰렛을 돌릴 수 있어요 🎰', '오늘의 행운 룰렛이 기다리고 있어요.');
      }
      // 오랜만이에요: 3일 뒤 저녁 7시
      await _schedule(idComeback, DateTime(now.year, now.month, now.day + 3, 19), '물병들이 기다리고 있어요 💧',
          'LEVEL ${data.level}에서 이어서 해 볼까요?');
    } catch (_) {
      // 알림 실패는 게임에 영향 없음
    }
  }

  static Future<void> _schedule(int id, DateTime at, String title, String body) async {
    final when = tz.TZDateTime.from(at.toUtc(), tz.UTC);
    await _plugin.zonedSchedule(
      id: id,
      scheduledDate: when,
      notificationDetails: const NotificationDetails(android: _android),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      title: title,
      body: body,
    );
  }

  static AndroidFlutterLocalNotificationsPlugin? get _androidImpl =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// 알림이 처음 쓸모 있어지는 순간에 한 번: 앱 안에서 먼저 설명하고, 좋다고 하면 시스템 권한 요청
  /// (Android 12 이하는 권한 창 없이 바로 허용됨)
  static Future<void> askOnce(BuildContext context, {required String reason}) async {
    final data = GameData.instance;
    if (data.notifAsked || skipPlugin) return;
    await init();
    if (!_ready) return;
    data.markNotifAsked();
    bool enabled = true;
    try {
      enabled = await _androidImpl?.areNotificationsEnabled() ?? true;
    } catch (_) {}
    if (enabled) {
      await reschedule();
      return;
    }
    if (!context.mounted) return;
    final yes = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black54,
      builder: (context) => Center(
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: GlassPanel(
              color: data.theme.panel,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.notifications_active_rounded, color: Color(0xFFFFD54F), size: 48),
                  const SizedBox(height: 8),
                  const Text('알림을 받아 볼까요?',
                      style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 8),
                  Text('$reason\n오늘의 도전이 열릴 때와 무료 룰렛을 돌릴 수 있을 때만 하루 1~2번 알려 드려요.',
                      textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 14)),
                  const SizedBox(height: 18),
                  Button3D(
                    key: const ValueKey('notif_yes'),
                    onTap: () => Navigator.of(context).pop(true),
                    color: const Color(0xFF6366F1),
                    shadowColor: const Color(0xFF3730A3),
                    height: 48,
                    width: double.infinity,
                    child: const Text('좋아요',
                        style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(height: 10),
                  Button3D(
                    key: const ValueKey('notif_no'),
                    onTap: () => Navigator.of(context).pop(false),
                    color: const Color(0xFF475569),
                    shadowColor: const Color(0xFF1E293B),
                    height: 44,
                    width: double.infinity,
                    child: const Text('나중에',
                        style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (yes != true) {
      data.setNotif(false);
      await reschedule();
      return;
    }
    try {
      final granted = await _androidImpl?.requestNotificationsPermission() ?? false;
      data.setNotif(granted);
    } catch (_) {}
    await reschedule();
  }

  /// 설정에서 알림을 켤 때: 권한이 없으면 요청
  static Future<bool> enableFromSettings() async {
    await init();
    if (!_ready) return false;
    bool enabled = true;
    try {
      enabled = await _androidImpl?.areNotificationsEnabled() ?? true;
      if (!enabled) enabled = await _androidImpl?.requestNotificationsPermission() ?? false;
    } catch (_) {
      enabled = false;
    }
    GameData.instance.markNotifAsked();
    GameData.instance.setNotif(enabled);
    await reschedule();
    return enabled;
  }
}
