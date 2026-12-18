import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import '../models/game_data.dart';

/// 효과음 목록 (assets/sounds/ 안의 파일 이름)
enum Sfx {
  select('select.mp3'), // 병 고르기
  pour('pour.mp3'), // 물 붓기 1칸 (보통 속도, 붓는 길이에 맞춘 물소리)
  corkPop('cork_pop.mp3'), // 병 완성, 마개 '퐁'
  win('win.mp3'), // 스테이지 클리어
  tap('tap.mp3'), // 버튼
  error('error.mp3'), // 못 붓는 곳
  undo('undo.mp3'), // 되돌리기
  coin('coin.mp3'), // 코인 받기
  unlock('unlock.mp3'), // 구매·잠금 해제·빈 병 추가
  hint('hint.mp3'), // 힌트
  // 5차: 수집품 연출과 다양한 효과음
  whoosh('whoosh.mp3'), // 완성된 병이 위로 '슝'
  sparkle('sparkle.mp3'), // 반짝반짝 (보물로 변신)
  treasure('treasure.mp3'), // 보물 진열대에 쏙
  combo('combo.mp3'), // 연속 완성 콤보
  pour2('pour2.mp3'), // 물 붓기 2칸 (1.2초)
  pour3('pour3.mp3'), // 물 붓기 3칸 (1.5초)
  select2('select2.mp3'), // 병 고르기 2 (물방울 '똑')
  splash('splash.mp3'), // 물이 닿는 '첨벙'
  // 6차: 룰렛·물음표 칸·도감
  tick('tick.mp3'), // 룰렛 칸이 지날 때 '딱'
  spin('spin.mp3'), // 룰렛 돌리기 '휘리릭'
  jackpot('jackpot.mp3'), // 룰렛 당첨 팡파레
  reveal('reveal.mp3'), // 물음표 칸이 드러날 때
  setComplete('set_complete.mp3'), // 도감 세트 완성
  // 7차: 진짜 물소리, 얼음·보스·미션
  pour4('pour4.mp3'), // 물 붓기 4칸 (1.8초)
  drip('drip.mp3'), // 물줄기가 끊길 때 물방울 '똑'
  ice('ice.mp3'), // 얼음 병이 녹을 때 '쨍그랑'
  boss('boss.mp3'), // 보스 스테이지 시작 '둥 둥'
  mission('mission.mp3'), // 미션·업적 달성 '띵동'
  // 붓기 속도 설정에 맞춘 물소리 (느리게 1.6~3초, 빠르게 0.6~1.2초)
  pourSlow1('pour_slow1.mp3'),
  pourSlow2('pour_slow2.mp3'),
  pourSlow3('pour_slow3.mp3'),
  pourSlow4('pour_slow4.mp3'),
  pourFast1('pour_fast1.mp3'),
  pourFast2('pour_fast2.mp3'),
  pourFast3('pour_fast3.mp3'),
  pourFast4('pour_fast4.mp3');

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
  static const double musicVolume = 0.20; // 12차: 피아노 독주, 더 작고 차분하게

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
    // 첫 화면이 뜬 뒤에 효과음을 하나씩 미리 불러 둠.
    // (처음 누를 때 플레이어를 저지연 모드로 바꾸느라 화면이 멈칫하지 않게)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future<void>.delayed(const Duration(milliseconds: 800), _warmUp);
    });
  }

  static bool _warmedUp = false;
  static final Set<Sfx> _ready = {};

  static Future<void> _warmUp() async {
    if (_warmedUp) return;
    _warmedUp = true;
    for (final sfx in Sfx.values) {
      await _prepare(sfx);
      await Future<void>.delayed(const Duration(milliseconds: 60));
    }
    // 효과음 준비가 끝난 뒤 배경음악 시작
    _musicAllowed = true;
    _syncMusic();
  }

  static Future<void> _prepare(Sfx sfx) async {
    final player = _players[sfx];
    if (!_pluginOk || player == null || _ready.contains(sfx)) return;
    try {
      await player.setPlayerMode(PlayerMode.lowLatency);
      await player.setSource(AssetSource('sounds/${sfx.file}'));
      _ready.add(sfx);
    } catch (_) {
      // 파일이 없으면 이 소리는 시스템 클릭음으로 대신함
    }
  }

  static bool _musicAllowed = false;

  static int _variant = 0;

  /// 같은 동작도 매번 조금씩 다른 소리가 나도록 번갈아 재생
  /// 붓는 칸 수에 맞는 길이의 물소리
  /// 붓는 칸 수와 붓기 속도(0 느리게·1 보통·2 빠르게)에 맞는 길이의 물소리
  static Future<void> playPour(int units, [int speed = 1]) => play(pourSfx(units, speed));

  /// 13차: 붓는 칸 수와 속도에 맞는 물소리 (여러 병을 함께 부을 때 병마다 따로 멈추려고 씀)
  static Sfx pourSfx(int units, [int speed = 1]) {
    const sets = [
      [Sfx.pourSlow1, Sfx.pourSlow2, Sfx.pourSlow3, Sfx.pourSlow4],
      [Sfx.pour, Sfx.pour2, Sfx.pour3, Sfx.pour4],
      [Sfx.pourFast1, Sfx.pourFast2, Sfx.pourFast3, Sfx.pourFast4],
    ];
    return sets[speed.clamp(0, 2)][units.clamp(1, 4) - 1];
  }

  /// 13차: 한 붓기의 물소리만 멈춤
  static Future<void> stopSfx(Sfx sfx) async {
    if (skipPlugin || !_pluginOk) return;
    final player = _players[sfx];
    if (player == null || !_ready.contains(sfx)) return;
    try {
      await player.stop();
    } catch (_) {}
  }

  static const _pourSounds = [
    Sfx.pourSlow1, Sfx.pourSlow2, Sfx.pourSlow3, Sfx.pourSlow4, //
    Sfx.pour, Sfx.pour2, Sfx.pour3, Sfx.pour4, //
    Sfx.pourFast1, Sfx.pourFast2, Sfx.pourFast3, Sfx.pourFast4,
  ];

  /// 12차: 물줄기가 끊기면 붓는 소리를 바로 멈춤
  static Future<void> stopPour() async {
    if (skipPlugin || !_pluginOk) return;
    for (final s in _pourSounds) {
      final player = _players[s];
      if (player == null || !_ready.contains(s)) continue;
      try {
        await player.stop();
      } catch (_) {}
    }
  }

  static Future<void> playOneOf(List<Sfx> options) {
    _variant = (_variant + 1 + DateTime.now().microsecond % 2) % options.length;
    return play(options[_variant]);
  }

  static Future<void> play(Sfx sfx) async {
    if (!GameData.instance.soundOn || skipPlugin) return;
    final player = _players[sfx];
    if (_pluginOk && player != null && _ready.contains(sfx)) {
      try {
        await player.stop();
        await player.resume();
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
    if (music == null || skipPlugin || !_musicAllowed) return;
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
