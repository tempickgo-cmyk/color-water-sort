import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/bottle_model.dart';
import '../utils/ad_helper.dart';
import '../utils/level_generator.dart';
import '../utils/sound_helper.dart';
import '../widgets/bottle_painter.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, this.adsEnabled = true});

  final bool adsEnabled;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

/// 물 붓기 애니메이션 한 번에 필요한 정보
class _PourAnim {
  final int from;
  final int to;
  final int color;
  final int amount;
  final int targetStartUnits;
  final Offset restCenter; // 원래 자리(살짝 들린 상태)의 병 중심
  final Offset pourCenter; // 붓는 자리의 병 중심
  final Offset mouth; // 붓는 동안 병 입구 위치
  final Offset targetTopLeft;
  final double angle; // 기울기 (+: 오른쪽, -: 왼쪽)

  _PourAnim({
    required this.from,
    required this.to,
    required this.color,
    required this.amount,
    required this.targetStartUnits,
    required this.restCenter,
    required this.pourCenter,
    required this.mouth,
    required this.targetTopLeft,
    required this.angle,
  });
}

class _GameScreenState extends State<GameScreen> with SingleTickerProviderStateMixin {
  // 애니메이션 구간: 0~0.25 이동·기울이기, 0.25~0.75 붓기, 0.75~1 되돌아오기
  static const double _moveEnd = 0.25;
  static const double _pourEnd = 0.75;
  static const double _tiltAngle = 1.15; // 약 66도

  int currentLevel = 1;
  List<BottleModel> bottles = [];
  int? selectedBottleIndex;

  // 되돌리기(Undo) 스냅샷 스택
  final List<List<BottleModel>> _undoHistory = [];
  int undoLeft = 3;
  int extraBottlesAdded = 0; // 레벨당 최대 2개까지 광고로 빈 병 추가 가능

  BannerAd? _bannerAd;
  bool _isBannerLoaded = false;

  // 애니메이션
  late final AnimationController _pourCtrl;
  _PourAnim? _pour;
  bool _pourSoundPlayed = false;
  bool _loadingLevel = true;
  bool get _isAnimating => _pour != null || _loadingLevel;

  final GlobalKey _boardKey = GlobalKey();
  List<GlobalKey> _bottleKeys = [];

  bool _soundOn = SoundHelper.enabled;

  @override
  void initState() {
    super.initState();
    _pourCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))
      ..addListener(_onPourTick)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _finishPour();
      });
    _loadProgress();
    if (widget.adsEnabled) {
      _initBannerAd();
      AdHelper.loadInterstitial();
      AdHelper.loadRewarded();
    }
    SoundHelper.init().then((_) {
      if (mounted) setState(() => _soundOn = SoundHelper.enabled);
    });
  }

  @override
  void dispose() {
    _pourCtrl.dispose();
    _bannerAd?.dispose();
    super.dispose();
  }

  void _initBannerAd() {
    _bannerAd = BannerAd(
      adUnitId: AdHelper.bannerAdUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _isBannerLoaded = true);
        },
        onAdFailedToLoad: (ad, _) {
          ad.dispose();
          _bannerAd = null;
        },
      ),
    )..load();
  }

  Future<void> _loadProgress() async {
    final prefs = await SharedPreferences.getInstance();
    final savedLevel = prefs.getInt('water_sort_level') ?? 1;
    if (mounted) _startLevel(savedLevel);
  }

  Future<void> _saveLevel(int level) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('water_sort_level', level);
  }

  int _levelRequest = 0;

  Future<void> _startLevel(int level) async {
    final request = ++_levelRequest;
    setState(() {
      currentLevel = level;
      _loadingLevel = true;
      selectedBottleIndex = null;
    });
    // 판 섞기는 별도 Isolate 에서 계산해 화면이 멈추지 않게 함
    List<BottleModel> generated;
    try {
      generated = await compute(LevelGenerator.generateLevel, level);
    } catch (_) {
      generated = LevelGenerator.generateLevel(level);
    }
    if (!mounted || request != _levelRequest) return;
    setState(() {
      _loadingLevel = false;
      bottles = generated;
      selectedBottleIndex = null;
      _undoHistory.clear();
      undoLeft = 3;
      extraBottlesAdded = 0;
      _syncKeys();
    });
  }

  void _syncKeys() {
    while (_bottleKeys.length < bottles.length) {
      _bottleKeys.add(GlobalKey());
    }
    if (_bottleKeys.length > bottles.length) {
      _bottleKeys = _bottleKeys.sublist(0, bottles.length);
    }
  }

  List<BottleModel> _cloneState() => bottles.map((b) => b.clone()).toList();

  void _toggleSound() {
    final value = !_soundOn;
    SoundHelper.setEnabled(value);
    setState(() => _soundOn = value);
    if (value) SoundHelper.play(Sfx.select);
  }

  void _onBottleTap(int index) {
    if (_isAnimating) return; // 애니메이션 중 중복 터치 잠금

    // 1. 아직 선택된 병이 없는 경우 -> 선택
    if (selectedBottleIndex == null) {
      if (bottles[index].isEmpty || bottles[index].isCompleted) return;
      HapticFeedback.selectionClick();
      SoundHelper.play(Sfx.select);
      setState(() => selectedBottleIndex = index);
      return;
    }

    // 2. 같은 병 다시 탭 -> 선택 해제
    if (selectedBottleIndex == index) {
      HapticFeedback.selectionClick();
      setState(() => selectedBottleIndex = null);
      return;
    }

    // 3. 다른 병 탭 -> 물 붓기 시도
    final source = bottles[selectedBottleIndex!];
    final target = bottles[index];

    if (source.canPourInto(target)) {
      _startPour(selectedBottleIndex!, index);
    } else {
      // 부을 수 없는 병이면 새 병을 선택하거나 선택 해제
      HapticFeedback.heavyImpact();
      final canSelect = !target.isEmpty && !target.isCompleted;
      SoundHelper.play(canSelect ? Sfx.select : Sfx.error);
      setState(() => selectedBottleIndex = canSelect ? index : null);
    }
  }

  void _startPour(int from, int to) {
    final source = bottles[from];
    final target = bottles[to];
    final amount = source.topColorCount < target.emptySpace ? source.topColorCount : target.emptySpace;
    final color = source.topColor!;

    final boardBox = _boardKey.currentContext?.findRenderObject() as RenderBox?;
    final fromBox = _bottleKeys[from].currentContext?.findRenderObject() as RenderBox?;
    final toBox = _bottleKeys[to].currentContext?.findRenderObject() as RenderBox?;

    _undoHistory.add(_cloneState());

    if (boardBox == null || fromBox == null || toBox == null) {
      // 위치를 못 구하면 애니메이션 없이 바로 이동
      setState(() {
        source.pourInto(target);
        selectedBottleIndex = null;
      });
      SoundHelper.play(Sfx.pour);
      _afterPour(to);
      return;
    }

    final fromTopLeft = fromBox.localToGlobal(Offset.zero, ancestor: boardBox);
    final toTopLeft = toBox.localToGlobal(Offset.zero, ancestor: boardBox);
    final angle = toTopLeft.dx >= fromTopLeft.dx ? _tiltAngle : -_tiltAngle;

    const half = BottleSize.height / 2;
    final restCenter = fromTopLeft + const Offset(BottleSize.width / 2, half);
    final mouth = toTopLeft + const Offset(BottleSize.width / 2, -14);
    // 회전 후 병 입구가 mouth 에 오도록 병 중심 위치 계산
    final mouthVector = Offset(half * math.sin(angle), -half * math.cos(angle));
    final pourCenter = mouth - mouthVector;

    setState(() {
      _pour = _PourAnim(
        from: from,
        to: to,
        color: color,
        amount: amount,
        targetStartUnits: target.layers.length,
        restCenter: restCenter,
        pourCenter: pourCenter,
        mouth: mouth,
        targetTopLeft: toTopLeft,
        angle: angle,
      );
      _pourSoundPlayed = false;
    });
    _pourCtrl.forward(from: 0);
  }

  void _onPourTick() {
    if (_pour == null) return;
    if (!_pourSoundPlayed && _pourCtrl.value >= _moveEnd) {
      _pourSoundPlayed = true;
      SoundHelper.play(Sfx.pour);
      HapticFeedback.lightImpact();
    }
  }

  void _finishPour() {
    final pour = _pour;
    if (pour == null) return;
    setState(() {
      bottles[pour.from].pourInto(bottles[pour.to]);
      _pour = null;
      selectedBottleIndex = null;
    });
    _afterPour(pour.to);
  }

  void _afterPour(int targetIndex) {
    final isWin = bottles.every((b) => b.isEmpty || b.isCompleted);
    if (isWin) {
      _showWin();
    } else if (bottles[targetIndex].isCompleted) {
      HapticFeedback.mediumImpact();
      SoundHelper.play(Sfx.complete);
    }
  }

  void _showWin() {
    HapticFeedback.mediumImpact();
    SoundHelper.play(Sfx.clear);
    final clearedLevel = currentLevel;
    final nextLevel = clearedLevel + 1;
    _saveLevel(nextLevel);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: Text('🎉 레벨 $clearedLevel 클리어!',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        content: const Text('완벽하게 색깔을 분류했습니다!\n다음 단계로 도전할까요?',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70)),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(dialogContext);
              // 3스테이지마다 전면 광고 노출
              if (widget.adsEnabled && clearedLevel % 3 == 0) {
                AdHelper.showInterstitial(onClosed: () {
                  if (mounted) _startLevel(nextLevel);
                });
              } else {
                _startLevel(nextLevel);
              }
            },
            icon: const Icon(Icons.arrow_forward),
            label: Text('레벨 $nextLevel 시작하기'),
          ),
        ],
      ),
    );
  }

  void _showSnack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  // 되돌리기(Undo) 버튼 처리
  void _handleUndo() {
    if (_isAnimating || _undoHistory.isEmpty) return;

    if (undoLeft > 0) {
      setState(() {
        bottles = _undoHistory.removeLast();
        selectedBottleIndex = null;
        undoLeft--;
        _syncKeys();
      });
    } else {
      AdHelper.showRewarded(
        context,
        onRewardEarned: () {
          if (!mounted) return;
          setState(() => undoLeft = 3);
          _showSnack('↩️ 되돌리기 횟수 3회가 충전되었습니다!');
        },
      );
    }
  }

  // 보상형 광고: 빈 병 1개 추가
  void _handleAddExtraBottle() {
    if (_isAnimating) return;
    if (extraBottlesAdded >= 2) {
      _showSnack('보조 병은 스테이지당 최대 2개까지 추가할 수 있습니다.');
      return;
    }

    AdHelper.showRewarded(
      context,
      onRewardEarned: () {
        if (!mounted) return;
        setState(() {
          bottles.add(BottleModel(layers: []));
          // 되돌리기 기록에도 빈 병을 넣어 두어야 되돌려도 추가한 병이 사라지지 않음
          for (final snapshot in _undoHistory) {
            snapshot.add(BottleModel(layers: []));
          }
          extraBottlesAdded++;
          selectedBottleIndex = null;
          _syncKeys();
        });
      },
    );
  }

  // 보상형 광고: 스테이지 건너뛰기
  void _handleSkipLevel() {
    if (_isAnimating) return;
    AdHelper.showRewarded(
      context,
      onRewardEarned: () {
        if (!mounted) return;
        final nextLevel = currentLevel + 1;
        _saveLevel(nextLevel);
        _startLevel(nextLevel);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    _syncKeys();
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E293B),
        title: Text('🧪 LEVEL $currentLevel',
            style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.2)),
        centerTitle: true,
        leading: IconButton(
          onPressed: _isAnimating ? null : () => _startLevel(currentLevel),
          icon: const Icon(Icons.refresh),
          tooltip: '현재 레벨 처음부터 다시하기',
        ),
        actions: [
          IconButton(
            onPressed: _toggleSound,
            icon: Icon(_soundOn ? Icons.volume_up_rounded : Icons.volume_off_rounded),
            tooltip: _soundOn ? '효과음 끄기' : '효과음 켜기',
          ),
          TextButton.icon(
            onPressed: _isAnimating ? null : _handleSkipLevel,
            icon: const Icon(Icons.skip_next, color: Colors.amber),
            label: const Text('건너뛰기', style: TextStyle(color: Colors.amber, fontSize: 12)),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 16),
            // 상단 아이템(광고 수익화) 바
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: _buildItemButton(
                      icon: Icons.undo,
                      label: undoLeft > 0 ? '되돌리기 ($undoLeft)' : '🎬 되돌리기 충전',
                      color: Colors.blueGrey.shade700,
                      onTap: _isAnimating ? null : _handleUndo,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildItemButton(
                      icon: Icons.add_box_outlined,
                      label: '🎬 빈 병 +1 ($extraBottlesAdded/2)',
                      color: Colors.indigo.shade600,
                      onTap: _isAnimating ? null : _handleAddExtraBottle,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            // 중앙 시험관 그리드 영역 + 물 붓기 애니메이션 레이어
            Expanded(
              child: Stack(
                key: _boardKey,
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: AbsorbPointer(
                      absorbing: _isAnimating,
                      child: Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                          child: _loadingLevel
                              ? const Padding(
                                  padding: EdgeInsets.all(40),
                                  child: CircularProgressIndicator(),
                                )
                              : AnimatedBuilder(
                                  animation: _pourCtrl,
                                  builder: (context, _) => _buildBottleGrid(),
                                ),
                        ),
                      ),
                    ),
                  ),
                  if (_pour != null)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: AnimatedBuilder(
                          animation: _pourCtrl,
                          builder: (context, _) => _buildPourLayer(_pour!),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _isBannerLoaded && _bannerAd != null
          ? SafeArea(
              child: SizedBox(
                height: _bannerAd!.size.height.toDouble(),
                width: _bannerAd!.size.width.toDouble(),
                child: AdWidget(ad: _bannerAd!),
              ),
            )
          : Container(
              height: 50,
              color: const Color(0xFF1E293B),
              alignment: Alignment.center,
              child: const Text('AdMob 배너 광고 영역', style: TextStyle(color: Colors.white38, fontSize: 12)),
            ),
    );
  }

  double get _pourProgress {
    final t = _pourCtrl.value;
    if (t <= _moveEnd) return 0;
    if (t >= _pourEnd) return 1;
    return (t - _moveEnd) / (_pourEnd - _moveEnd);
  }

  Widget _buildBottleGrid() {
    final pour = _pour;
    final progress = pour == null ? 0.0 : _pourProgress;
    return Wrap(
      spacing: 18,
      runSpacing: 26,
      alignment: WrapAlignment.center,
      children: List.generate(bottles.length, (index) {
        final bottle = bottles[index];
        final isSelected = selectedBottleIndex == index;
        final isFlyingSource = pour != null && pour.from == index;

        List<WaterSegment> segments;
        if (pour != null && pour.to == index) {
          segments = segmentsFor(bottle, addColor: pour.color, addUnits: pour.amount * progress);
        } else {
          segments = segmentsFor(bottle);
        }

        return GestureDetector(
          onTap: () => _onBottleTap(index),
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            transform: Matrix4.translationValues(0, isSelected ? -18 : 0, 0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Opacity(
                  opacity: isFlyingSource ? 0 : 1,
                  child: BottleView(
                    key: _bottleKeys[index],
                    segments: segments,
                    selected: isSelected,
                    completed: bottle.isCompleted,
                  ),
                ),
                const SizedBox(height: 4),
                // 완성 체크 표시
                SizedBox(
                  height: 18,
                  child: bottle.isCompleted
                      ? const Icon(Icons.check_circle, color: Colors.greenAccent, size: 16)
                      : null,
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _buildPourLayer(_PourAnim pour) {
    final t = _pourCtrl.value;
    Offset center;
    double angle;
    if (t < _moveEnd) {
      final e = Curves.easeInOut.transform(t / _moveEnd);
      center = Offset.lerp(pour.restCenter, pour.pourCenter, e)!;
      angle = pour.angle * e;
    } else if (t < _pourEnd) {
      center = pour.pourCenter;
      angle = pour.angle;
    } else {
      final e = Curves.easeInOut.transform((t - _pourEnd) / (1 - _pourEnd));
      center = Offset.lerp(pour.pourCenter, pour.restCenter, e)!;
      angle = pour.angle * (1 - e);
    }
    final progress = _pourProgress;
    final source = bottles[pour.from];
    final streamOn = t >= _moveEnd && t < _pourEnd;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (streamOn)
          Positioned.fill(
            child: CustomPaint(
              painter: _StreamPainter(
                from: pour.mouth,
                toY: pour.targetTopLeft.dy +
                    BottlePainter.waterSurfaceY(pour.targetStartUnits + pour.amount * progress),
                color: BottleModel.colorPalette[pour.color % BottleModel.colorPalette.length],
                progress: progress,
              ),
            ),
          ),
        Positioned(
          left: center.dx - BottleSize.width / 2,
          top: center.dy - BottleSize.height / 2,
          child: Transform.rotate(
            angle: angle,
            child: BottleView(
              segments: segmentsFor(source, removeTop: pour.amount * progress),
              selected: true,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildItemButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback? onTap,
  }) {
    return ElevatedButton.icon(
      onPressed: onTap,
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        disabledBackgroundColor: color.withValues(alpha: 0.5),
        disabledForegroundColor: Colors.white60,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: Icon(icon, size: 18),
      // 화면이 좁은 폰에서도 글자가 넘치지 않도록 필요하면 살짝 줄임
      label: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
      ),
    );
  }
}

/// 병 입구에서 아래 병의 물 표면까지 떨어지는 물줄기
class _StreamPainter extends CustomPainter {
  final Offset from;
  final double toY;
  final Color color;
  final double progress;

  _StreamPainter({required this.from, required this.toY, required this.color, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    // 처음엔 물줄기가 아래로 자라고, 끝날 땐 위에서부터 끊기는 느낌
    final grow = (progress / 0.12).clamp(0.0, 1.0);
    final shrink = ((progress - 0.88) / 0.12).clamp(0.0, 1.0);
    final top = from.dy + (toY - from.dy) * shrink;
    final bottom = from.dy + (toY - from.dy) * grow;
    if (bottom <= top) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(from.dx, top), Offset(from.dx, bottom), paint);
    // 물이 닿는 곳에 작은 물보라
    if (grow >= 1 && shrink == 0) {
      final splash = Paint()..color = color.withValues(alpha: 0.6);
      canvas.drawCircle(Offset(from.dx - 6, toY - 2), 2.5, splash);
      canvas.drawCircle(Offset(from.dx + 6, toY - 3), 2, splash);
    }
  }

  @override
  bool shouldRepaint(covariant _StreamPainter old) => true;
}
