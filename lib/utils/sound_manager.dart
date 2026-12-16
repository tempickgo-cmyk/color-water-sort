import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import '../models/game_data.dart';

/// 효과음 목록 (assets/sounds/ 안의 파일 이름)
enum Sfx {
  select('select.mp3'), // 병 고르기
  pour('pour.mp3'), // 물 붓기
  corkPop('cork_pop.mp3'), // 병 완성, 마개 '퐁'
  win('win.mp3'), // 스테이지 클리어
  tap('tap.mp3'), // 버튼
  error('error.mp3'), // 못 붓는 곳
  undo('undo.mp3'), // 되돌리기
  coin('coin.mp3'), // 코인 받기
  unlock('unlock.mp3'), // 구매·잠금 해제·빈 병 추가
  hint('hint.mp3'); // 힌트

  const Sfx(this.file);
  final String file;
}

/// 효과음 + 배경음악 + 진동.
///
/// 소리 파일이 없거나, 플러그인이 실패해도 예외를 밖으로 던지지 않습니다.
/// (효과음은 시스템 클릭음으로 대신하고, 배경음악은 조용히 건너뜀)
class SoundManager with WidgetsBindingObserver {
  SoundManager._();
  static final SoundManager _instance = SoundManager._();

  /// 위젯 테스트에서 오디오 플러그인을 부르지 않게
  static bool skipPlugin = false;

  static const String musicFile = 'bgm.mp3';
  static const double musicVolume = 0.32;

  static bool _initialized = false;
  static bool _pluginOk = false;
  static final Map<Sfx, AudioPlayer> _players = {};
  static AudioPlayer? _music;
  static bool _musicPlaying = false;
  static bool _inForeground = true;

  static Future<void> init() async {
    if (_initialized || skipPlugin) return;
    _initialized = true;
    WidgetsBinding.instance.addObserver(_instance);
    GameData.instance.addListener(_syncMusic);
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
    try {
      final music = AudioPlayer(playerId: 'bgm');
      await music.setReleaseMode(ReleaseMode.loop);
      await music.setVolume(musicVolume);
      _music = music;
    } catch (_) {
      _music = null;
    }
    _syncMusic();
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

  /// 설정·앱 상태에 맞춰 배경음악을 켜고 끔
  static Future<void> _syncMusic() async {
    final music = _music;
    if (music == null || skipPlugin) return;
    final want = GameData.instance.musicOn && _inForeground;
    try {
      if (want && !_musicPlaying) {
        _musicPlaying = true;
        if (music.state == PlayerState.paused) {
          await music.resume();
        } else {
          await music.play(AssetSource('sounds/$musicFile'), volume: musicVolume);
        }
      } else if (!want && _musicPlaying) {
        _musicPlaying = false;
        await music.pause();
      }
    } catch (_) {
      _musicPlaying = false; // 파일이 없으면 음악 없이 진행
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 홈 버튼으로 나가거나 화면이 꺼지면 음악을 멈추고, 돌아오면 다시 재생
    _inForeground = state == AppLifecycleState.resumed;
    _syncMusic();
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
