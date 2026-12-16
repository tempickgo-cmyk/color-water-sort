import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 게임 효과음 종류. 파일은 assets/sounds/<이름>.wav
enum Sfx { select, pour, complete, clear, error }

/// 효과음 재생 도우미.
/// - assets/sounds 의 wav 파일을 저지연(SoundPool) 모드로 재생합니다.
/// - 파일이 없거나 재생에 실패하면 시스템 기본 클릭음(SystemSound)으로 대신합니다.
///   그래서 소리 파일 문제로 앱이 멈추거나 꺼지지 않습니다.
/// - 다른 앱의 음악을 끊지 않도록 오디오 포커스를 가져가지 않습니다.
class SoundHelper {
  static const _prefKey = 'water_sort_sound_on';

  static bool enabled = true;

  /// 위젯 테스트처럼 오디오 플러그인이 없는 환경에서는 true 로 두고 씁니다.
  static bool skipPlugin = false;
  static bool _initialized = false;
  static bool _assetsOk = false;
  static final Map<Sfx, AudioPlayer> _players = {};

  static Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      enabled = prefs.getBool(_prefKey) ?? true;
    } catch (_) {}

    if (skipPlugin) return;
    try {
      await AudioPlayer.global.setAudioContext(
        AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build(),
      );
      for (final sfx in Sfx.values) {
        final player = AudioPlayer(playerId: 'sfx_${sfx.name}');
        await player.setReleaseMode(ReleaseMode.stop);
        _players[sfx] = player;
      }
      _assetsOk = true;
    } catch (_) {
      _assetsOk = false;
    }
  }

  static Future<void> setEnabled(bool value) async {
    enabled = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, value);
    } catch (_) {}
  }

  static Future<void> play(Sfx sfx) async {
    if (!enabled || skipPlugin) return;
    final player = _players[sfx];
    if (_assetsOk && player != null) {
      try {
        await player.play(
          AssetSource('sounds/${sfx.name}.wav'),
          mode: PlayerMode.lowLatency,
        );
        return;
      } catch (_) {
        // 아래 시스템 소리로 대체
      }
    }
    try {
      await SystemSound.play(SystemSoundType.click);
    } catch (_) {}
  }
}
