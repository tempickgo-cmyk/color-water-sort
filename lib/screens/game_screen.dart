import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../models/bottle_model.dart';
import '../models/cosmetics.dart';
import '../models/gems.dart';
import '../models/game_data.dart';
import '../models/missions.dart';
import '../models/world.dart';
import '../utils/ad_helper.dart';
import '../utils/hint_solver.dart';
import '../utils/level_generator.dart';
import '../utils/notification_service.dart';
import '../utils/sound_manager.dart';
import '../widgets/bottle_painter.dart';
import '../widgets/game_ui.dart';
import '../widgets/obstacle_painter.dart';
import '../widgets/shelf_painter.dart';
import '../widgets/gadget_painter.dart';
import '../widgets/gem_art.dart';
import '../widgets/goal_vessel.dart';
import '../widgets/region_background.dart';
import '../widgets/skin_aura.dart';
import '../widgets/theme_background.dart';
import '../widgets/treasure.dart';
import 'popups.dart';

/// 한 번의 붓기 애니메이션 정보 (보드 좌표)
class _Pour {
  final int from;
  final int to;
  final BottleSkin srcSkin;
  final BottleSkin dstSkin;
  final int color;
  final int amount;
  final int targetStartUnits;
  final Offset restTopLeft; // 들어 올린 출발 위치
  final Offset homeTopLeft; // 돌아갈 자리
  final Offset pourTopLeft; // 대상 입구 위에서 기울어진 위치
  final double tilt; // ±60도
  final Offset targetTopLeft;
  final List<(int, int)> flow; // 8차: 병마다 들어갈 칸 수 (파이프면 여러 병)

  // 13차: 붓기마다 따로 움직임 (여러 병을 동시에 부을 수 있음)
  late final AnimationController ctrl;
  double moveEnd = 0.30;
  double pourEnd = 0.78;
  bool soundPlayed = false;
  bool soundStopped = false;
  bool splashDone = false;
  bool dripPlayed = false;
  Sfx? sfx;

  /// 이 붓기에 쓰이는 병 (붓는 병, 받는 병, 파이프로 받는 병)
  Set<int> get bottles => {from, to, for (final (k, _) in flow) k};

  _Pour({
    required this.from,
    required this.to,
    required this.srcSkin,
    required this.dstSkin,
    required this.color,
    required this.amount,
    required this.targetStartUnits,
    required this.restTopLeft,
    required this.homeTopLeft,
    required this.pourTopLeft,
    required this.tilt,
    required this.targetTopLeft,
    required this.flow,
  });

  /// 붓기 진행 [progress] 에서 [i] 병에 지금까지 들어간 양 (받을 수 있는 병부터 차례로 채움)
  double addedTo(int i, double progress) {
    var d = amount * progress;
    for (final (k, n) in flow) {
      final got = math.min(d, n.toDouble());
      if (k == i) return math.max(0, got);
      d -= got;
      if (d <= 0) return 0;
    }
    return 0;
  }
}

/// 8차: 병 장애물 묶음 (풀리는 연출에서 사라진 것만 따로 그림)
class _Obs {
  final int frozen;
  final int lock;
  final bool curtain;
  final int rock;
  final int chain;
  const _Obs({this.frozen = 0, this.lock = -1, this.curtain = false, this.rock = 0, this.chain = 0});
  factory _Obs.of(BottleModel b) =>
      _Obs(frozen: b.frozen, lock: b.lockColor, curtain: b.curtain, rock: b.rock, chain: b.chain);

  /// [now] 와 비교해 사라진 것만
  _Obs goneSince(_Obs now) => _Obs(
        frozen: frozen > 0 && now.frozen == 0 ? frozen : 0,
        lock: lock >= 0 && now.lock < 0 ? lock : -1,
        curtain: curtain && !now.curtain,
        rock: rock > 0 && now.rock == 0 ? rock : 0,
        chain: chain > 0 && now.chain == 0 ? chain : 0,
      );
  bool get isEmpty => frozen == 0 && lock < 0 && rock == 0 && chain == 0;
}

/// 잠깐 떠올랐다 사라지는 칭찬·콤보·보물 이름 글자
class _FloatText {
  final String text;
  final Offset pos; // 보드 좌표 (가운데)
  final Duration start;
  final Color color;
  final double size;
  _FloatText(this.text, this.pos, this.start, this.color, this.size);
}

/// 날아오르는 병 하나 (그림 그리기용)
class _Flight {
  final BottleSkin skin;
  final int color;
  final Offset from; // 병 가운데
  final Offset to; // 진열대 칸 가운데
  final double t; // 0..1
  _Flight(this.skin, this.color, this.from, this.to, this.t);
}

class GameScreen extends StatefulWidget {
  final bool adsEnabled;

  /// 월드 맵에서 고른 레벨 (없으면 진행 중인 레벨)
  final int? startLevel;

  /// 오늘의 도전 모드
  final bool dailyChallenge;

  /// 8차 타임어택 모드: 시간 안에 판을 최대한 많이 깸
  final bool timeAttack;

  /// 타임어택 처음 시간 (테스트에서 짧게 바꿔 봄)
  final int timeAttackStartMs;
  const GameScreen(
      {super.key,
      this.adsEnabled = true,
      this.startLevel,
      this.dailyChallenge = false,
      this.timeAttack = false,
      this.timeAttackStartMs = 100000});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

/// 붓기 시간. 설정의 붓기 속도(0 느리게·1 보통·2 빠르게)를 따름. 기본은 보통.
/// 13차: 12차의 '빠르게'를 기본(보통)으로. 한 단계씩 빠르게 옮김.
/// 느리게: 12차의 보통 (물줄기 1.6초~3초) / 보통: 12차의 빠르게 (물줄기 0.9초~1.8초)
/// 빠르게: 새로 더 빠르게 (물줄기 0.57초~1.14초)
class GameScreenTiming {
  static const speedNames = ['느리게', '보통', '빠르게'];
  static const _move = [820, 480, 340]; // 들어 올려 옮기고 기울이기
  static const _pourBase = [1100, 600, 380]; // 물줄기 기본 시간
  static const _pourPerUnit = [475, 300, 190]; // 한 칸마다 더하는 시간
  static const _back = [760, 460, 320]; // 제자리로 돌아오기

  static int get speed => GameData.instance.pourSpeed.clamp(0, 2);
  static int get moveMs => _move[speed];
  static int get backMs => _back[speed];

  /// 붓는 칸 수에 따른 물줄기 시간 (소리 파일 길이와 같음)
  static int pourMsFor(int units, [int? speedIndex]) {
    final sp = speedIndex ?? speed;
    return _pourBase[sp] + _pourPerUnit[sp] * units.clamp(1, 4);
  }
}

class _GameScreenState extends State<GameScreen> with TickerProviderStateMixin {
  static int get _moveMs => GameScreenTiming.moveMs;
  static int get _backMs => GameScreenTiming.backMs;
  static int pourMsFor(int units) => GameScreenTiming.pourMsFor(units);

  static const double _tiltMax = math.pi / 3; // 60도
  static const double _lift = 22;
  static const int _undoPerLevel = 5;
  static const int _maxExtraBottles = 2;
  static const int _freeHintsPerLevel = 1;

  // 보드 배치 (논리 좌표, FittedBox 로 화면에 맞춤)
  static const double _slotW = 82;
  static const double _slotH = 226;
  static const double _shelfTop = 4; // 위쪽 보물 진열대
  static const double _shelfH = 52;
  // 13차: 목표 병이 있는 판은 위 진열대가 없으니 위 여백을 크게 줄여 병이 더 크게 보이게 함
  // (처음 판 안내 말풍선이 떠 있을 때만 말풍선 자리를 남김)
  double get _topMargin => !_goalOn ? 126 : (_tutStep != null ? 130 : 46);

  /// 13차: 넓고 낮은 화면에서는 목표 병을 병들 오른쪽에 두는 편이 더 크게 보임 (LayoutBuilder 가 고름)
  bool _side = false;
  static const double _sideW = 232;

  final GameData _data = GameData.instance;

  int _level = 1;
  List<BottleModel> _bottles = [];
  List<BottleModel> _initial = [];
  final List<List<BottleModel>> _history = [];
  int _undoLeft = _undoPerLevel;
  int _extraAdded = 0;
  int _hintsFree = _freeHintsPerLevel;
  int _itemsUsed = 0; // 별점 계산용 (되돌리기·힌트·빈 병)
  int _moves = 0;
  int? _selected;
  bool _loading = true;
  bool _won = false;
  bool _thinking = false; // 힌트 계산 중
  int _levelRequest = 0;

  // 오늘의 도전: 이동 제한
  bool get _daily => widget.dailyChallenge;
  bool get _ta => widget.timeAttack;

  // ── 타임어택 상태 ──
  static const int taBonusMs = 20000; // 한 판 깰 때마다 +20초
  static const int taExtendMs = 30000; // 시간이 다 되면 광고 보고 한 번 +30초
  static const int taCoinsPerBoard = 15;
  late final Ticker _taTicker = createTicker(_onTaTick);
  Duration _taPrev = Duration.zero;
  late double _taLeftMs = widget.timeAttackStartMs.toDouble(); // 처음 100초
  int _taStage = 0; // 이번 도전에서 깬 판 수
  int _taSeed = 0;
  int _taCoins = 0;
  bool _taOver = false;
  bool _taAdUsed = false;
  int _taShown = -1; // 화면에 보이는 0.1초 단위 (바뀔 때만 다시 그림)
  int _moveLimit = 0;
  int get _movesLeft => math.max(0, _moveLimit - _moves);

  // 물음표 칸 레벨
  bool _mystery = false;

  // 7차: 레벨 종류(보스·얼음·자물쇠), 보스 이동 제한, 미션 기록
  LevelKind _kind = LevelKind.normal;

  // 8차: 장치·판 모양 (어둠, 대형, 자유 배치, 목표 병)
  LevelSpec _spec = const LevelSpec(LevelKind.normal);
  bool get _boss => !_daily && _kind == LevelKind.boss;
  bool get _limited => _daily || _boss; // 이동 제한이 있는 판
  static const int bossMoveSlack = 8; // 보스: 정답 이동 수 + 8번
  bool _hintUsed = false;

  /// 장애물이 풀린 병: 병 번호 → (풀린 시각, 사라진 장애물). 풀리는 연출에 씀
  final Map<int, (Duration, _Obs)> _unblocked = {};
  static const Duration _unblockDuration = Duration(milliseconds: 700);

  // 1레벨 손가락 튜토리얼: 0,1 = 첫 수(고르기, 붓기), 2,3 = 둘째 수, 4 = 마무리 안내. null 이면 없음
  int? _tutStep;
  List<int> _tutPath = const [];
  bool get _tutGuiding => _tutStep != null && _tutStep! < 4 && _tutStep! < _tutPath.length;

  // 힌트 표시 (출발 → 도착)
  (int, int)? _hint;
  late final AnimationController _hintPulse = AnimationController(
      vsync: this, animationBehavior: AnimationBehavior.preserve, duration: const Duration(milliseconds: 700));

  final GlobalKey _boardKey = GlobalKey();
  List<GlobalKey> _bottleKeys = [];

  // 13차: 지금 붓고 있는 병들 (서로 다른 병끼리는 동시에 부을 수 있음)
  final List<_Pour> _pours = [];
  final ValueNotifier<int> _pourTick = ValueNotifier(0);

  // 코르크·파티클 효과용 시계
  late final Ticker _fxTicker;
  // 8차: 병 등급 이펙트 시계 (6초 한 바퀴)
  late final AnimationController _aura = AnimationController(
      vsync: this, animationBehavior: AnimationBehavior.preserve, duration: const Duration(seconds: 6))
    ..repeat();
  final ValueNotifier<Duration> _fxClock = ValueNotifier(Duration.zero);

  /// 10차: 가운데 큰 병이 다 차서 폭죽처럼 터지며 날아가기 시작한 때
  Duration? _goalLaunch;
  // 12차: 큰 병 속 스테이지 보석. 병이 터지면 튀어나오고, 누르면(또는 잠시 뒤 저절로) 보석 상자로 들어감
  Duration? _gemOutAt;
  Duration? _gemTakeAt;
  Completer<void>? _gemWait;
  (StageGem, bool, bool)? _gotGem; // 보석, 처음 얻었는지, 한 보석의 모양을 다 모았는지
  static const int _gemPopMs = 550;

  /// 12차: 타임어택을 빼면 모든 판에 가운데 큰 병(목표 병)이 있음
  bool get _goalOn => _spec.goal || (!_ta && _bottles.length >= 6);

  /// 이 판의 보석 (오늘의 도전은 날짜마다)
  StageGem get _stageGem => StageGem.forLevel(_daily ? _data.dayNumber : math.max(1, _level));
  static const int _goalChargeMs = 600;
  static const int _goalFlyMs = 900;
  Duration _fxBase = Duration.zero;
  final Map<int, Duration> _corkStart = {};
  final List<ParticleBurst> _bursts = [];
  static const Duration _corkDuration = Duration(milliseconds: 650);

  // 완성된 병 → 위로 '슝' 날아올라 보물로 변신 → 진열대에 쏙
  static const Duration _flyDelay = Duration(milliseconds: 520);
  static const Duration _flyDuration = Duration(milliseconds: 1050);
  static const double _landAt = 0.78; // 진열대에 닿는 시점 (비행 구간 비율)
  final Map<int, Duration> _flyStart = {}; // 병 번호 → 날아오르기 시작 시각
  final List<int> _trophyOrder = []; // 완성된 순서 (병 번호)
  final Set<int> _launched = {};
  final Map<int, Duration> _landedAt = {};
  final List<_FloatText> _texts = [];
  int _treasureSlots = 0;
  int _lastCompleteMove = -10;
  int _combo = 0;
  int _praise = 0;
  static const _praises = ['좋아요!', '멋져요!', '훌륭해요!', '완벽해요!', '최고예요!', '대단해요!'];

  BannerAd? _banner;
  bool _bannerLoaded = false;

  bool get _busy => _pours.isNotEmpty || _loading || _won || _thinking;

  /// 13차: 병 누르기는 붓는 중에도 받음 (다른 병끼리 함께 붓기)
  bool get _tapLocked => _loading || _won || _thinking;

  /// [i] 병이 지금 붓기에 쓰이는 중인지
  bool _inPour(int i) => _pours.any((p) => p.bottles.contains(i));

  /// i 번째 병의 모양 (섞기 설정, 스페셜 스테이지 반영)
  BottleSkin _skinOf(int i) {
    final shapes = _data.shapesForLevel(_level);
    return shapes[(i + _level) % shapes.length];
  }

  @override
  void initState() {
    super.initState();
    _fxTicker = createTicker(_onFxTick);
    if (widget.adsEnabled && AdHelper.canRequest) {
      _banner = BannerAd(
        adUnitId: AdHelper.bannerAdUnitId,
        size: AdSize.banner,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (_) {
            if (mounted) setState(() => _bannerLoaded = true);
          },
          onAdFailedToLoad: (ad, _) {
            ad.dispose();
            _banner = null;
          },
        ),
      )..load();
      AdHelper.loadInterstitial();
      AdHelper.loadRewarded();
    }
    if (_ta) {
      _taSeed = DateTime.now().millisecondsSinceEpoch % 100000;
      _startTimeAttack();
      _taTicker.start();
    } else if (_daily) {
      _startDaily();
    } else {
      _startLevel(widget.startLevel ?? _data.level);
    }
  }

  @override
  void dispose() {
    if (_pours.isNotEmpty) SoundManager.stopPour();
    for (final p in _pours) {
      p.ctrl.dispose();
    }
    _pourTick.dispose();
    _hintPulse.dispose();
    _fxTicker.dispose();
    _taTicker.dispose();
    _aura.dispose();
    _fxClock.dispose();
    _banner?.dispose();
    _toastTimer?.cancel();
    _missionTimer?.cancel();
    super.dispose();
  }

  // ───────────────────────── 레벨 ─────────────────────────

  Future<void> _startLevel(int level) async {
    final request = ++_levelRequest;
    setState(() {
      _level = level;
      _loading = true;
      _won = false;
      _selected = null;
      _hint = null;
    });
    List<BottleModel> generated;
    try {
      // 판 섞기는 별도 Isolate 에서 계산 (화면 멈춤 방지)
      generated = await compute(LevelGenerator.generateLevel, level);
    } catch (_) {
      generated = LevelGenerator.generateLevel(level);
    }
    if (!mounted || request != _levelRequest) return;
    final kind = LevelGenerator.kindOf(level);
    final spec = LevelGenerator.specOf(level);
    // 보스: 정답까지 이동 수 + 여유분이 이동 제한 (어둠 보스는 4번 더)
    var bossLimit = 0;
    if (kind == LevelKind.boss) {
      List<int> path;
      try {
        path = await compute(HintSolver.solveInput, SolveInput.of(generated));
      } catch (_) {
        path = HintSolver.solveInput(SolveInput.of(generated));
      }
      if (!mounted || request != _levelRequest) return;
      bossLimit = path.isNotEmpty ? path.length ~/ 2 + bossMoveSlack + (spec.dark ? 4 : 0) : 80;
    }
    // 1레벨 첫 플레이: 손가락으로 첫 두 수를 알려 줌
    if (level == 1 && !_data.tutorialDone) {
      _tutPath = HintSolver.solveInput(SolveInput.of(generated));
      _tutStep = _tutPath.isEmpty ? null : 0;
      if (_tutStep != null) _hintPulse.repeat(reverse: true);
    } else {
      _tutStep = null;
    }
    final mystery = LevelGenerator.isMysteryLevel(level);
    if (mystery) {
      // 맨 위 한 칸만 보이고 아래 칸은 물음표
      for (final b in generated) {
        b.hidden = b.isEmpty ? 0 : b.layers.length - 1;
      }
    }
    setState(() {
      _mystery = mystery;
      _kind = kind;
      _spec = spec;
      _moveLimit = bossLimit;
      _initial = [for (final b in generated) b.clone()];
      _resetBoard();
      _loading = false;
    });
    if (kind == LevelKind.boss) {
      SoundManager.play(Sfx.boss);
      SoundManager.haptic(HapticKind.heavy);
      _toast(spec.dark
          ? '🌑 어둠의 보스 「${regionForLevel(level).bossName}」! 맨 위 한 칸만 보여요. $_moveLimit번 안에 왕관 물병을 채우면 큰 보상'
          : '👑 보스 「${regionForLevel(level).bossName}」의 왕관 물병! $_moveLimit번 안에 가득 채우면 큰 보상');
    } else if (_tutStep != null) {
      // 튜토리얼 말풍선이 안내함
    } else if (_specToast(spec) case final String t) {
      _toast(t);
    } else if (kind == LevelKind.ice) {
      _toast('❄ 얼음 병! 다른 병을 하나 채우면 녹아요');
    } else if (kind == LevelKind.lock) {
      _toast('🔒 자물쇠 병! 자물쇠와 같은 색 병을 채우면 열려요');
    } else if (GameData.isSpecialLevel(level)) {
      _toast('★ 스페셜 스테이지! 모든 병 모양이 나와요');
    } else if (mystery) {
      _toast('❓ 물음표 레벨! 위 칸을 옮기면 아래 색이 드러나요');
    }
  }

  /// 오늘의 도전: 날짜마다 같은 판, 정답까지의 이동 수에 여유를 조금 더한 이동 제한
  Future<void> _startDaily() async {
    final request = ++_levelRequest;
    final day = _data.todayNumber;
    setState(() {
      _level = day;
      _loading = true;
      _won = false;
      _selected = null;
      _hint = null;
    });
    List<BottleModel> generated;
    try {
      generated = await compute(LevelGenerator.generateDaily, day);
    } catch (_) {
      generated = LevelGenerator.generateDaily(day);
    }
    final dark = LevelGenerator.isDarkDaily(day);
    if (dark) {
      for (final b in generated) {
        b.hidden = b.isEmpty ? 0 : b.layers.length - 1;
      }
    }
    final state = [for (final b in generated) List<int>.from(b.layers)];
    List<int> path;
    try {
      path = await compute(HintSolver.solve, state);
    } catch (_) {
      path = HintSolver.solve(state);
    }
    if (!mounted || request != _levelRequest) return;
    final solution = path.length ~/ 2;
    setState(() {
      _mystery = false;
      _kind = LevelKind.normal;
      _spec = LevelSpec(LevelKind.normal, dark: dark);
      _tutStep = null;
      // 풀이를 못 찾으면(아주 드묾) 넉넉하게 60번
      _moveLimit = solution > 0 ? solution + dailyMoveSlack + (dark ? 4 : 0) : 60;
      _initial = [for (final b in generated) b.clone()];
      _resetBoard();
      _loading = false;
    });
    _toast(dark ? '🌑 오늘은 어둠의 도전! 맨 위 한 칸만 보여요. $_moveLimit번 안에 채워 보세요' : '오늘의 도전! $_moveLimit번 안에 모두 채워 보세요');
  }

  // ───────────────────────── 타임어택 ─────────────────────────

  String _taClock() {
    final total = math.max(0, _taLeftMs).ceil() ~/ 1000;
    return '${total ~/ 60}:${(total % 60).toString().padLeft(2, '0')}';
  }

  /// 시계는 생각하는 시간에만 흐름: 붓는 애니메이션, 판 준비, 팝업·설정 창이 떠 있을 때는 멈춤
  /// (그래서 붓기 속도를 느리게 해도 손해가 없음)
  void _onTaTick(Duration elapsed) {
    var dt = (elapsed - _taPrev).inMicroseconds / 1000.0;
    _taPrev = elapsed;
    if (dt > 100) dt = 100; // 앱이 잠깐 멈췄다 돌아와도 한꺼번에 줄지 않게
    if (!mounted || _taOver || _busy) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    _taLeftMs -= dt;
    if (_taLeftMs <= 0) {
      _taLeftMs = 0;
      _taTimeUp();
      return;
    }
    final shown = (_taLeftMs / 100).ceil();
    if (shown != _taShown) {
      final secBefore = (_taShown * 100 / 1000).ceil();
      _taShown = shown;
      final sec = (_taLeftMs / 1000).ceil();
      if (sec != secBefore && sec <= 5 && sec > 0) SoundManager.play(Sfx.tap);
      setState(() {});
    }
  }

  Future<void> _startTimeAttack() async {
    final request = ++_levelRequest;
    setState(() {
      _level = _taStage + 1;
      _loading = true;
      _won = false;
      _selected = null;
      _hint = null;
    });
    final arg = (_taStage, _taSeed);
    List<BottleModel> generated;
    try {
      generated = await compute(LevelGenerator.generateTimeAttack, arg);
    } catch (_) {
      generated = LevelGenerator.generateTimeAttack(arg);
    }
    if (!mounted || request != _levelRequest) return;
    setState(() {
      _mystery = false;
      _kind = LevelKind.normal;
      _spec = const LevelSpec(LevelKind.normal);
      _tutStep = null;
      _moveLimit = 0;
      _initial = [for (final b in generated) b.clone()];
      _resetBoard();
      _loading = false;
    });
    if (_taStage == 0) {
      _toast('⏱ 타임어택! 시간 안에 최대한 많이 채워요. 한 판 깰 때마다 +${taBonusMs ~/ 1000}초 (붓는 동안엔 시계가 멈춰요)');
    }
  }

  Future<void> _taWin() async {
    setState(() {
      _won = true;
      _taStage++;
      _taLeftMs += taBonusMs;
      _taCoins += taCoinsPerBoard;
    });
    _data.addCoins(taCoinsPerBoard);
    _data.track(Stat.clears);
    SoundManager.play(Sfx.win);
    SoundManager.haptic(HapticKind.medium);
    final size = _boardSize(_bottles.length);
    final now = _fxClock.value;
    for (int k = 0; k < 3; k++) {
      _bursts.add(ParticleBurst.around(
        Offset(size.width * (0.2 + 0.3 * k), size.height * 0.3),
        waterColor((k * 3 + _taStage) % BottleModel.colorPalette.length),
        now + Duration(milliseconds: k * 120),
        count: 26,
        speed: 260,
        life: const Duration(milliseconds: 1100),
        seed: _taStage * 5 + k,
      ));
    }
    _startFx();
    _toast('+${taBonusMs ~/ 1000}초! $_taStage판 클리어 · 코인 +$taCoinsPerBoard');
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    if (!mounted || _taOver) return;
    _startTimeAttack();
  }

  Future<void> _taTimeUp() async {
    setState(() => _taOver = true);
    SoundManager.play(Sfx.error);
    SoundManager.haptic(HapticKind.heavy);
    final newBest = _data.recordTimeAttack(_taStage);
    final choice = await showGeneralDialog<String>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 380),
      pageBuilder: (_, __, ___) => _TimeAttackOverDialog(
        boards: _taStage,
        best: _data.timeAttackBest,
        newBest: newBest,
        coins: _taCoins,
        canExtend: !_taAdUsed && !_won,
        extendSec: taExtendMs ~/ 1000,
      ),
      transitionBuilder: (_, anim, __, child) => ScaleTransition(
        scale: CurvedAnimation(parent: anim, curve: Curves.easeOutBack),
        child: FadeTransition(opacity: anim, child: child),
      ),
    );
    if (!mounted) return;
    switch (choice) {
      case 'extend':
        AdHelper.showRewarded(context, onRewardEarned: () {
          if (!mounted) return;
          setState(() {
            _taAdUsed = true;
            _taLeftMs = taExtendMs.toDouble();
            _taOver = false;
          });
          SoundManager.play(Sfx.unlock);
          _toast('⏱ +${taExtendMs ~/ 1000}초! 계속해요');
        });
        // 광고를 끝까지 못 보면 다시 결과 창
        Future<void>.delayed(const Duration(milliseconds: 400), () {
          if (mounted && _taOver && (ModalRoute.of(context)?.isCurrent ?? false)) _taTimeUp();
        });
      case 'retry':
        setState(() {
          _taStage = 0;
          _taCoins = 0;
          _taAdUsed = false;
          _taLeftMs = widget.timeAttackStartMs.toDouble();
          _taOver = false;
          _taSeed = (_taSeed * 31 + 17) % 100000;
        });
        _startTimeAttack();
      default:
        Navigator.of(context).maybePop();
    }
  }

  /// 오늘의 도전 이동 제한 여유분
  static const int dailyMoveSlack = 5;

  void _resetBoard() {
    _bottles = [for (final b in _initial) b.clone()];
    _history.clear();
    _undoLeft = _undoPerLevel;
    _extraAdded = 0;
    _hintsFree = _freeHintsPerLevel;
    _itemsUsed = 0;
    _moves = 0;
    _selected = null;
    _hint = null;
    _corkStart.clear();
    _flyStart.clear();
    _trophyOrder.clear();
    _launched.clear();
    _landedAt.clear();
    _goalLaunch = null;
    _gemOutAt = null;
    _gemTakeAt = null;
    _gemWait = null;
    _gotGem = null;
    _texts.clear();
    _combo = 0;
    _lastCompleteMove = -10;
    _hintUsed = false;
    _unblocked.clear();
    if (_tutStep != null) _tutStep = 0; // 다시 시작하면 튜토리얼도 처음부터
    // 완성될 병 수 (대형 레벨은 같은 색 병이 여러 개)
    _treasureSlots = _initial.fold<int>(0, (a, b) => a + b.layers.length) ~/ BottleModel.maxCapacity;
    _levelRequest++; // 병이 다시 떨어지는 등장 애니메이션
    _bottleKeys = List.generate(_bottles.length, (_) => GlobalKey());
  }

  // ───────────────────────── 입력 ─────────────────────────

  void _onBottleTap(int index) {
    if (_tapLocked) return;
    if (_flyStart.containsKey(index)) return; // 이미 보물이 되어 날아간 자리
    // 13차: 붓는 중인 병은 끝날 때까지 기다림 (다른 병은 바로 골라서 부을 수 있음)
    if (_inPour(index)) {
      SoundManager.haptic(HapticKind.light);
      return;
    }
    if (_pours.isNotEmpty && _tutGuiding) return;
    // 튜토리얼 중에는 손가락이 가리키는 병만 누를 수 있음
    if (_tutGuiding && index != _tutPath[_tutStep!]) {
      SoundManager.haptic(HapticKind.light);
      return;
    }
    if (!_tutGuiding) _clearHint();
    final tapped = _bottles[index];
    final sel = _selected;
    if (tapped.blocked) {
      SoundManager.play(Sfx.error);
      SoundManager.haptic(HapticKind.medium);
      _toast(tapped.frozen > 0
          ? '❄ 얼어 있어요. 다른 병을 ${tapped.frozen == 1 ? '하나' : '${tapped.frozen}개 더'} 채우면 녹아요'
          : tapped.chain > 0
              ? '⛓ 사슬에 묶여 있어요. ${tapped.chain}번 더 옮기면 풀려요'
              : tapped.curtain
                  ? '🎭 커튼 병이에요. ${waterColorNames[tapped.lockColor]} 병을 채우면 커튼이 걷혀요'
                  : '🔒 잠겨 있어요. ${waterColorNames[tapped.lockColor]} 병을 채우면 열려요');
      setState(() => _selected = null);
      return;
    }
    if (sel == null && tapped.rock > 0 && !tapped.isEmpty && !tapped.isCompleted) {
      SoundManager.play(Sfx.error);
      SoundManager.haptic(HapticKind.medium);
      _toast('🪨 바위에 박혀서 물을 뺄 수 없어요. 다른 병을 ${tapped.rock == 1 ? '하나' : '${tapped.rock}개'} 채우면 부서져요');
      return;
    }
    if (sel == null) {
      if (tapped.isEmpty || tapped.isCompleted) {
        SoundManager.play(Sfx.error);
        SoundManager.haptic(HapticKind.light);
        return;
      }
      SoundManager.playOneOf(const [Sfx.select, Sfx.select2]);
      SoundManager.haptic(HapticKind.select);
      setState(() {
        _selected = index;
        if (_tutGuiding) _advanceTutorial();
      });
      return;
    }
    if (sel == index) {
      SoundManager.haptic(HapticKind.select);
      setState(() => _selected = null);
      return;
    }
    if (BottleModel.canMove(_bottles, sel, index)) {
      // 파이프로 함께 채워질 병이 다른 붓기에 쓰이고 있으면 잠깐 기다림
      final flowBottles = {for (final (k, _) in BottleModel.flowOf(_bottles, sel, index)) k};
      if (flowBottles.any(_inPour)) {
        SoundManager.haptic(HapticKind.light);
        return;
      }
      if (_limited && _movesLeft - _pours.length <= 0) {
        SoundManager.play(Sfx.error);
        SoundManager.haptic(HapticKind.medium);
        return;
      }
      if (_tutGuiding) _advanceTutorial();
      _beginPour(sel, index);
      return;
    }
    // 못 붓는 병: 그 병을 새로 고를 수 있으면 선택을 옮김
    SoundManager.play(Sfx.error);
    SoundManager.haptic(HapticKind.heavy);
    final color = _bottles[sel].topColor;
    if (tapped.capped) {
      _toast('🔧 파이프 병은 위가 막혀 있어요. 깔때기 병에 부으면 파이프로 흘러 들어가요');
    } else if (tapped.onlyColor >= 0 && color != null && color != tapped.onlyColor) {
      _toast('💧 이 병은 ${waterColorNames[tapped.onlyColor]} 물만 받아요');
    }
    if (!tapped.isEmpty && !tapped.isCompleted && tapped.rock == 0) {
      setState(() => _selected = index);
    } else {
      setState(() => _selected = null);
    }
  }

  void _advanceTutorial() {
    final next = _tutStep! + 1;
    _tutStep = next >= _tutPath.length || next >= 4 ? 4 : next;
    if (_tutStep == 4) {
      _hintPulse.stop();
      _hintPulse.value = 0;
    }
  }

  void _skipTutorial() {
    _data.finishTutorial();
    _hintPulse.stop();
    setState(() => _tutStep = null);
  }

  // ───────────────────────── 붓기 애니메이션 ─────────────────────────

  Offset _slotTopLeft(int i) {
    final boardBox = _boardKey.currentContext?.findRenderObject() as RenderBox?;
    final box = _bottleKeys[i].currentContext?.findRenderObject() as RenderBox?;
    if (boardBox != null && box != null && box.attached) {
      return box.localToGlobal(Offset.zero, ancestor: boardBox);
    }
    return _layoutSlot(i, _bottles.length);
  }

  // 8차: 목표 병 띠, 대형 레벨 줄 높이, 자유 배치 (13차: 줄 간격과 목표 병 띠를 좁혀 판을 크게)
  double get _goalBand => _side ? 0 : 186;
  double get _rowH => _bottles.length > 12 ? 214 : _slotH;
  double _gridW(int n) => _perRow(n) * _slotW;
  static int _perRow(int n) => LevelGenerator.rowLength(n);
  int _rowCount(int n) => (n + _perRow(n) - 1) ~/ _perRow(n);

  /// 병 자리 (보드 좌표, 병 왼쪽 위)
  Offset _layoutSlot(int i, int n) {
    final perRow = _perRow(n);
    final row = i ~/ perRow;
    final col = i % perRow;
    final inRow = math.min(perRow, n - row * perRow);
    final width = perRow * _slotW;
    var x = (width - inRow * _slotW) / 2 + col * _slotW + (_slotW - BottleGeom.width) / 2;
    var y = _topMargin + row * _rowH + (_goalOn && row >= 1 ? _goalBand : 0);
    if (_spec.scatter) {
      // 줄을 맞추지 않고 지그재그로 흩어 놓음
      x += 9 * math.sin(i * 2.3 + 0.7);
      y += (col.isOdd ? 52 : 0) + 16 * math.sin(i * 1.7 + row * 0.9);
    }
    return Offset(x, y);
  }

  Size _boardSize(int n) {
    final rows = _rowCount(n);
    final side = _goalOn && _side;
    final h = _topMargin + rows * _rowH - 28 + (_goalOn ? _goalBand : 0) + (_spec.scatter ? 70 : 0);
    return Size(_gridW(n) + (side ? _sideW : 0), side ? math.max(h, GoalVesselPainter.size.height + 60) : h);
  }

  /// 목표 병 자리 (보드 좌표, 왼쪽 위)
  Offset get _goalTopLeft {
    final n = _bottles.length;
    if (_side) {
      final h = _boardSize(n).height;
      return Offset(
          _gridW(n) + (_sideW - GoalVesselPainter.size.width) / 2, (h - GoalVesselPainter.size.height) / 2 + 6);
    }
    final rows = _rowCount(n);
    final y = _topMargin + (rows >= 2 ? _rowH : 0) - 26 + (_spec.scatter ? 30 : 0);
    return Offset(_gridW(n) / 2 - GoalVesselPainter.size.width / 2, y);
  }

  /// 13차: 판이 들어갈 자리에 두 배치를 맞춰 보고 병이 더 크게 보이는 쪽을 고름
  bool _pickSide(Size area) {
    if (!_goalOn || area.width <= 0 || area.height <= 0) return false;
    final keep = _side;
    _side = false;
    final a = _boardSize(_bottles.length);
    _side = true;
    final b = _boardSize(_bottles.length);
    _side = keep;
    double scale(Size s) => math.min(area.width / s.width, area.height / s.height);
    return scale(b) > scale(a) * 1.15; // 큰 병은 되도록 가운데에 둠
  }

  void _beginPour(int from, int to) {
    final src = _bottles[from];
    final dst = _bottles[to];
    final srcSkin = _skinOf(from);
    final home = _slotTopLeft(from);
    final rest = home.translate(0, -_lift);
    final target = _slotTopLeft(to);
    final board = _boardSize(_bottles.length);
    final flow = BottleModel.flowOf(_bottles, from, to);
    final amount = flow.fold<int>(0, (a, e) => a + e.$2);

    // 대상 쪽으로 기울이되, 병 몸통이 화면 밖으로 너무 나가면 반대로 기울임
    double dir = target.dx >= home.dx ? 1 : -1;
    if (dir > 0 && target.dx < 110) dir = -1;
    if (dir < 0 && target.dx > board.width - 110 - BottleGeom.width) dir = 1;
    final tilt = dir * _tiltMax;
    // 깔때기 병은 깔때기 위에서 부음
    final mouth = target + Offset(BottleGeom.width / 2 - dir * 4, dst.isFunnel ? -30 : -6);
    final pourTopLeft = BottleRenderer.topLeftForLip(srcSkin, mouth, tilt);

    final pourMs = pourMsFor(amount);
    final total = _moveMs + pourMs + _backMs;
    final pour = _Pour(
      from: from,
      to: to,
      srcSkin: srcSkin,
      dstSkin: _skinOf(to),
      color: src.topColor!,
      amount: amount,
      targetStartUnits: dst.layers.length,
      restTopLeft: rest,
      homeTopLeft: home,
      pourTopLeft: pourTopLeft,
      tilt: tilt,
      targetTopLeft: target,
      flow: flow,
    )
      ..moveEnd = _moveMs / total
      ..pourEnd = (_moveMs + pourMs) / total;
    // 12차: 휴대폰의 '애니메이션 줄이기·없애기' 설정(절전 모드가 켜기도 함)이 있으면 Flutter는 기본으로
    // 애니메이션을 20배 빠르게 끝냄. 게임 화면의 움직임은 설정과 상관없이 정해진 시간대로 흐르게 함 (preserve).
    pour.ctrl = AnimationController(
        vsync: this, animationBehavior: AnimationBehavior.preserve, duration: Duration(milliseconds: total))
      ..addListener(() => _onPourTick(pour))
      ..addStatusListener((st) {
        if (st == AnimationStatus.completed) _finishPour(pour);
      });
    setState(() {
      _selected = null;
      _pours.add(pour);
    });
    pour.ctrl.forward(from: 0);
  }

  void _onPourTick(_Pour p) {
    _pourTick.value++;
    final v = p.ctrl.value;
    // 12차: 물줄기가 끊기는 순간 붓는 소리도 함께 멈춤 (소리가 물보다 길게 남지 않게)
    if (p.soundPlayed && !p.soundStopped && v >= p.pourEnd) _stopPourSound(p);
    if (!p.soundPlayed && v >= p.moveEnd) {
      p.soundPlayed = true;
      p.sfx = SoundManager.pourSfx(p.amount, GameScreenTiming.speed);
      SoundManager.play(p.sfx!);
      SoundManager.haptic(HapticKind.light);
    }
    // 물줄기가 끊길 때 물방울 '똑'
    if (!p.dripPlayed && _pourT(p) >= 0.93) {
      p.dripPlayed = true;
      SoundManager.play(Sfx.drip);
    }
    // 물줄기가 수면에 닿는 순간 작은 물방울 튀김
    if (!p.splashDone && _pourT(p) >= 0.10) {
      p.splashDone = true;
      // 빈 병 바닥에 처음 닿을 때는 '찰랑' 소리를 더함
      if (p.targetStartUnits == 0) SoundManager.play(Sfx.splash);
      final y = p.targetTopLeft.dy + BottleRenderer.surfaceY(p.dstSkin, p.targetStartUnits.toDouble());
      _bursts.add(ParticleBurst.around(
        Offset(p.targetTopLeft.dx + BottleGeom.width / 2, y),
        waterColor(p.color),
        _fxClock.value,
        count: 12,
        speed: 120,
        life: const Duration(milliseconds: 600),
        seed: _moves * 13 + p.to,
      ));
      _startFx();
    }
  }

  /// 이 붓기의 물소리를 멈춤 (같은 소리로 붓는 다른 병이 있으면 그대로 둠)
  void _stopPourSound(_Pour p) {
    if (p.soundStopped) return;
    p.soundStopped = true;
    final sfx = p.sfx;
    if (sfx == null) return;
    final shared = _pours.any((o) => o != p && o.sfx == sfx && o.soundPlayed && !o.soundStopped);
    if (!shared) SoundManager.stopSfx(sfx);
  }

  /// 물줄기 시간 진행 0..1 (물줄기가 자라고 끊기는 시점)
  double _pourT(_Pour p) => ((p.ctrl.value - p.moveEnd) / (p.pourEnd - p.moveEnd)).clamp(0.0, 1.0);

  /// 물이 옮겨진 비율 0..1: 물줄기가 닿은 뒤 천천히 시작해 고르게 흐르다 부드럽게 끝남
  double _pourProgress(_Pour p) {
    // 10차: 가운데서 확 빨라지지 않게, 거의 일정한 빠르기로 차오름 (양 끝만 부드럽게)
    final u = ((_pourT(p) - 0.07) / 0.86).clamp(0.0, 1.0);
    return 0.65 * u + 0.35 * Curves.easeInOutSine.transform(u);
  }

  /// 지금 흐르는 세기 0..1 (물줄기 굵기, 수면 출렁임)
  double _pourFlow(_Pour p) {
    final t = _pourT(p);
    final u = ((t - 0.07) / 0.86).clamp(0.0, 1.0);
    return math.max(t > 0 && t < 1 ? 0.25 : 0.0, math.sin(math.pi * u));
  }

  /// 받는 병 수면 출렁임: 붓는 동안 세고, 끝난 뒤 잦아듦
  double _rippleOf(_Pour p) {
    final v = p.ctrl.value;
    if (v <= p.moveEnd) return 0;
    if (v <= p.pourEnd) return 0.35 + 0.65 * _pourFlow(p);
    return 0.6 * math.exp(-(v - p.pourEnd) / (1 - p.pourEnd) * 4);
  }

  /// 초 단위 애니메이션 시계 (물줄기·물결 움직임)
  double _pourClock(_Pour p) => p.ctrl.value * (p.ctrl.duration?.inMilliseconds ?? 1500) / 1000;

  /// 현재 프레임의 떠 있는 병 위치와 각도
  (Offset, double) _floatingPose(_Pour p) {
    final v = p.ctrl.value;
    final skin = p.srcSkin;
    final moveEnd = p.moveEnd, pourEnd = p.pourEnd;
    if (v <= moveEnd) {
      final e = Curves.easeInOutCubic.transform(v / moveEnd);
      final dist = (p.pourTopLeft - p.restTopLeft).distance;
      final arc = math.sin(math.pi * e) * (46 + dist * 0.14); // 포물선 높이
      final pos = Offset.lerp(p.restTopLeft, p.pourTopLeft, e)!.translate(0, -arc);
      final angle = p.tilt * Curves.easeInQuad.transform(e);
      return (pos, angle);
    }
    if (v <= pourEnd) {
      // 60도로 기울여 붓고, 비워질수록 아주 조금 더 기울임 (60도 → 64도)
      final extra = 1 + 0.07 * _pourProgress(p);
      final angle = p.tilt * extra;
      final mouth = BottleRenderer.lipWorld(skin, p.pourTopLeft, p.tilt);
      return (BottleRenderer.topLeftForLip(skin, mouth, angle), angle);
    }
    final e = Curves.easeInOutCubic.transform((v - pourEnd) / (1 - pourEnd));
    final mouth = BottleRenderer.lipWorld(skin, p.pourTopLeft, p.tilt);
    final start = BottleRenderer.topLeftForLip(skin, mouth, p.tilt * 1.07);
    final arc = math.sin(math.pi * e) * 30;
    final pos = Offset.lerp(start, p.homeTopLeft, e)!.translate(0, -arc);
    return (pos, p.tilt * 1.07 * (1 - e));
  }

  void _finishPour(_Pour p) {
    if (!_pours.contains(p)) return;
    final source = _bottles[p.from];
    final hiddenBefore = source.hidden;
    final before = [for (final b in _bottles) _Obs.of(b)];
    _stopPourSound(p);
    // 13차: 되돌리기 기록은 물이 실제로 옮겨지는 순간에 남김 (여러 병을 함께 부어도 순서대로)
    _history.add([for (final b in _bottles) b.clone()]);
    final result = BottleModel.move(_bottles, p.from, p.to);
    if (result == null) _history.removeLast();
    _moves++;
    setState(() => _pours.remove(p));
    p.ctrl.dispose();
    if (result == null) return;

    // 물음표 칸이 드러남
    if (source.hidden < hiddenBefore && source.layers.isNotEmpty) {
      Future<void>.delayed(const Duration(milliseconds: 120), () => SoundManager.play(Sfx.reveal));
      final top = _slotTopLeft(p.from);
      final y = top.dy + BottleRenderer.surfaceY(_skinOf(p.from), source.layers.length - 0.5);
      _bursts.add(ParticleBurst.around(
          Offset(top.dx + BottleGeom.width / 2, y), waterColor(source.topColor!), _fxClock.value,
          count: 14, speed: 110, life: const Duration(milliseconds: 650), seed: _moves * 7 + p.from));
      _startFx();
    }

    final missionsDone = <String>[];
    final now = _fxClock.value;
    // 풀린 장애물: 얼음·자물쇠·커튼·바위·사슬
    var crack = false;
    for (int i = 0; i < _bottles.length; i++) {
      final after = _Obs.of(_bottles[i]);
      if (before[i].frozen > after.frozen && after.frozen > 0) crack = true; // 두 겹 얼음이 한 겹으로
      final gone = before[i].goneSince(after);
      if (gone.isEmpty) continue;
      final at = now + Duration(milliseconds: result.completed.isEmpty ? 80 : 250);
      _unblocked[i] = (at, gone);
      final c = _slotTopLeft(i) + const Offset(BottleGeom.width / 2, BottleGeom.height * 0.45);
      final (word, color, sfx) = gone.frozen > 0
          ? ('녹았어요!', const Color(0xFFBAE6FD), Sfx.ice)
          : gone.curtain
              ? ('커튼이 걷혔어요!', waterColor(gone.lock), Sfx.whoosh)
              : gone.lock >= 0
                  ? ('열렸어요!', waterColor(gone.lock), Sfx.unlock)
                  : gone.rock > 0
                      ? ('바위가 부서졌어요!', const Color(0xFFD6C7B0), Sfx.ice)
                      : ('사슬이 풀렸어요!', const Color(0xFFCBD5E1), Sfx.unlock);
      _bursts.add(ParticleBurst.around(c, color, at, count: 22, speed: 160, seed: _moves * 17 + i));
      _texts.add(_FloatText(word, c.translate(0, -60), at, gone.frozen > 0 ? color : const Color(0xFFFFD54F), 20));
      Future<void>.delayed(at - now + const Duration(milliseconds: 10), () => SoundManager.play(sfx));
      if (gone.frozen > 0) missionsDone.addAll(_data.track(Stat.ice));
      if (gone.lock >= 0 && !gone.curtain) missionsDone.addAll(_data.track(Stat.lock));
    }
    if (crack) Future<void>.delayed(const Duration(milliseconds: 260), () => SoundManager.play(Sfx.ice));

    for (final done in result.completed) {
      final target = _bottles[done];
      SoundManager.play(Sfx.corkPop);
      SoundManager.haptic(HapticKind.medium);
      missionsDone.addAll(_data.track(Stat.bottles));
      _corkStart[done] = now;
      final mouth = _slotTopLeft(done) + const Offset(BottleGeom.width / 2, 4);
      _bursts.add(ParticleBurst.around(mouth, waterColor(target.topColor!), now + const Duration(milliseconds: 180),
          seed: _moves * 31 + done));
      // 잠시 뒤 보물이 되어 날아오름 (목표 병 레벨은 목표 병으로)
      _flyStart[done] = now + _flyDelay;
      _trophyOrder.add(done);
      // 칭찬과 연속 완성 콤보
      _combo = (_moves - _lastCompleteMove <= 2) ? _combo + 1 : 1;
      _lastCompleteMove = _moves;
      if (_combo == 3) missionsDone.addAll(_data.track(Stat.combo3));
      final above = mouth.translate(0, -34);
      _texts.add(_FloatText(_praises[_praise++ % _praises.length], above, now, Colors.white, 22));
      if (_combo >= 2) {
        _texts.add(_FloatText('COMBO x$_combo', above.translate(0, -30), now + const Duration(milliseconds: 120),
            const Color(0xFFFFD54F), 26));
        Future<void>.delayed(const Duration(milliseconds: 160), () => SoundManager.play(Sfx.combo));
      }
    }
    _startFx();
    _announceMissions(missionsDone);
    if (_bottles.every((b) => b.isEmpty || b.isCompleted)) {
      _onWin();
    } else if (_limited && _movesLeft <= 0) {
      Future<void>.delayed(const Duration(milliseconds: 350), () {
        if (mounted && !_busy) _showOutOfMoves();
      });
    } else if (!HintSolver.hasAnyMove(_bottles)) {
      Future<void>.delayed(const Duration(milliseconds: 350), () {
        if (mounted && !_busy) _showStuck(noMoves: true);
      });
    }
  }

  /// 8차: 새 장치를 처음 만나는 판의 안내
  String? _specToast(LevelSpec spec) {
    final g = spec.gadgets;
    if (spec.big) return '🧪 대형 레벨! 병이 30개예요. 같은 색 병이 여러 개 있어요';
    if (spec.goal) return '💖 가운데 큰 병에 완성한 색이 모여요. 퐁이를 끝까지 띄워 보세요!';
    if (spec.scatter && g.isEmpty) return '🎲 병이 여기저기 흩어져 있어요';
    if (g.isEmpty) return null;
    final parts = [
      if (g.contains(Gadget.curtain)) '🎭 커튼 병은 꼬리표 색 병을 채우면 걷혀요',
      if (g.contains(Gadget.rock)) '🪨 바위 병은 받기만 해요. 다른 병을 채우면 부서져요',
      if (g.contains(Gadget.only)) '💧 색 전용 병은 표시된 색만 받아요',
      if (g.contains(Gadget.chain)) '⛓ 사슬 병은 숫자만큼 옮기면 풀려요',
      if (g.contains(Gadget.pipe)) '🔧 깔때기에 부으면 파이프 따라 옆 병까지 차례로 채워요',
    ];
    return parts.join(' · ');
  }

  /// 새로 끝난 오늘의 미션을 알려 줌
  void _announceMissions(List<String> done) {
    if (done.isEmpty) return;
    _missionTimer?.cancel();
    _missionTimer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      SoundManager.play(Sfx.mission);
      _toast('🎯 미션 완료! ${done.join(', ')} · 로비의 미션에서 보상을 받으세요');
    });
  }

  // ───────────────────────── 효과 시계 ─────────────────────────

  void _startFx() {
    if (!_fxTicker.isActive) {
      _fxBase = _fxClock.value;
      _fxTicker.start();
    }
  }

  void _onFxTick(Duration elapsed) {
    final now = _fxBase + elapsed;
    _fxClock.value = now;
    _bursts.removeWhere((b) => now - b.start > b.life);
    _texts.removeWhere((t) => now - t.start > const Duration(milliseconds: 1200));
    // 보물 비행: 출발 소리, 도착 소리와 반짝임
    for (final e in _flyStart.entries) {
      final i = e.key;
      if (!_launched.contains(i) && now >= e.value) {
        _launched.add(i);
        SoundManager.play(Sfx.whoosh);
        SoundManager.haptic(HapticKind.light);
      }
      final land = e.value + _flyDuration * _landAt;
      if (!_landedAt.containsKey(i) && now >= land && i < _bottles.length && _bottles[i].isCompleted) {
        _landedAt[i] = now;
        final color = _bottles[i].layers.first;
        final slot = _treasureSlotCenter(_trophyOrder.indexOf(i));
        SoundManager.play(Sfx.treasure);
        Future<void>.delayed(const Duration(milliseconds: 140), () => SoundManager.play(Sfx.sparkle));
        SoundManager.haptic(HapticKind.medium);
        _bursts.add(ParticleBurst.around(slot, waterColor(color), now, count: 24, speed: 170, seed: i * 17 + _moves));
        _texts.add(_FloatText(treasureName(color), slot.translate(0, 44), now, const Color(0xFFFFE082), 15));
        // 보물은 판을 깼을 때 한꺼번에 도감에 넣음 (다시 시작으로 여러 번 모으기 방지)
      }
    }
    final corksRunning = _corkStart.values.any((s) => now - s < _corkDuration);
    final flying = _flyStart.values.any((s) => now < s + _flyDuration);
    final landing = _landedAt.values.any((s) => now - s < const Duration(milliseconds: 600));
    final unblocking = _unblocked.values.any((u) => now - u.$1 < _unblockDuration);
    final launching = _goalLaunch != null && now - _goalLaunch! < const Duration(milliseconds: 2200);
    final gemMoving =
        _gemOutAt != null && (_gemTakeAt == null || now - _gemTakeAt! < const Duration(milliseconds: 700));
    if (_bursts.isEmpty &&
        !corksRunning &&
        !flying &&
        !landing &&
        !unblocking &&
        !launching &&
        !gemMoving &&
        _texts.isEmpty) {
      _fxTicker.stop();
    }
  }

  /// 진열대 칸 가운데 (보드 좌표)
  Offset _treasureSlotCenter(int k) {
    if (_goalOn) return _goalTopLeft + Offset(GoalVesselPainter.size.width / 2, 20);
    final width = _boardSize(_bottles.length).width;
    final m = math.max(1, _treasureSlots);
    final cell = math.min(46.0, (width - 24) / m);
    final x = width / 2 - cell * m / 2 + cell * (k + 0.5);
    return Offset(x, _shelfTop + _shelfH / 2);
  }

  double get _treasureCell {
    final width = _boardSize(_bottles.length).width;
    return math.min(46.0, (width - 24) / math.max(1, _treasureSlots));
  }

  double _corkT(int i) {
    final s = _corkStart[i];
    if (s == null) return 1;
    return ((_fxClock.value - s).inMicroseconds / _corkDuration.inMicroseconds).clamp(0.0, 1.0);
  }

  // ───────────────────────── 승리 ─────────────────────────

  int get _reward {
    if (_daily) return GameData.challengeReward;
    if (_boss) return GameData.bossCoins;
    final base = (20 + (_level ~/ 5) * 5) * (GameData.isSpecialLevel(_level) ? 2 : 1);
    return _mystery ? base + 15 : base;
  }

  Future<void> _onWin() async {
    if (_ta) return _taWin();
    setState(() => _won = true);
    final cleared = _level;
    final collected = [
      for (final i in _trophyOrder)
        if (i < _bottles.length) _bottles[i].layers.first
    ];
    _data.collectTreasures(collected);
    int reward;
    final wasBoss = _boss;
    final missionsDone = <String>[];
    if (_daily) {
      reward = _data.completeChallenge(); // 오늘 이미 깼으면 0
      if (reward > 0) missionsDone.addAll(_data.track(Stat.daily));
    } else if (wasBoss) {
      reward = GameData.bossCoins;
      _data.rewardBoss(); // 코인 500 + 힌트 3
      _data.completeLevel(cleared);
      missionsDone.addAll(_data.track(Stat.boss));
    } else {
      reward = _reward;
      _data.addCoins(reward);
      _data.completeLevel(cleared);
    }
    missionsDone.addAll(_data.track(Stat.clears));
    if (!_hintUsed) missionsDone.addAll(_data.track(Stat.noHint));
    if (_mystery) missionsDone.addAll(_data.track(Stat.mystery));
    if (_tutStep != null) {
      _data.finishTutorial();
      _tutStep = null;
    }

    // 마지막 보물이 진열대에 들어갈 때까지 기다림
    var wait = const Duration(milliseconds: 650);
    if (_flyStart.isNotEmpty) {
      final lastLand = _flyStart.values.reduce((a, b) => a > b ? a : b) + _flyDuration * _landAt;
      final left = lastLand - _fxClock.value + const Duration(milliseconds: 500);
      if (left > wait) wait = left;
    }
    await Future<void>.delayed(wait);
    if (!mounted) return;
    if (_goalOn) {
      await _launchGoal();
      if (!mounted) return;
    }
    SoundManager.play(Sfx.win);
    SoundManager.haptic(HapticKind.heavy);
    // 화면 전체 꽃가루
    final size = _boardSize(_bottles.length);
    final now = _fxClock.value;
    final r = math.Random(cleared);
    for (int k = 0; k < 6; k++) {
      _bursts.add(ParticleBurst.around(
        Offset(size.width * (0.1 + 0.8 * r.nextDouble()), size.height * (0.15 + 0.4 * r.nextDouble())),
        waterColor(r.nextInt(BottleModel.colorPalette.length)),
        now + Duration(milliseconds: k * 140),
        count: 34,
        speed: 300,
        life: const Duration(milliseconds: 1500),
        seed: cleared * 7 + k,
      ));
    }
    _startFx();
    Future<void>.delayed(const Duration(milliseconds: 700), () => SoundManager.play(Sfx.coin));

    final tripled = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 420),
      pageBuilder: (_, __, ___) => _ClearDialog(
          level: cleared,
          title: _daily ? '오늘의 도전 성공!' : (wasBoss ? '보스 격파!' : null),
          extra: wasBoss ? '보스 「${regionForLevel(cleared).bossName}」 격파 · 힌트 +${GameData.bossHints}' : null,
          reward: reward,
          moves: _moves,
          stars: _itemsUsed == 0 ? 3 : (_itemsUsed <= 2 ? 2 : 1),
          canTriple: reward > 0,
          nextLabel: _daily ? '로비로' : null,
          treasures: collected,
          gem: _gotGem),
      transitionBuilder: (_, anim, __, child) => ScaleTransition(
        scale: CurvedAnimation(parent: anim, curve: Curves.elasticOut),
        child: FadeTransition(opacity: anim, child: child),
      ),
    );
    if (!mounted) return;
    if (tripled == true && reward > 0) {
      _data.addCoins(reward * 2);
      SoundManager.play(Sfx.coin);
    }

    _announceMissions(missionsDone);
    // 알림이 처음 쓸모 있어지는 때: 오늘의 도전 성공, 또는 레벨 3 클리어부터
    if (_daily || cleared >= 3) {
      await NotificationService.askOnce(context,
          reason: _daily ? '내일 새 도전이 열리면 알려 드릴게요.' : '오늘의 도전과 무료 룰렛을 놓치지 않게 알려 드릴게요.');
      if (!mounted) return;
    }

    if (_daily) {
      Navigator.of(context).maybePop();
      return;
    }

    void next() {
      if (mounted) _startLevel(cleared + 1);
    }

    if (widget.adsEnabled && cleared % 3 == 0) {
      AdHelper.showInterstitial(onClosed: next);
    } else {
      next();
    }
  }

  // ───────────────────────── 아이템 ─────────────────────────

  void _undo() {
    if (_busy) return;
    _clearHint();
    if (_history.isEmpty) {
      SoundManager.play(Sfx.error);
      SoundManager.haptic(HapticKind.heavy);
      _toast('되돌릴 이동이 없어요.');
      return;
    }
    // 11차: 되돌리기를 다 쓰면 상점에서 산 쿠폰을 먼저 씀
    final coupon = _undoLeft <= 0 && _data.useUndoCoupon();
    if (_undoLeft <= 0 && !coupon) {
      AdHelper.showRewarded(context, onRewardEarned: () {
        if (!mounted) return;
        setState(() => _undoLeft = _undoPerLevel);
        SoundManager.play(Sfx.unlock);
        _toast('되돌리기 $_undoPerLevel회 충전!');
      });
      return;
    }
    SoundManager.play(Sfx.undo);
    SoundManager.haptic(HapticKind.light);
    setState(() {
      _itemsUsed++;
      _bottles = _history.removeLast();
      if (!coupon) _undoLeft--;
      _moves = math.max(0, _moves - 1);
      _selected = null;
      _corkStart.removeWhere((i, _) => i >= _bottles.length || !_bottles[i].isCompleted);
      _unblocked.clear();
      // 되돌려서 다시 미완성이 된 병은 보물에서 빠지고 제자리로 돌아옴
      final gone = [
        for (final i in _flyStart.keys)
          if (i >= _bottles.length || !_bottles[i].isCompleted) i
      ];
      for (final i in gone) {
        _flyStart.remove(i);
        _launched.remove(i);
        _landedAt.remove(i);
        _trophyOrder.remove(i);
      }
    });
  }

  void _addBottle() {
    if (_busy) return;
    _clearHint();
    if (_extraAdded >= _maxExtraBottles) {
      SoundManager.play(Sfx.error);
      _toast('빈 병은 한 판에 $_maxExtraBottles개까지 추가할 수 있어요.');
      return;
    }
    // 11차: 상점에서 산 빈 병 쿠폰이 있으면 광고 없이 바로
    if (_data.useBottleCoupon()) {
      _placeExtraBottle(coupon: true);
      return;
    }
    AdHelper.showRewarded(context, onRewardEarned: () {
      if (!mounted) return;
      _placeExtraBottle();
    });
  }

  void _placeExtraBottle({bool coupon = false}) {
    setState(() {
      _itemsUsed++;
      _extraAdded++;
      _bottles.add(BottleModel(layers: []));
      for (final snap in _history) {
        snap.add(BottleModel(layers: []));
      }
      _bottleKeys.add(GlobalKey());
      _selected = null;
    });
    SoundManager.play(Sfx.unlock);
    _toast(coupon ? '쿠폰으로 빈 병이 하나 생겼어요! (남은 쿠폰 ${_data.bottleCoupons}장)' : '빈 병이 하나 생겼어요!');
  }

  void _restart() {
    if (_busy) return;
    SoundManager.haptic(HapticKind.medium);
    setState(_resetBoard);
  }

  /// 힌트: 판마다 1번 무료, 그다음은 룰렛에서 받은 힌트 쿠폰, 없으면 보상형 광고
  void _askHint() {
    if (_busy) return;
    if (_hintsFree > 0) {
      _hintsFree--;
      _showHint();
    } else if (_data.useHintToken()) {
      _showHint();
    } else {
      AdHelper.showRewarded(context, onRewardEarned: () {
        if (mounted) _showHint();
      });
    }
  }

  Future<void> _showHint() async {
    setState(() {
      _thinking = true;
      _selected = null;
    });
    final input = SolveInput.of(_bottles);
    List<int> path;
    try {
      path = await compute(HintSolver.solveInput, input);
    } catch (_) {
      path = HintSolver.solveInput(input);
    }
    if (!mounted) return;
    setState(() => _thinking = false);
    if (path.length < 2) {
      _showStuck(noMoves: false);
      return;
    }
    SoundManager.play(Sfx.hint);
    SoundManager.haptic(HapticKind.light);
    setState(() {
      _itemsUsed++;
      _hintUsed = true;
      _hint = (path[0], path[1]);
    });
    _hintPulse.repeat(reverse: true);
  }

  void _clearHint() {
    if (_hint == null) return;
    if (!_tutGuiding) _hintPulse.stop();
    setState(() => _hint = null);
  }

  /// 더 이상 풀 수 없을 때 안내
  Future<void> _showStuck({required bool noMoves}) async {
    SoundManager.play(Sfx.error);
    SoundManager.haptic(HapticKind.heavy);
    final choice = await showDialog<String>(
      context: context,
      barrierColor: Colors.black54,
      builder: (context) => Center(
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: GlassPanel(
              color: _data.theme.panel,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.sentiment_dissatisfied_rounded, color: Color(0xFFFFD54F), size: 48),
                  const SizedBox(height: 6),
                  Text(noMoves ? '더 이상 옮길 수 없어요' : '이대로는 풀 수 없어요',
                      style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 6),
                  const Text('되돌리기, 빈 병 추가, 다시 시작 중에 골라 보세요.',
                      textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 14)),
                  const SizedBox(height: 18),
                  for (final (id, label, color, icon) in [
                    ('undo', '되돌리기', const Color(0xFF2563EB), Icons.undo_rounded),
                    ('bottle', '빈 병 +1 (광고)', const Color(0xFF0D9488), Icons.add_rounded),
                    ('restart', '다시 시작', const Color(0xFF9333EA), Icons.refresh_rounded),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Button3D(
                        key: ValueKey('stuck_$id'),
                        onTap: () => Navigator.of(context).pop(id),
                        color: color,
                        shadowColor: Color.lerp(color, Colors.black, 0.4)!,
                        height: 48,
                        width: double.infinity,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(icon, color: Colors.white),
                            const SizedBox(width: 6),
                            Text(label,
                                style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (!mounted) return;
    switch (choice) {
      case 'undo':
        _undo();
      case 'bottle':
        _addBottle();
      case 'restart':
        _restart();
    }
  }

  /// 오늘의 도전: 이동 횟수를 다 썼을 때
  Future<void> _showOutOfMoves() async {
    SoundManager.play(Sfx.error);
    SoundManager.haptic(HapticKind.heavy);
    final retry = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black54,
      builder: (context) => Center(
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: GlassPanel(
              color: _data.theme.panel,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.timer_off_rounded, color: Color(0xFFFFD54F), size: 48),
                  const SizedBox(height: 6),
                  const Text('이동 횟수를 다 썼어요',
                      style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 6),
                  Text(
                      _boss
                          ? '$_moveLimit번 안에 모두 채우면 보스 보상 ${GameData.bossCoins}코인과 힌트 ${GameData.bossHints}개!'
                          : '$_moveLimit번 안에 모두 채우면 ${GameData.challengeReward}코인!',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70, fontSize: 14)),
                  const SizedBox(height: 18),
                  Button3D(
                    key: const ValueKey('daily_retry'),
                    onTap: () => Navigator.of(context).pop(true),
                    color: const Color(0xFF9333EA),
                    shadowColor: const Color(0xFF6B21A8),
                    height: 48,
                    width: double.infinity,
                    child: const Text('다시 도전',
                        style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(height: 10),
                  Button3D(
                    key: const ValueKey('daily_quit'),
                    onTap: () => Navigator.of(context).pop(false),
                    color: const Color(0xFF475569),
                    shadowColor: const Color(0xFF1E293B),
                    height: 48,
                    width: double.infinity,
                    child: const Text('로비로',
                        style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (retry == true) {
      setState(_resetBoard);
    } else {
      Navigator.of(context).maybePop();
    }
  }

  /// 안내 문구. 병을 가리거나 터치를 막지 않도록 보드 위쪽에 잠깐 띄움
  /// (예전 SnackBar 는 두 줄 판의 아랫줄 병을 덮어 탭이 먹히지 않았음)
  String? _toastText;
  Timer? _toastTimer;
  Timer? _missionTimer;

  void _toast(String text) {
    _toastTimer?.cancel();
    setState(() => _toastText = text);
    _toastTimer = Timer(const Duration(milliseconds: 2000), () {
      if (mounted) setState(() => _toastText = null);
    });
  }

  Widget _toastView() {
    final text = _toastText;
    return Positioned(
      left: 24,
      right: 24,
      top: 0,
      child: IgnorePointer(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (child, anim) => FadeTransition(
            opacity: anim,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, -0.4), end: Offset.zero).animate(anim),
              child: child,
            ),
          ),
          child: text == null
              ? const SizedBox.shrink()
              : Center(
                  key: ValueKey(text),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xEE1E293B),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white24),
                      boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 12)],
                    ),
                    child: Text(text,
                        key: const ValueKey('game_toast'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
                  ),
                ),
        ),
      ),
    );
  }

  // ───────────────────────── 화면 ─────────────────────────

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _data,
      builder: (context, _) => Scaffold(
        body: _background(
          child: Stack(children: [
            // 어둠 레벨: 화면 전체를 가장자리부터 어둡게
            if (_spec.dark && !_loading)
              const Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment(0, 0.1),
                        radius: 0.95,
                        colors: [Color(0x40000000), Color(0x99000000), Color(0xE005030F)],
                        stops: [0.15, 0.6, 1],
                      ),
                    ),
                  ),
                ),
              ),
            SafeArea(
              child: Column(
                children: [
                  _hud(),
                  Expanded(
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: _loading
                              ? const Center(child: CircularProgressIndicator(color: Colors.white))
                              : Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 8),
                                  child: LayoutBuilder(builder: (context, c) {
                                    _side = _pickSide(c.biggest);
                                    return Center(child: FittedBox(child: _board()));
                                  }),
                                ),
                        ),
                        _toastView(),
                      ],
                    ),
                  ),
                  _itemBar(),
                  const SizedBox(height: 8),
                  if (widget.adsEnabled)
                    SizedBox(
                      height: 50,
                      child: _bannerLoaded && _banner != null ? AdWidget(ad: _banner!) : null,
                    ),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }

  /// 일반 레벨은 월드 맵 지역 배경(설정에서 끌 수 있음), 오늘의 도전은 고른 테마
  Widget _background({required Widget child}) {
    if (!_daily && !_ta && _data.mapBackground) {
      return RegionBackground(region: regionForLevel(_level), child: child);
    }
    return ThemeBackground(theme: _data.theme, child: child);
  }

  Widget _hud() {
    final special = GameData.isSpecialLevel(_level);
    final boss = _boss;
    final accent = boss ? const Color(0xFFFF6B6B) : const Color(0xFFFFD54F);
    final region = regionForLevel(_level);
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: _glassDeco(radius: 24),
            child: Row(
              children: [
                RoundIconButton(
                  icon: Icons.home_rounded,
                  tooltip: '로비로',
                  onTap: _pours.isNotEmpty ? null : () => Navigator.of(context).maybePop(),
                ),
                const Spacer(),
                Flexible(flex: 3, child: FittedBox(fit: BoxFit.scaleDown, child: CoinPill(coins: _data.coins))),
                const SizedBox(width: 8),
                RoundIconButton(
                  key: const ValueKey('sound_toggle'),
                  icon: _data.soundOn ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                  tooltip: '소리 켜기/끄기',
                  onTap: () {
                    _data.setSound(!_data.soundOn);
                    SoundManager.haptic(HapticKind.select);
                    if (_data.soundOn) SoundManager.play(Sfx.tap);
                  },
                ),
                const SizedBox(width: 8),
                RoundIconButton(
                  key: const ValueKey('game_settings'),
                  icon: Icons.settings_rounded,
                  tooltip: '설정',
                  onTap: () => showSettingsSheet(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          // 가운데 레벨 제목과 이동 정보 (13차: 한 줄로 모아 판 자리를 넓힘, 좁으면 두 줄)
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 2,
            children: [
              ShaderMask(
                shaderCallback: (r) => const LinearGradient(
                  colors: [Color(0xFFE0E7FF), Color(0xFFA5B4FC), Color(0xFFF0ABFC)],
                ).createShader(r),
                child: Text(_ta ? '타임어택' : (_daily ? '오늘의 도전' : (_boss ? 'BOSS $_level' : 'LEVEL $_level')),
                    key: const ValueKey('game_level'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 25,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2.5,
                      shadows: [Shadow(color: Color(0xCC6366F1), blurRadius: 18)],
                    )),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                decoration: BoxDecoration(
                  color: (special || boss) ? accent.withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: (special || boss) ? accent.withValues(alpha: 0.6) : Colors.white24),
                ),
                child: Text(
                    key: const ValueKey('move_info'),
                    _ta
                        ? '⏱ ${_taClock()} · $_taStage판 클리어 · 최고 ${_data.timeAttackBest}판'
                        : _daily
                            ? '남은 이동 $_movesLeft / $_moveLimit'
                            : boss
                                ? '👑 ${region.bossName} · 남은 이동 $_movesLeft / $_moveLimit'
                                : special
                                    ? '★ 스페셜 스테이지 · 이동 $_moves'
                                    : _mystery
                                        ? '❓ 물음표 레벨 · 이동 $_moves'
                                        : _kind == LevelKind.ice
                                            ? '❄ 얼음 병 레벨 · 이동 $_moves'
                                            : _kind == LevelKind.lock
                                                ? '🔒 자물쇠 병 레벨 · 이동 $_moves'
                                                : '${region.label} · 이동 $_moves',
                    style: TextStyle(
                        color: _ta && _taLeftMs < 10000
                            ? const Color(0xFFFF6B6B)
                            : (special || boss)
                                ? accent
                                : Colors.white70,
                        fontSize: _ta ? 15 : 13,
                        fontWeight: _ta ? FontWeight.w900 : FontWeight.w700)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 반투명 유리 패널 장식 (상단 바, 하단 아이템 바)
  static BoxDecoration _glassDeco({double radius = 26}) => BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white.withValues(alpha: 0.13), Colors.white.withValues(alpha: 0.04)],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        boxShadow: [
          BoxShadow(color: const Color(0xFF000000).withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 8)),
          BoxShadow(color: const Color(0xFF6366F1).withValues(alpha: 0.12), blurRadius: 24, spreadRadius: -4),
        ],
      );

  Widget _itemBar() {
    final undoCoupon = _undoLeft <= 0 && _data.undoCoupons > 0;
    final noUndo = _undoLeft <= 0 && !undoCoupon;
    final bottleCoupon = _data.bottleCoupons > 0;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      padding: const EdgeInsets.fromLTRB(6, 10, 6, 6),
      decoration: _glassDeco(radius: 28),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          RoundIconButton(
            key: const ValueKey('undo_button'),
            icon: noUndo ? Icons.smart_display_rounded : Icons.undo_rounded,
            label: noUndo ? '광고로 충전' : (undoCoupon ? '쿠폰 되돌리기' : '되돌리기'),
            badge: noUndo ? 'AD' : (undoCoupon ? '${_data.undoCoupons}장' : '$_undoLeft'),
            color: const Color(0xFF2563EB),
            onTap: _undo,
          ),
          RoundIconButton(
            key: const ValueKey('hint_button'),
            icon: Icons.lightbulb_rounded,
            label: '힌트',
            badge: _hintsFree > 0 ? '$_hintsFree' : (_data.hintTokens > 0 ? '${_data.hintTokens}' : 'AD'),
            color: const Color(0xFFCA8A04),
            onTap: _askHint,
          ),
          RoundIconButton(
            key: const ValueKey('add_bottle_button'),
            icon: Icons.add_rounded,
            label: '빈 병 +1',
            badge: _extraAdded >= _maxExtraBottles ? null : (bottleCoupon ? '${_data.bottleCoupons}장' : 'AD'),
            color: const Color(0xFF0D9488),
            onTap: _addBottle,
          ),
          RoundIconButton(
            key: const ValueKey('restart_button'),
            icon: Icons.refresh_rounded,
            label: '다시 시작',
            color: const Color(0xFF9333EA),
            onTap: _restart,
          ),
        ],
      ),
    );
  }

  Widget _board() {
    final n = _bottles.length;
    final size = _boardSize(n);
    return AbsorbPointer(
      absorbing: _tapLocked,
      child: AnimatedBuilder(
        animation: Listenable.merge([_pourTick, _fxClock, _hintPulse]),
        builder: (context, _) {
          final pours = List<_Pour>.of(_pours);
          final hint = _hint;
          return SizedBox(
            key: _boardKey,
            width: size.width,
            height: size.height,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // 병들 뒤 은은한 스포트라이트
                Positioned(
                  left: -40,
                  right: -40,
                  top: _topMargin - 40,
                  bottom: -30,
                  child: const IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          radius: 0.75,
                          colors: [Color(0x336366F1), Color(0x118B5CF6), Color(0x00000000)],
                          stops: [0, 0.55, 1],
                        ),
                      ),
                    ),
                  ),
                ),
                // 위쪽 보물 진열대 (목표 병 레벨은 가운데 큰 병)
                if (!_goalOn) _treasureShelf(size.width) else _goalVessel(),
                // 줄마다 유리 선반 (자유 배치는 병마다 작은 받침)
                if (!_spec.scatter)
                  for (int row = 0; row < _rowCount(n); row++) _shelf(row, n)
                else
                  for (int i = 0; i < n; i++) _stand(i, n),
                for (int i = 0; i < n; i++) _bottleSlot(i, pours),
                if (_gemOutAt != null) _gemOverlay(),
                // 파이프
                if (_bottles.any((b) => b.pipeNext >= 0))
                  Positioned.fill(
                    child: IgnorePointer(
                        child: CustomPaint(
                            painter: PipePainter(_pipes(pours), pours.isEmpty ? 0 : _pourClock(pours.first)))),
                  ),
                // 힌트: 부을 병 위로 화살표
                if (hint != null && hint.$2 < n)
                  Positioned(
                    left: _layoutSlot(hint.$2, n).dx + BottleGeom.width / 2 - 22,
                    top: _layoutSlot(hint.$2, n).dy - 66 - 10 * _hintPulse.value,
                    child: const IgnorePointer(
                      child: Icon(Icons.arrow_downward_rounded,
                          key: ValueKey('hint_arrow'),
                          size: 44,
                          color: Color(0xFFFFD54F),
                          shadows: [Shadow(color: Color(0xAA000000), blurRadius: 8)]),
                    ),
                  ),
                // 1레벨 튜토리얼: 손가락과 말풍선
                if (_tutStep != null) ..._tutorialOverlay(n, size),
                // 날아다니는 병 + 물줄기 (13차: 여러 병이 함께 부을 수 있음)
                for (int k = 0; k < pours.length; k++)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Builder(builder: (context) {
                        final p = pours[k];
                        final progress = _pourProgress(p);
                        final (pos, angle) = _floatingPose(p);
                        final v = p.ctrl.value;
                        final pouring = v > p.moveEnd && v < p.pourEnd;
                        final targetUnits = p.targetStartUnits + p.addedTo(p.to, progress);
                        return CustomPaint(
                          key: k == 0 ? const ValueKey('pour_overlay') : ValueKey('pour_overlay_${p.from}'),
                          painter: PourPainter(
                            skin: p.srcSkin,
                            topLeft: pos,
                            angle: angle,
                            segments: segmentsFor(_bottles[p.from], removeTop: p.amount * progress),
                            streamOn: pouring,
                            streamFrom: BottleRenderer.lipWorld(p.srcSkin, pos, angle),
                            streamToX: p.targetTopLeft.dx + BottleGeom.width / 2,
                            streamToY: p.flow.isNotEmpty && p.flow.first.$1 == p.to
                                ? p.targetTopLeft.dy + BottleRenderer.surfaceY(p.dstSkin, targetUnits)
                                : p.targetTopLeft.dy - 8,
                            streamColor: p.color,
                            progress: _pourT(p),
                            flow: _pourFlow(p),
                            phase: _pourClock(p),
                            dustTier: p.srcSkin.tier,
                            trail: _data.trail,
                          ),
                        );
                      }),
                    ),
                  ),
                // 보물로 변하며 날아오르는 병
                if (_flyStart.isNotEmpty)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(painter: _FlightPainter(_flights())),
                    ),
                  ),
                // 칭찬·콤보·보물 이름
                for (final t in _texts) _floatText(t),
                // 반짝이 파티클
                if (_bursts.isNotEmpty)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(painter: ParticlePainter(List.of(_bursts), _fxClock.value)),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  List<Widget> _tutorialOverlay(int n, Size size) {
    final step = _tutStep!;
    final guiding = _tutGuiding;
    final text = !guiding
        ? '같은 색 4칸을 모으면 병이 완성돼요! 모든 병을 한 색으로 채워 보세요'
        : step.isEven
            ? '손가락이 가리키는 병을 눌러서 골라 보세요'
            : '같은 색 위나 빈 병에 부어요. 여기를 눌러요!';
    final widgets = <Widget>[
      Positioned(
        left: 0,
        right: 0,
        top: _shelfTop + _shelfH + 6,
        child: Center(
          child: Container(
            key: const ValueKey('tutorial_bubble'),
            constraints: BoxConstraints(maxWidth: math.max(240, size.width - 20)),
            padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
            decoration: BoxDecoration(
              color: const Color(0xF2FFFFFF),
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 10, offset: Offset(0, 4))],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lightbulb_rounded, color: Color(0xFFF59E0B), size: 20),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(text,
                      style: const TextStyle(color: Color(0xFF1E293B), fontSize: 13, fontWeight: FontWeight.w800)),
                ),
                TextButton(
                  key: const ValueKey('tutorial_skip'),
                  onPressed: _skipTutorial,
                  style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8), minimumSize: const Size(40, 30)),
                  child: Text(guiding ? '건너뛰기' : '알겠어요',
                      style: const TextStyle(color: Color(0xFF6366F1), fontSize: 12, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
        ),
      ),
    ];
    if (guiding && _pours.isEmpty) {
      final target = _tutPath[step];
      final slot = _layoutSlot(target, n);
      final lift = _selected == target ? _lift : 0.0;
      final bob = 12 * _hintPulse.value;
      widgets.add(Positioned(
        left: slot.dx + BottleGeom.width / 2 - 10,
        top: slot.dy + BottleGeom.height * 0.42 - lift + bob,
        child: IgnorePointer(
          child: Transform.rotate(
            angle: -0.35,
            child: const Icon(Icons.touch_app_rounded,
                key: ValueKey('tutorial_finger'),
                size: 54,
                color: Colors.white,
                shadows: [
                  Shadow(color: Color(0xCC000000), blurRadius: 10),
                  Shadow(color: Color(0x996366F1), blurRadius: 20)
                ]),
          ),
        ),
      ));
    }
    return widgets;
  }

  /// 병 덮개 그림: 지금 있는 장애물 + 막 풀리며 사라지는 장애물
  List<Widget> _obstacleLayers(int i, BottleModel b) {
    final out = <Widget>[];
    final skin = _skinOf(i);
    final shimmer = (_hintPulse.value + i * 0.2) % 1.0;
    final clock = _fxClock.value.inMilliseconds / 1000;
    Widget layer(Key key, CustomPainter painter) =>
        Positioned.fill(child: IgnorePointer(child: CustomPaint(key: key, painter: painter)));
    void add(_Obs o, double fade, String tag) {
      if (o.frozen > 0 || (o.lock >= 0 && !o.curtain)) {
        out.add(layer(
            ValueKey('${o.frozen > 0 ? 'ice' : 'lock'}${tag}_$i'),
            ObstaclePainter(
                skin: skin, frozen: o.frozen, lockColor: o.curtain ? -1 : o.lock, fade: fade, shimmer: shimmer)));
      }
      final look = GadgetLook(curtainColor: o.curtain ? o.lock : -1, rock: o.rock, chain: o.chain);
      if (!look.isEmpty) {
        out.add(layer(ValueKey('gadget${tag}_$i'), GadgetPainter(skin: skin, look: look, fade: fade, clock: clock)));
      }
    }

    // 늘 붙어 있는 표시: 색 전용, 파이프 뚜껑, 깔때기
    final fixed = GadgetLook(only: b.onlyColor, capped: b.capped, funnel: b.isFunnel);
    if (!fixed.isEmpty) {
      out.add(layer(ValueKey('fixed_$i'), GadgetPainter(skin: skin, look: fixed, clock: clock)));
    }
    add(_Obs.of(b), 0, '');
    final u = _unblocked[i];
    if (u != null) {
      final t = (_fxClock.value - u.$1).inMicroseconds / _unblockDuration.inMicroseconds;
      if (t < 1) add(u.$2, t.clamp(0.0, 1.0), '_gone');
    }
    return out;
  }

  /// 파이프 그림 정보: 깔때기 병에서 다음 병으로, 물이 흐르는 중이면 흐른 정도
  List<(Offset, Offset, double, int)> _pipes(List<_Pour> pours) {
    final out = <(Offset, Offset, double, int)>[];
    final n = _bottles.length;
    for (int i = 0; i < n; i++) {
      final next = _bottles[i].pipeNext;
      if (next < 0 || next >= n) continue;
      final a = _layoutSlot(i, n) + Offset(BottleGeom.width / 2 + 10, _bottles[i].isFunnel ? -24 : -12);
      final b = _layoutSlot(next, n) + const Offset(BottleGeom.width / 2, -12);
      var flow = 0.0;
      var color = 0;
      for (final p in pours) {
        final progress = _pourProgress(p);
        // 이 파이프 뒤쪽 병들이 받는 동안 물이 흐름
        final chain = BottleModel.receivers(_bottles, p.to);
        final ia = chain.indexOf(i), ib = chain.indexOf(next);
        if (ia >= 0 && ib == ia + 1) {
          final behind = chain.sublist(ib);
          final got = behind.fold<double>(0, (s, k) => s + p.addedTo(k, progress));
          final want = p.flow.where((e) => behind.contains(e.$1)).fold<int>(0, (s, e) => s + e.$2);
          if (want > 0 && got > 0) {
            final f = progress >= 0.999 ? 0.0 : math.min(1.0, got / 0.35);
            if (f >= flow) {
              flow = f;
              color = p.color;
            }
          }
        }
      }
      out.add((a, b, flow, color));
    }
    return out;
  }

  /// 자유 배치: 병마다 작은 빛 받침
  Widget _stand(int i, int n) {
    final pos = _layoutSlot(i, n);
    return Positioned(
      left: pos.dx - 8,
      top: pos.dy + BottleGeom.height - 8,
      width: BottleGeom.width + 16,
      height: 26,
      child: IgnorePointer(
        child: CustomPaint(painter: _StandPainter()),
      ),
    );
  }

  /// 10차: 꽉 찬 큰 병이 부르르 떨며 빛나다가 '팡' 폭죽처럼 터지며 하늘로 날아감
  Future<void> _launchGoal() async {
    final center = _goalTopLeft + Offset(GoalVesselPainter.size.width / 2, GoalVesselPainter.size.height * 0.58);
    final colors = [
      for (final i in _trophyOrder)
        if (i < _bottles.length && _bottles[i].isCompleted) _bottles[i].layers.first
    ];
    if (colors.isEmpty) colors.add(3);
    setState(() => _goalLaunch = _fxClock.value);
    _startFx();
    SoundManager.play(Sfx.sparkle);
    SoundManager.haptic(HapticKind.medium);
    await Future<void>.delayed(const Duration(milliseconds: _goalChargeMs));
    if (!mounted) return;
    // 팡! 병 자리에서 크게 터짐
    final now = _fxClock.value;
    setState(() => _gemOutAt = now); // 12차: 병 속 보석이 튀어나옴
    SoundManager.play(Sfx.jackpot);
    SoundManager.haptic(HapticKind.heavy);
    Future<void>.delayed(const Duration(milliseconds: 120), () => SoundManager.play(Sfx.whoosh));
    for (int k = 0; k < 6; k++) {
      _bursts.add(ParticleBurst.around(
        center + Offset.fromDirection(k * math.pi / 3, k == 0 ? 0 : 26),
        waterColor(colors[k % colors.length]),
        now + Duration(milliseconds: k * 50),
        count: 42,
        speed: 380,
        life: const Duration(milliseconds: 1300),
        seed: _level * 31 + k,
      ));
    }
    // 날아간 병이 하늘 높이에서 폭죽으로 한 번 더 터짐
    final skyY = math.max(60.0, center.dy - 320);
    for (int k = 0; k < 3; k++) {
      _bursts.add(ParticleBurst.around(
        Offset(center.dx + (k - 1) * 120, skyY + (k == 1 ? -30 : 20)),
        waterColor(colors[(k + 1) % colors.length]),
        now + Duration(milliseconds: 560 + k * 200),
        count: 48,
        speed: 320,
        life: const Duration(milliseconds: 1400),
        seed: _level * 37 + k,
      ));
      Future<void>.delayed(Duration(milliseconds: 560 + k * 200), () {
        if (mounted) SoundManager.play(k.isEven ? Sfx.sparkle : Sfx.combo);
      });
    }
    _startFx();
    await Future<void>.delayed(const Duration(milliseconds: 1250));
    if (!mounted) return;
    // 보석을 누르면 바로 꺼냄. 누르지 않으면 잠시 뒤 저절로 꺼냄
    final wait = _gemWait = Completer<void>();
    if (_gemTakeAt == null) {
      await Future.any([wait.future, Future<void>.delayed(const Duration(milliseconds: 1700))]);
    }
    if (!mounted) return;
    _takeGem();
    await Future<void>.delayed(const Duration(milliseconds: 520));
  }

  Offset get _gemHome => _goalTopLeft + Offset(GoalVesselPainter.size.width / 2 + 26, GoalVesselPainter.gemY);
  Offset get _gemHover => _goalTopLeft + Offset(GoalVesselPainter.size.width / 2, 40);

  /// 보석을 꺼내 보석 상자에 넣음 (한 판에 한 번)
  void _takeGem() {
    if (_gemOutAt == null || _gemTakeAt != null) return;
    final now = _fxClock.value;
    final gem = _stageGem;
    final (isNew, rowDone) = _data.collectGem(gem);
    _gotGem = (gem, isNew, rowDone);
    setState(() => _gemTakeAt = now);
    SoundManager.play(Sfx.treasure);
    SoundManager.haptic(HapticKind.medium);
    _bursts.add(ParticleBurst.around(_gemHover, gem.kind.color, now, count: 30, speed: 220, seed: _level * 41));
    _texts.add(_FloatText(
        isNew ? '새 보석! ${gem.name}' : '${gem.name} 획득!', _gemHover.translate(0, 62), now, const Color(0xFFFFE082), 17));
    if (rowDone) {
      _texts.add(_FloatText('${gem.kind.label} 모양 6가지 완성! +${GameData.gemRowBonus}', _gemHover.translate(0, 88),
          now + const Duration(milliseconds: 200), const Color(0xFF86EFAC), 15));
    }
    _startFx();
    final w = _gemWait;
    if (w != null && !w.isCompleted) w.complete();
  }

  /// 병에서 튀어나온 보석: 위로 톡 튀어올라 빙글 돌며 커지고, 누르면 반짝이며 사라짐
  Widget _gemOverlay() {
    final out = _gemOutAt!;
    final now = _fxClock.value;
    final t = (now - out).inMilliseconds.toDouble();
    final gem = _stageGem;
    final p = Curves.easeOutBack.transform((t / _gemPopMs).clamp(0.0, 1.0));
    var pos = Offset.lerp(_gemHome, _gemHover, p)!;
    var scale = 1 + 1.6 * p;
    var opacity = 1.0;
    var angle = (1 - p) * math.pi * 2;
    if (t > _gemPopMs) {
      pos = pos.translate(0, math.sin(t / 260) * 4);
      scale += 0.06 * math.sin(t / 180);
      angle = 0.12 * math.sin(t / 400);
    }
    final take = _gemTakeAt;
    if (take != null) {
      final u = ((now - take).inMilliseconds / 500).clamp(0.0, 1.0);
      final e = Curves.easeInCubic.transform(u);
      pos = pos.translate(0, -300 * e);
      scale *= 1 - 0.55 * e;
      opacity = 1 - u;
      if (u >= 1) return const SizedBox.shrink();
    }
    const base = 44.0;
    final size = base * scale;
    final ready = t > _gemPopMs && take == null;
    return Positioned(
      key: const ValueKey('stage_gem'),
      left: pos.dx - size / 2,
      top: pos.dy - size / 2,
      width: size,
      height: size + (ready ? 30 : 0),
      child: Opacity(
        opacity: opacity,
        child: GestureDetector(
          key: const ValueKey('stage_gem_tap'),
          behavior: HitTestBehavior.opaque,
          onTap: ready ? _takeGem : null,
          child: Column(
            children: [
              Transform.rotate(
                angle: angle,
                child: CustomPaint(
                    size: Size.square(size), painter: GemPainter(gem, t: now.inMilliseconds / 1000, glow: 1)),
              ),
              if (ready)
                const SizedBox(
                  height: 30,
                  child: FittedBox(
                    child: Text('톡! 눌러서 꺼내기',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            shadows: [Shadow(color: Colors.black54, blurRadius: 4)])),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// 가운데 큰 목표 병: 완성된 색이 날아와 모이고 퐁이가 떠오름
  Widget _goalVessel() {
    final now = _fxClock.value;
    final landed = [
      for (final i in _trophyOrder)
        if (_landedAt.containsKey(i) && i < _bottles.length && _bottles[i].isCompleted) i
    ];
    var level = 0.0;
    for (final i in landed) {
      final t = ((now - _landedAt[i]!).inMilliseconds / 700).clamp(0.0, 1.0);
      level += Curves.easeOutCubic.transform(t);
    }
    final pos = _goalTopLeft;
    return Positioned(
      key: const ValueKey('goal_vessel'),
      left: pos.dx,
      top: pos.dy,
      width: GoalVesselPainter.size.width,
      height: GoalVesselPainter.size.height,
      child: IgnorePointer(
        child: _launchTransform(
          now,
          CustomPaint(
            painter: GoalVesselPainter(
              shape: _boss ? 2 : (_level.isEven ? 0 : 1),
              emblem: regionForLevel(_level).index,
              accent: regionForLevel(_level).accent,
              colors: [for (final i in landed) _bottles[i].layers.first],
              slots: math.max(1, _treasureSlots),
              gem: _gemOutAt == null && !_ta ? _stageGem : null,
              level: level / math.max(1, _treasureSlots),
              clock: now.inMilliseconds / 1000,
            ),
          ),
        ),
      ),
    );
  }

  /// 터지기 전엔 부르르 떨며 커지고, 터진 뒤엔 빙글 돌며 위로 날아가 사라짐
  Widget _launchTransform(Duration now, Widget child) {
    final start = _goalLaunch;
    if (start == null) return child;
    final t = (now - start).inMilliseconds.toDouble();
    if (t < _goalChargeMs) {
      final c = t / _goalChargeMs;
      return Transform.translate(
        offset: Offset(math.sin(t * 0.11) * 4 * c, 0),
        child: Transform.scale(scale: 1 + 0.08 * Curves.easeIn.transform(c), child: child),
      );
    }
    final u = ((t - _goalChargeMs) / _goalFlyMs).clamp(0.0, 1.0);
    if (u >= 1) return const SizedBox.shrink();
    final e = Curves.easeInCubic.transform(u);
    return Opacity(
      opacity: (1 - u * u).clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(0, -620 * e),
        child: Transform.rotate(
          angle: 0.35 * e,
          child: Transform.scale(scale: 1.08 - 0.45 * e, child: child),
        ),
      ),
    );
  }

  List<_Flight> _flights() {
    final now = _fxClock.value;
    final out = <_Flight>[];
    for (final e in _flyStart.entries) {
      final i = e.key;
      if (i >= _bottles.length || now < e.value) continue;
      final t = (now - e.value).inMicroseconds / _flyDuration.inMicroseconds;
      if (t >= _landAt) continue;
      out.add(_Flight(
        _skinOf(i),
        _bottles[i].layers.first,
        _slotTopLeft(i) + BottleGeom.center,
        _treasureSlotCenter(_trophyOrder.indexOf(i)),
        t,
      ));
    }
    return out;
  }

  Widget _floatText(_FloatText f) {
    final ms = (_fxClock.value - f.start).inMilliseconds;
    if (ms < 0) return const SizedBox.shrink();
    final t = (ms / 1200).clamp(0.0, 1.0);
    final pop = Curves.elasticOut.transform((ms / 450).clamp(0.0, 1.0));
    final fade = t < 0.65 ? 1.0 : 1 - (t - 0.65) / 0.35;
    return Positioned(
      left: f.pos.dx - 110,
      width: 220,
      top: f.pos.dy - 20 - 34 * Curves.easeOut.transform(t),
      child: IgnorePointer(
        child: Opacity(
          opacity: fade.clamp(0.0, 1.0),
          child: Transform.scale(
            scale: 0.4 + 0.6 * pop,
            child: Text(
              f.text,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: f.color,
                fontSize: f.size,
                fontWeight: FontWeight.w900,
                letterSpacing: 1,
                shadows: [
                  Shadow(color: const Color(0xFF6366F1).withValues(alpha: 0.9), blurRadius: 14),
                  const Shadow(color: Colors.black87, blurRadius: 4, offset: Offset(0, 2)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 화면 위 보물 진열대: 빈 칸은 흐린 자리, 모은 보물은 반짝이며 쏙 들어감
  Widget _treasureShelf(double boardWidth) {
    final m = _treasureSlots;
    if (m == 0) return const SizedBox.shrink();
    final cell = _treasureCell;
    final shelfW = cell * m + 18;
    final now = _fxClock.value;
    return Positioned(
      key: const ValueKey('treasure_shelf'),
      left: boardWidth / 2 - shelfW / 2,
      top: _shelfTop,
      width: shelfW,
      height: _shelfH,
      child: IgnorePointer(
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.white.withValues(alpha: 0.14),
                const Color(0xFF312E81).withValues(alpha: 0.35),
                const Color(0xFF1E1B4B).withValues(alpha: 0.55),
              ],
            ),
            border: Border.all(color: const Color(0xFFFFD54F).withValues(alpha: 0.45), width: 1),
            boxShadow: [
              BoxShadow(color: const Color(0xFF818CF8).withValues(alpha: 0.3), blurRadius: 16),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (int k = 0; k < m; k++)
                SizedBox(
                  width: cell,
                  height: _shelfH,
                  child: Builder(builder: (context) {
                    final idx = k < _trophyOrder.length ? _trophyOrder[k] : null;
                    final landed = idx == null ? null : _landedAt[idx];
                    if (idx == null || landed == null || idx >= _bottles.length) {
                      return Center(
                        child: Container(
                          width: cell * 0.62,
                          height: cell * 0.62,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.black.withValues(alpha: 0.25),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                          ),
                          child: Icon(Icons.auto_awesome_rounded,
                              size: cell * 0.3, color: Colors.white.withValues(alpha: 0.18)),
                        ),
                      );
                    }
                    final dt = (now - landed).inMilliseconds / 520;
                    final scale = 1 + 0.5 * (1 - Curves.elasticOut.transform(dt.clamp(0.0, 1.0)));
                    return Center(
                      child: Transform.scale(
                        scale: scale,
                        child: TreasureIcon(
                          key: ValueKey('treasure_$k'),
                          color: _bottles[idx].layers.first,
                          size: cell * 0.92,
                        ),
                      ),
                    );
                  }),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// 보물이 떠난 자리: 은은한 빛 받침
  Widget _pedestal(int i) {
    final color = _bottles[i].isEmpty ? Colors.white : waterColor(_bottles[i].layers.first);
    final s = _flyStart[i]!;
    final t = ((_fxClock.value - s).inMilliseconds / 900).clamp(0.0, 1.0);
    return IgnorePointer(
      child: CustomPaint(
        key: ValueKey('pedestal_$i'),
        size: BottleGeom.size,
        painter: _PedestalPainter(color, 1 - t * 0.55),
      ),
    );
  }

  /// 병이 놓인 반짝이는 유리 선반
  Widget _shelf(int row, int n) {
    final perRow = _perRow(n);
    final inRow = math.min(perRow, n - row * perRow);
    final first = _layoutSlot(row * perRow, n);
    final width = inRow * _slotW + 4;
    final accent = !_daily && _data.mapBackground ? regionForLevel(_level).accent : _data.theme.accent;
    return Positioned(
      left: first.dx - (_slotW - BottleGeom.width) / 2 - 2,
      top: first.dy + BottleGeom.height - ShelfPainter.topFace + 3,
      width: width,
      height: 40,
      child: IgnorePointer(child: CustomPaint(painter: ShelfPainter(accent: accent))),
    );
  }

  Widget _bottleSlot(int i, List<_Pour> pours) {
    final pos = _layoutSlot(i, _bottles.length);
    final bottle = _bottles[i];
    final isSource = pours.any((q) => q.from == i);
    // 이 병에 붓고 있는 붓기 (13차: 한 병은 한 번에 하나의 붓기에만 쓰임)
    _Pour? p;
    for (final q in pours) {
      if (q.from != i && q.bottles.contains(i)) p = q;
    }
    List<WaterSegment> segments;
    final added = p == null ? 0.0 : p.addedTo(i, _pourProgress(p));
    if (p != null && added > 0) {
      segments = segmentsFor(bottle, addColor: p.color, addUnits: added);
    } else {
      segments = segmentsFor(bottle);
    }
    final hinted = _hint != null && _hint!.$1 == i;
    final selected = _selected == i || hinted;
    final lift = _selected == i ? -_lift : (hinted ? -8 - 8 * _hintPulse.value : 0.0);
    // 레벨 시작 때 병이 차례로 떨어지며 등장
    final delay = i * 55;
    final total = 420 + delay;
    return Positioned(
      left: pos.dx - 12,
      top: pos.dy - 30,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _onBottleTap(i),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 30, 12, 10),
          child: SizedBox(
            key: _bottleKeys[i],
            width: BottleGeom.width,
            height: BottleGeom.height,
            child: isSource
                ? null
                : _launched.contains(i)
                    ? _pedestal(i)
                    : TweenAnimationBuilder<double>(
                        key: ValueKey('enter_${_levelRequest}_$i'),
                        tween: Tween(begin: 0, end: 1),
                        duration: Duration(milliseconds: total),
                        builder: (context, t, child) {
                          final local = Interval(delay / total, 1, curve: Curves.easeOutBack).transform(t);
                          return Opacity(
                            opacity: Interval(delay / total, 1).transform(t),
                            child: Transform.translate(offset: Offset(0, -70 * (1 - local)), child: child),
                          );
                        },
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(end: lift),
                          duration: const Duration(milliseconds: 160),
                          curve: Curves.easeOutBack,
                          builder: (context, dy, child) => Transform.translate(offset: Offset(0, dy), child: child),
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              SkinAura(
                                skin: _skinOf(i),
                                anim: _aura,
                                child: BottleView(
                                  key: ValueKey('bottle_$i'),
                                  skin: _skinOf(i),
                                  segments: segments,
                                  selected: selected,
                                  completed: bottle.isCompleted,
                                  corkT: _corkT(i),
                                  ripple: p != null && added > 0 ? _rippleOf(p) : 0,
                                  ripplePhase: p != null && added > 0 ? _pourClock(p) : 0,
                                  cap: _data.capPick.capFor(_skinOf(i)),
                                ),
                              ),
                              ..._obstacleLayers(i, bottle),
                            ],
                          ),
                        ),
                      ),
          ),
        ),
      ),
    );
  }
}

/// 스테이지 클리어 팝업
class _ClearDialog extends StatelessWidget {
  final int level;
  final int reward;
  final int moves;
  final int stars;
  final List<int> treasures;
  final String? title; // 오늘의 도전 등 다른 제목
  final bool canTriple; // 받은 코인이 있을 때만 3배 버튼
  final String? nextLabel;
  final String? extra; // 보스 보상 같은 추가 안내
  final (StageGem, bool, bool)? gem; // 12차: 이번 판에 꺼낸 보석
  const _ClearDialog(
      {required this.level,
      required this.reward,
      required this.moves,
      required this.stars,
      required this.treasures,
      this.title,
      this.canTriple = true,
      this.nextLabel,
      this.extra,
      this.gem});

  /// 별이 하나씩 튀어나오는 연출
  Widget _star(int index, double size) {
    final on = index < stars;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 500 + index * 220),
      builder: (context, t, _) {
        final start = (index * 220) / (500 + index * 220);
        final v = Interval(start, 1, curve: Curves.elasticOut).transform(t);
        return Transform.scale(
          scale: 0.2 + 0.8 * v,
          child: Icon(
            Icons.star_rounded,
            key: on ? ValueKey('star_on_$index') : null,
            size: size,
            color: on ? const Color(0xFFFFD54F) : Colors.white.withValues(alpha: 0.18),
            shadows: on ? const [Shadow(color: Color(0xCCFFB300), blurRadius: 18)] : null,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = GameData.instance;
    return Center(
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: GlassPanel(
            color: data.theme.panel,
            padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
            // 12차: 보석 줄이 더해져 작은 화면에서 넘치지 않게 스크롤
            child: SingleChildScrollView(
                child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [_star(0, 42), _star(1, 60), _star(2, 42)],
                ),
                const SizedBox(height: 2),
                Text(stars == 3 ? '아이템 없이 완벽하게!' : '아이템 없이 풀면 별 3개',
                    style: const TextStyle(color: Colors.white60, fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                ShaderMask(
                  shaderCallback: (r) =>
                      const LinearGradient(colors: [Color(0xFFFFF59D), Color(0xFFFFB300)]).createShader(r),
                  child: const Text('CLEAR!',
                      style:
                          TextStyle(color: Colors.white, fontSize: 44, fontWeight: FontWeight.w900, letterSpacing: 3)),
                ),
                const SizedBox(height: 4),
                Text(title != null ? '$title · $moves번 이동' : '레벨 $level 완료 · $moves번 이동',
                    style: const TextStyle(color: Colors.white70, fontSize: 15, fontWeight: FontWeight.w600)),
                if (extra != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(extra!,
                        key: const ValueKey('clear_extra'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Color(0xFFFF8A80), fontSize: 14, fontWeight: FontWeight.w800)),
                  ),
                if (gem != null) ...[
                  const SizedBox(height: 12),
                  Row(
                    key: const ValueKey('clear_gem'),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GemIcon(gem: gem!.$1, size: 44, glow: 0.8),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('${gem!.$1.name} 보석을 꺼냈어요',
                                style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900)),
                            Text(
                                gem!.$3
                                    ? '${gem!.$1.kind.label} 6가지 완성! +${GameData.gemRowBonus}코인'
                                    : (gem!.$2 ? '새 보석! 보물 도감에 들어갔어요' : '보물 도감에 하나 더 모였어요'),
                                style: TextStyle(
                                    color: gem!.$2 ? const Color(0xFF86EFAC) : Colors.white60,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
                if (treasures.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('보물 ${treasures.length}개 수집!',
                      style: const TextStyle(color: Color(0xFFFFE082), fontSize: 13, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 2,
                    children: [
                      for (int k = 0; k < treasures.length; k++)
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: 1),
                          duration: Duration(milliseconds: 500 + k * 120),
                          builder: (context, t, child) {
                            final v = Interval((k * 120) / (500 + k * 120), 1, curve: Curves.elasticOut).transform(t);
                            return Transform.scale(scale: v, child: child);
                          },
                          child: TreasureIcon(color: treasures[k], size: 34),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CoinIcon(size: 30),
                      const SizedBox(width: 8),
                      Text('+$reward',
                          style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900)),
                    ],
                  ),
                ),
                if (reward == 0)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text('오늘 보상은 이미 받았어요', style: TextStyle(color: Colors.white60, fontSize: 12)),
                  ),
                const SizedBox(height: 20),
                if (canTriple) ...[
                  Button3D(
                    key: const ValueKey('triple_button'),
                    onTap: () => AdHelper.showRewarded(
                      context,
                      onRewardEarned: () {
                        if (context.mounted) Navigator.of(context).pop(true);
                      },
                    ),
                    color: const Color(0xFFF59E0B),
                    shadowColor: const Color(0xFFB45309),
                    height: 54,
                    width: double.infinity,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.smart_display_rounded, color: Colors.white),
                          const SizedBox(width: 6),
                          Text('광고 보고 코인 3배 (+${reward * 3})',
                              style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Button3D(
                  key: const ValueKey('next_button'),
                  onTap: () => Navigator.of(context).pop(false),
                  color: const Color(0xFF22C55E),
                  shadowColor: const Color(0xFF15803D),
                  height: 54,
                  width: double.infinity,
                  child: Text(nextLabel ?? '다음 레벨',
                      style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900)),
                ),
              ],
            )),
          ),
        ),
      ),
    );
  }
}

/// 완성된 병이 살짝 떠올랐다가 '슝' 하고 진열대로 날아가며 보물로 변하는 그림
class _FlightPainter extends CustomPainter {
  final List<_Flight> flights;
  _FlightPainter(this.flights);

  static const double _landAt = 0.78;

  Offset _bezier(Offset a, Offset b, Offset c, double t) =>
      a * ((1 - t) * (1 - t)) + b * (2 * (1 - t) * t) + c * (t * t);

  @override
  void paint(Canvas canvas, Size size) {
    for (final f in flights) {
      final lifted = f.from.translate(0, -22);
      final ctrl = Offset(f.from.dx + (f.to.dx - f.from.dx) * 0.15, f.to.dy + 20);
      Offset pos;
      double scale, bottleA, gemA, gemSize, angle;
      double u = 0;
      if (f.t < 0.16) {
        // 준비: 반짝이며 살짝 떠오름
        final k = Curves.easeOutBack.transform(f.t / 0.16);
        pos = Offset.lerp(f.from, lifted, k)!;
        scale = 1 + 0.08 * k;
        bottleA = 1;
        gemA = 0;
        gemSize = 0;
        angle = 0.0001;
      } else {
        u = ((f.t - 0.16) / (_landAt - 0.16)).clamp(0.0, 1.0);
        final e = Curves.easeInOutCubic.transform(u);
        pos = _bezier(lifted, ctrl, f.to, e);
        scale = 1.08 + (0.2 - 1.08) * e;
        bottleA = 1 - Curves.easeIn.transform(((u - 0.35) / 0.4).clamp(0.0, 1.0));
        gemA = Curves.easeOut.transform(((u - 0.3) / 0.4).clamp(0.0, 1.0));
        gemSize = 26 + 16 * e;
        angle = 0.35 * math.sin(u * math.pi * 2) * (1 - u) + 0.0001;
        // 꼬리 반짝이
        for (int k = 1; k <= 9; k++) {
          final uk = u - k * 0.035;
          if (uk <= 0) break;
          final q = _bezier(lifted, ctrl, f.to, Curves.easeInOutCubic.transform(uk));
          final fade = 1 - k / 10;
          _twinkle(canvas, q, 5 * fade + 1,
              (k.isEven ? const Color(0xFFFFE082) : waterColor(f.color)).withValues(alpha: 0.85 * fade));
        }
      }
      // 빛 오라
      canvas.drawCircle(
        pos,
        30 * scale + 10,
        Paint()
          ..color = waterColor(f.color).withValues(alpha: 0.45)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
      );
      if (bottleA > 0.01) {
        canvas.saveLayer(
          Rect.fromCenter(center: pos, width: 200, height: 260),
          Paint()..color = Colors.white.withValues(alpha: bottleA),
        );
        canvas.translate(pos.dx, pos.dy);
        canvas.scale(scale);
        canvas.translate(-BottleGeom.center.dx, -BottleGeom.center.dy);
        BottleRenderer.paint(
          canvas,
          skin: f.skin,
          topLeft: Offset.zero,
          segments: segmentsFor(BottleModel(layers: List.filled(BottleModel.maxCapacity, f.color))),
          angle: angle,
          completed: true,
          corkT: 1,
          cap: GameData.instance.capPick.capFor(f.skin),
        );
        canvas.restore();
      }
      if (gemA > 0.01) {
        canvas.saveLayer(
          Rect.fromCenter(center: pos, width: 120, height: 120),
          Paint()..color = Colors.white.withValues(alpha: gemA),
        );
        TreasureArt.paint(canvas, pos, gemSize, f.color, shine: u);
        canvas.restore();
      }
    }
  }

  void _twinkle(Canvas canvas, Offset c, double r, Color color) {
    final p = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _FlightPainter old) => true;
}

/// 보물이 떠난 자리에 남는 은은한 빛 받침
class _PedestalPainter extends CustomPainter {
  final Color color;
  final double glow; // 1 → 0.45 로 잦아듦
  _PedestalPainter(this.color, this.glow);

  @override
  void paint(Canvas canvas, Size size) {
    final base = Offset(size.width / 2, size.height - 4);
    // 위로 솟는 빛기둥
    final beam = Rect.fromLTRB(size.width / 2 - 16, size.height * 0.35, size.width / 2 + 16, size.height - 4);
    canvas.drawRect(
      beam,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [color.withValues(alpha: 0.32 * glow), color.withValues(alpha: 0)],
        ).createShader(beam)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawOval(
      Rect.fromCenter(center: base, width: 50, height: 12),
      Paint()
        ..color = color.withValues(alpha: 0.55 * glow)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.drawOval(
      Rect.fromCenter(center: base, width: 34, height: 7),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Colors.white.withValues(alpha: 0.5 * glow),
    );
    final star = Paint()..color = const Color(0xFFFFE082).withValues(alpha: 0.8 * glow);
    for (final o in const [Offset(-12, -26), Offset(10, -46), Offset(2, -70)]) {
      final c = base + o;
      const r = 3.0;
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy - r)
          ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
          ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
          ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
          ..close(),
        star,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PedestalPainter old) => old.color != color || old.glow != glow;
}

/// 자유 배치 판에서 병마다 놓이는 작은 유리 받침
class _StandPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final shadow = Paint()
      ..color = const Color(0x55000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawOval(Rect.fromLTWH(4, h - 9, w - 8, 9), shadow);
    final top = Rect.fromLTWH(0, 2, w, 11);
    final body = RRect.fromLTRBR(2, 7, w - 2, h - 4, const Radius.circular(6));
    canvas.drawRRect(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x99E0E7FF), Color(0x55818CF8), Color(0x66312E81)],
        ).createShader(body.outerRect),
    );
    canvas.drawOval(
      top,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xCCFFFFFF), Color(0x88C7D2FE), Color(0xAAFFFFFF)],
        ).createShader(top),
    );
    canvas.drawOval(
      top,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xCCFFFFFF),
    );
    canvas.drawRRect(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0x66FFFFFF),
    );
  }

  @override
  bool shouldRepaint(covariant _StandPainter oldDelegate) => false;
}

/// 타임어택 시간 종료 창
class _TimeAttackOverDialog extends StatelessWidget {
  final int boards;
  final int best;
  final bool newBest;
  final int coins;
  final bool canExtend;
  final int extendSec;
  const _TimeAttackOverDialog(
      {required this.boards,
      required this.best,
      required this.newBest,
      required this.coins,
      required this.canExtend,
      required this.extendSec});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: 320,
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF312E81), Color(0xFF1E1B4B)],
            ),
            border: Border.all(color: const Color(0xFFFCA5A5).withValues(alpha: 0.6), width: 1.5),
            boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 30)],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.timer_off_rounded, color: Color(0xFFFF8A80), size: 46),
              const SizedBox(height: 6),
              const Text('시간 끝!',
                  key: ValueKey('ta_over'),
                  style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900)),
              const SizedBox(height: 10),
              Text('$boards판 클리어',
                  key: const ValueKey('ta_boards'),
                  style: const TextStyle(color: Color(0xFFFFD54F), fontSize: 34, fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text(newBest ? '🏆 새 최고 기록!' : '최고 기록 $best판',
                  style: TextStyle(
                      color: newBest ? const Color(0xFFFFD54F) : Colors.white70,
                      fontSize: 15,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CoinIcon(size: 20),
                  const SizedBox(width: 6),
                  Text('+$coins 받았어요',
                      style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
                ],
              ),
              const SizedBox(height: 16),
              if (canExtend) ...[
                Button3D(
                  key: const ValueKey('ta_extend'),
                  onTap: () => Navigator.of(context).pop('extend'),
                  color: const Color(0xFF0EA5E9),
                  shadowColor: const Color(0xFF0369A1),
                  height: 50,
                  width: double.infinity,
                  child: Text('🎬 광고 보고 +$extendSec초',
                      style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)),
                ),
                const SizedBox(height: 10),
              ],
              Button3D(
                key: const ValueKey('ta_retry'),
                onTap: () => Navigator.of(context).pop('retry'),
                color: const Color(0xFF22C55E),
                shadowColor: const Color(0xFF15803D),
                height: 50,
                width: double.infinity,
                child: const Text('다시 도전',
                    style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)),
              ),
              const SizedBox(height: 10),
              TextButton(
                key: const ValueKey('ta_lobby'),
                onPressed: () => Navigator.of(context).pop('lobby'),
                child: const Text('로비로',
                    style: TextStyle(color: Colors.white70, fontSize: 15, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
