import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../models/bottle_model.dart';
import '../models/cosmetics.dart';
import '../models/game_data.dart';
import '../utils/ad_helper.dart';
import '../utils/hint_solver.dart';
import '../utils/level_generator.dart';
import '../utils/sound_manager.dart';
import '../widgets/bottle_painter.dart';
import '../widgets/game_ui.dart';
import '../widgets/theme_background.dart';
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
  });
}

class GameScreen extends StatefulWidget {
  final bool adsEnabled;
  const GameScreen({super.key, this.adsEnabled = true});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with TickerProviderStateMixin {
  // 애니메이션 구간 (0~1)
  static const double _moveEnd = 0.30;
  static const double _pourEnd = 0.78;
  static const double _tiltMax = math.pi / 3; // 60도
  static const double _lift = 22;
  static const int _undoPerLevel = 5;
  static const int _maxExtraBottles = 2;
  static const int _freeHintsPerLevel = 1;

  // 보드 배치 (논리 좌표, FittedBox 로 화면에 맞춤)
  static const double _slotW = 82;
  static const double _slotH = 250;
  static const double _topMargin = 70;

  final GameData _data = GameData.instance;

  int _level = 1;
  List<BottleModel> _bottles = [];
  List<BottleModel> _initial = [];
  final List<List<BottleModel>> _history = [];
  int _undoLeft = _undoPerLevel;
  int _extraAdded = 0;
  int _hintsFree = _freeHintsPerLevel;
  int _moves = 0;
  int? _selected;
  bool _loading = true;
  bool _won = false;
  bool _thinking = false; // 힌트 계산 중
  int _levelRequest = 0;

  // 힌트 표시 (출발 → 도착)
  (int, int)? _hint;
  late final AnimationController _hintPulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  final GlobalKey _boardKey = GlobalKey();
  List<GlobalKey> _bottleKeys = [];

  late final AnimationController _pourCtrl;
  _Pour? _pour;
  bool _pourSoundPlayed = false;

  // 코르크·파티클 효과용 시계
  late final Ticker _fxTicker;
  final ValueNotifier<Duration> _fxClock = ValueNotifier(Duration.zero);
  Duration _fxBase = Duration.zero;
  final Map<int, Duration> _corkStart = {};
  final List<ParticleBurst> _bursts = [];
  static const Duration _corkDuration = Duration(milliseconds: 650);

  BannerAd? _banner;
  bool _bannerLoaded = false;

  bool get _busy => _pour != null || _loading || _won || _thinking;

  /// i 번째 병의 모양 (섞기 설정, 스페셜 스테이지 반영)
  BottleSkin _skinOf(int i) {
    final shapes = _data.shapesForLevel(_level);
    return shapes[(i + _level) % shapes.length];
  }

  @override
  void initState() {
    super.initState();
    _pourCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1450))
      ..addListener(_onPourTick)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) _finishPour();
      });
    _fxTicker = createTicker(_onFxTick);
    if (widget.adsEnabled) {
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
    _startLevel(_data.level);
  }

  @override
  void dispose() {
    _pourCtrl.dispose();
    _hintPulse.dispose();
    _fxTicker.dispose();
    _fxClock.dispose();
    _banner?.dispose();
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
    setState(() {
      _initial = [for (final b in generated) b.clone()];
      _resetBoard();
      _loading = false;
    });
    if (GameData.isSpecialLevel(level)) {
      _toast('★ 스페셜 스테이지! 모든 병 모양이 나와요');
    }
  }

  void _resetBoard() {
    _bottles = [for (final b in _initial) b.clone()];
    _history.clear();
    _undoLeft = _undoPerLevel;
    _extraAdded = 0;
    _hintsFree = _freeHintsPerLevel;
    _moves = 0;
    _selected = null;
    _hint = null;
    _corkStart.clear();
    _levelRequest++; // 병이 다시 떨어지는 등장 애니메이션
    _bottleKeys = List.generate(_bottles.length, (_) => GlobalKey());
  }

  // ───────────────────────── 입력 ─────────────────────────

  void _onBottleTap(int index) {
    if (_busy) return;
    _clearHint();
    final tapped = _bottles[index];
    final sel = _selected;
    if (sel == null) {
      if (tapped.isEmpty || tapped.isCompleted) {
        SoundManager.play(Sfx.error);
        SoundManager.haptic(HapticKind.light);
        return;
      }
      SoundManager.play(Sfx.select);
      SoundManager.haptic(HapticKind.select);
      setState(() => _selected = index);
      return;
    }
    if (sel == index) {
      SoundManager.haptic(HapticKind.select);
      setState(() => _selected = null);
      return;
    }
    if (_bottles[sel].canPourInto(tapped)) {
      _beginPour(sel, index);
      return;
    }
    // 못 붓는 병: 그 병을 새로 고를 수 있으면 선택을 옮김
    SoundManager.play(Sfx.error);
    SoundManager.haptic(HapticKind.heavy);
    if (!tapped.isEmpty && !tapped.isCompleted) {
      setState(() => _selected = index);
    } else {
      setState(() => _selected = null);
    }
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

  /// GlobalKey 가 아직 없을 때를 위한 계산 위치
  static Offset _layoutSlot(int i, int n) {
    final perRow = _perRow(n);
    final row = i ~/ perRow;
    final col = i % perRow;
    final inRow = row == 0 ? math.min(perRow, n) : n - perRow;
    final width = perRow * _slotW;
    final x = (width - inRow * _slotW) / 2 + col * _slotW + (_slotW - BottleGeom.width) / 2;
    return Offset(x, _topMargin + row * _slotH);
  }

  static int _perRow(int n) => n <= 5 ? n : (n + 1) ~/ 2;
  static Size _boardSize(int n) {
    final rows = n <= 5 ? 1 : 2;
    return Size(_perRow(n) * _slotW, _topMargin + rows * _slotH - 40);
  }

  void _beginPour(int from, int to) {
    final src = _bottles[from];
    final dst = _bottles[to];
    final srcSkin = _skinOf(from);
    final amount = math.min(src.topColorCount, dst.emptySpace);
    final home = _slotTopLeft(from);
    final rest = home.translate(0, -_lift);
    final target = _slotTopLeft(to);
    final board = _boardSize(_bottles.length);

    // 대상 쪽으로 기울이되, 병 몸통이 화면 밖으로 너무 나가면 반대로 기울임
    double dir = target.dx >= home.dx ? 1 : -1;
    if (dir > 0 && target.dx < 110) dir = -1;
    if (dir < 0 && target.dx > board.width - 110 - BottleGeom.width) dir = 1;
    final tilt = dir * _tiltMax;
    final mouth = target + Offset(BottleGeom.width / 2 - dir * 4, -6);
    final pourTopLeft = BottleRenderer.topLeftForLip(srcSkin, mouth, tilt);

    _history.add([for (final b in _bottles) b.clone()]);
    _pourSoundPlayed = false;
    setState(() {
      _selected = null;
      _pour = _Pour(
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
      );
    });
    _pourCtrl.forward(from: 0);
  }

  void _onPourTick() {
    if (_pour != null && !_pourSoundPlayed && _pourCtrl.value >= _moveEnd) {
      _pourSoundPlayed = true;
      SoundManager.play(Sfx.pour);
      SoundManager.haptic(HapticKind.light);
    }
  }

  /// 붓기 진행 정도 0..1 (물이 옮겨진 비율)
  double get _pourProgress => ((_pourCtrl.value - _moveEnd) / (_pourEnd - _moveEnd)).clamp(0.0, 1.0);

  /// 현재 프레임의 떠 있는 병 위치와 각도
  (Offset, double) _floatingPose(_Pour p) {
    final v = _pourCtrl.value;
    final skin = p.srcSkin;
    if (v <= _moveEnd) {
      final e = Curves.easeInOutCubic.transform(v / _moveEnd);
      final dist = (p.pourTopLeft - p.restTopLeft).distance;
      final arc = math.sin(math.pi * e) * (46 + dist * 0.14); // 포물선 높이
      final pos = Offset.lerp(p.restTopLeft, p.pourTopLeft, e)!.translate(0, -arc);
      final angle = p.tilt * Curves.easeInQuad.transform(e);
      return (pos, angle);
    }
    if (v <= _pourEnd) {
      // 비워질수록 조금 더 기울임 (60도 → 66도)
      final extra = 1 + 0.1 * _pourProgress;
      final angle = p.tilt * extra;
      final mouth = BottleRenderer.lipWorld(skin, p.pourTopLeft, p.tilt);
      return (BottleRenderer.topLeftForLip(skin, mouth, angle), angle);
    }
    final e = Curves.easeInOutCubic.transform((v - _pourEnd) / (1 - _pourEnd));
    final mouth = BottleRenderer.lipWorld(skin, p.pourTopLeft, p.tilt);
    final start = BottleRenderer.topLeftForLip(skin, mouth, p.tilt * 1.1);
    final arc = math.sin(math.pi * e) * 30;
    final pos = Offset.lerp(start, p.homeTopLeft, e)!.translate(0, -arc);
    return (pos, p.tilt * 1.1 * (1 - e));
  }

  void _finishPour() {
    final p = _pour;
    if (p == null) return;
    final target = _bottles[p.to];
    _bottles[p.from].pourInto(target);
    _moves++;
    setState(() => _pour = null);
    _pourCtrl.reset();

    if (target.isCompleted) {
      SoundManager.play(Sfx.corkPop);
      SoundManager.haptic(HapticKind.medium);
      final now = _fxClock.value;
      _corkStart[p.to] = now;
      final mouth = _slotTopLeft(p.to) + const Offset(BottleGeom.width / 2, 4);
      _bursts.add(ParticleBurst.around(mouth, waterColor(target.topColor!), now + const Duration(milliseconds: 180),
          seed: _moves * 31 + p.to));
      _startFx();
    }
    if (_bottles.every((b) => b.isEmpty || b.isCompleted)) {
      _onWin();
    } else if (!HintSolver.hasAnyMove(_bottles)) {
      Future<void>.delayed(const Duration(milliseconds: 350), () {
        if (mounted && !_busy) _showStuck(noMoves: true);
      });
    }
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
    final corksRunning = _corkStart.values.any((s) => now - s < _corkDuration);
    if (_bursts.isEmpty && !corksRunning) _fxTicker.stop();
  }

  double _corkT(int i) {
    final s = _corkStart[i];
    if (s == null) return 1;
    return ((_fxClock.value - s).inMicroseconds / _corkDuration.inMicroseconds).clamp(0.0, 1.0);
  }

  // ───────────────────────── 승리 ─────────────────────────

  int get _reward => (20 + (_level ~/ 5) * 5) * (GameData.isSpecialLevel(_level) ? 2 : 1);

  Future<void> _onWin() async {
    setState(() => _won = true);
    final cleared = _level;
    final reward = _reward;
    _data.addCoins(reward);
    _data.setLevel(cleared + 1);

    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;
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
      pageBuilder: (_, __, ___) => _ClearDialog(level: cleared, reward: reward, moves: _moves),
      transitionBuilder: (_, anim, __, child) => ScaleTransition(
        scale: CurvedAnimation(parent: anim, curve: Curves.elasticOut),
        child: FadeTransition(opacity: anim, child: child),
      ),
    );
    if (!mounted) return;
    if (tripled == true) {
      _data.addCoins(reward * 2);
      SoundManager.play(Sfx.coin);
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
    if (_undoLeft <= 0) {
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
      _bottles = _history.removeLast();
      _undoLeft--;
      _moves = math.max(0, _moves - 1);
      _selected = null;
      _corkStart.removeWhere((i, _) => i >= _bottles.length || !_bottles[i].isCompleted);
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
    AdHelper.showRewarded(context, onRewardEarned: () {
      if (!mounted) return;
      setState(() {
        _extraAdded++;
        _bottles.add(BottleModel(layers: []));
        for (final snap in _history) {
          snap.add(BottleModel(layers: []));
        }
        _bottleKeys.add(GlobalKey());
        _selected = null;
      });
      SoundManager.play(Sfx.unlock);
      _toast('빈 병이 하나 생겼어요!');
    });
  }

  void _restart() {
    if (_busy) return;
    SoundManager.haptic(HapticKind.medium);
    setState(_resetBoard);
  }

  /// 힌트: 판마다 1번 무료, 그다음은 보상형 광고
  void _askHint() {
    if (_busy) return;
    if (_hintsFree > 0) {
      _hintsFree--;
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
    final state = [for (final b in _bottles) List<int>.from(b.layers)];
    List<int> path;
    try {
      path = await compute(HintSolver.solve, state);
    } catch (_) {
      path = HintSolver.solve(state);
    }
    if (!mounted) return;
    setState(() => _thinking = false);
    if (path.length < 2) {
      _showStuck(noMoves: false);
      return;
    }
    SoundManager.play(Sfx.hint);
    SoundManager.haptic(HapticKind.light);
    setState(() => _hint = (path[0], path[1]));
    _hintPulse.repeat(reverse: true);
  }

  void _clearHint() {
    if (_hint == null) return;
    _hintPulse.stop();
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
                                style:
                                    const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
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

  void _toast(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(text, textAlign: TextAlign.center),
        duration: const Duration(milliseconds: 1600),
        behavior: SnackBarBehavior.floating,
        // 아이템 버튼을 가리지 않도록 보드 아래쪽에 띄움
        margin: const EdgeInsets.fromLTRB(32, 0, 32, 150),
      ));
  }

  // ───────────────────────── 화면 ─────────────────────────

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _data,
      builder: (context, _) => Scaffold(
        body: ThemeBackground(
          theme: _data.theme,
          child: SafeArea(
            child: Column(
              children: [
                _hud(),
                Expanded(
                  child: _loading
                      ? const Center(child: CircularProgressIndicator(color: Colors.white))
                      : Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Center(child: FittedBox(child: _board())),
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
        ),
      ),
    );
  }

  Widget _hud() {
    final special = GameData.isSpecialLevel(_level);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Row(
        children: [
          RoundIconButton(
            icon: Icons.home_rounded,
            tooltip: '로비로',
            onTap: _pour != null ? null : () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                children: [
                  Text('LEVEL $_level',
                      key: const ValueKey('game_level'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                        shadows: [Shadow(color: Color(0x88000000), offset: Offset(0, 2), blurRadius: 4)],
                      )),
                  Text(special ? '★ 스페셜 · 이동 $_moves' : '이동 $_moves',
                      style: TextStyle(
                          color: special ? const Color(0xFFFFD54F) : Colors.white70,
                          fontSize: 13,
                          fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          CoinPill(coins: _data.coins),
          const SizedBox(width: 8),
          RoundIconButton(
            key: const ValueKey('game_settings'),
            icon: Icons.settings_rounded,
            tooltip: '설정',
            onTap: () => showSettingsSheet(context),
          ),
        ],
      ),
    );
  }

  Widget _itemBar() {
    final noUndo = _undoLeft <= 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          RoundIconButton(
            key: const ValueKey('undo_button'),
            icon: noUndo ? Icons.smart_display_rounded : Icons.undo_rounded,
            label: noUndo ? '광고로 충전' : '되돌리기',
            badge: noUndo ? 'AD' : '$_undoLeft',
            color: const Color(0xFF2563EB),
            onTap: _undo,
          ),
          RoundIconButton(
            key: const ValueKey('hint_button'),
            icon: Icons.lightbulb_rounded,
            label: '힌트',
            badge: _hintsFree > 0 ? '$_hintsFree' : 'AD',
            color: const Color(0xFFCA8A04),
            onTap: _askHint,
          ),
          RoundIconButton(
            key: const ValueKey('add_bottle_button'),
            icon: Icons.add_rounded,
            label: '빈 병 +1',
            badge: _extraAdded >= _maxExtraBottles ? null : 'AD',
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
      absorbing: _busy,
      child: AnimatedBuilder(
        animation: Listenable.merge([_pourCtrl, _fxClock, _hintPulse]),
        builder: (context, _) {
          final p = _pour;
          final progress = _pourProgress;
          final hint = _hint;
          return SizedBox(
            key: _boardKey,
            width: size.width,
            height: size.height,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (int i = 0; i < n; i++) _bottleSlot(i, p, progress),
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
                // 날아다니는 병 + 물줄기
                if (p != null)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Builder(builder: (context) {
                        final (pos, angle) = _floatingPose(p);
                        final pouring = _pourCtrl.value > _moveEnd && _pourCtrl.value < _pourEnd + 0.02;
                        final targetUnits = p.targetStartUnits + p.amount * progress;
                        return CustomPaint(
                          key: const ValueKey('pour_overlay'),
                          painter: PourPainter(
                            skin: p.srcSkin,
                            topLeft: pos,
                            angle: angle,
                            segments: segmentsFor(_bottles[p.from], removeTop: p.amount * progress),
                            streamOn: pouring,
                            streamFrom: BottleRenderer.lipWorld(p.srcSkin, pos, angle),
                            streamToX: p.targetTopLeft.dx + BottleGeom.width / 2,
                            streamToY: p.targetTopLeft.dy + BottleRenderer.surfaceY(p.dstSkin, targetUnits),
                            streamColor: p.color,
                            progress: progress,
                          ),
                        );
                      }),
                    ),
                  ),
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

  Widget _bottleSlot(int i, _Pour? p, double progress) {
    final pos = _layoutSlot(i, _bottles.length);
    final bottle = _bottles[i];
    final isSource = p != null && p.from == i;
    List<WaterSegment> segments;
    if (p != null && p.to == i) {
      segments = segmentsFor(bottle, addColor: p.color, addUnits: p.amount * progress);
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
                      child: BottleView(
                        key: ValueKey('bottle_$i'),
                        skin: _skinOf(i),
                        segments: segments,
                        selected: selected,
                        completed: bottle.isCompleted,
                        corkT: _corkT(i),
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
  const _ClearDialog({required this.level, required this.reward, required this.moves});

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
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.star_rounded, color: Color(0xFFFFD54F), size: 38),
                    Icon(Icons.star_rounded, color: Color(0xFFFFD54F), size: 54),
                    Icon(Icons.star_rounded, color: Color(0xFFFFD54F), size: 38),
                  ],
                ),
                const SizedBox(height: 4),
                ShaderMask(
                  shaderCallback: (r) =>
                      const LinearGradient(colors: [Color(0xFFFFF59D), Color(0xFFFFB300)]).createShader(r),
                  child: const Text('CLEAR!',
                      style:
                          TextStyle(color: Colors.white, fontSize: 44, fontWeight: FontWeight.w900, letterSpacing: 3)),
                ),
                const SizedBox(height: 4),
                Text('레벨 $level 완료 · $moves번 이동',
                    style: const TextStyle(color: Colors.white70, fontSize: 15, fontWeight: FontWeight.w600)),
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
                const SizedBox(height: 20),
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
                Button3D(
                  key: const ValueKey('next_button'),
                  onTap: () => Navigator.of(context).pop(false),
                  color: const Color(0xFF22C55E),
                  shadowColor: const Color(0xFF15803D),
                  height: 54,
                  width: double.infinity,
                  child: const Text('다음 레벨',
                      style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
