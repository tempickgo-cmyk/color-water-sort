import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import '../models/game_data.dart';

/// 효과음 종류 → assets/sounds/<파일>
enum Sfx {
  select('select.mp3'),
  pour('pour.mp3'),
  corkPop('cork_pop.mp3'),
  win('win.mp3');

  const Sfx(this.file);
  final String file;
}

/// 효과음 + 진동 관리자
/// - mp3 를 저지연(SoundPool) 모드로 재생
/// - 파일이 없거나 재생에 실패하면 시스템 클릭음으로 대신하고, 앱은 계속 동작
/// - 다른 앱의 음악을 끊지 않음
class SoundManager {
  SoundManager._();

  /// 위젯 테스트처럼 오디오 플러그인이 없는 환경에서는 true
  static bool skipPlugin = false;

  static bool _initialized = false;
  static bool _pluginOk = false;
  static final Map<Sfx, AudioPlayer> _players = {};

  static Future<void> init() async {
    if (_initialized || skipPlugin) return;
    _initialized = true;
    try {
      await AudioPlayer.global.setAudioContext(
        AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build(),
      );
      for (final sfx in Sfx.values) {
        final player = AudioPlayer(playerId: 'sfx_${sfx.name}');
        await player.setReleaseMode(ReleaseMode.stop);
        _players[sfx] = player;
      }
      _pluginOk = true;
    } catch (_) {
      _pluginOk = false;
    }
  }

  static Future<void> play(Sfx sfx) async {
    if (!GameData.instance.soundOn || skipPlugin) return;
    final player = _players[sfx];
    if (_pluginOk && player != null) {
      try {
        await player.play(AssetSource('sounds/${sfx.file}'), mode: PlayerMode.lowLatency);
        return;
      } catch (_) {
        // 파일이 없거나 재생 실패 → 아래 시스템 소리
      }
    }
    try {
      await SystemSound.play(SystemSoundType.click);
    } catch (_) {}
  }

  /// 진동 (설정에서 끌 수 있음)
  static void haptic(HapticKind kind) {
    if (!GameData.instance.vibrationOn) return;
    try {
      switch (kind) {
        case HapticKind.select:
          HapticFeedback.selectionClick();
        case HapticKind.light:
          HapticFeedback.lightImpact();
        case HapticKind.medium:
          HapticFeedback.mediumImpact();
        case HapticKind.heavy:
          HapticFeedback.heavyImpact();
      }
    } catch (_) {}
  }
}

enum HapticKind { select, light, medium, heavy }
