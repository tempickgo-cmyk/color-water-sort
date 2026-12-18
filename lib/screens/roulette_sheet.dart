import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/game_data.dart';
import '../models/missions.dart';
import '../utils/ad_helper.dart';
import '../utils/sound_manager.dart';
import '../widgets/game_ui.dart';
import '../widgets/treasure.dart';

/// 행운 룰렛 한 칸
class RouletteSlot {
  final String label;
  final int coins;
  final int hints;
  final bool treasure;
  final int weight; // 뽑힐 확률 비중
  final Color color;
  const RouletteSlot(this.label, this.color, this.weight, {this.coins = 0, this.hints = 0, this.treasure = false});

  static const List<RouletteSlot> all = [
    RouletteSlot('20', Color(0xFF6366F1), 20, coins: 20),
    RouletteSlot('힌트+1', Color(0xFFCA8A04), 16, hints: 1),
    RouletteSlot('50', Color(0xFF0EA5E9), 16, coins: 50),
    RouletteSlot('보물+1', Color(0xFFDB2777), 10, treasure: true),
    RouletteSlot('30', Color(0xFF22C55E), 20, coins: 30),
    RouletteSlot('힌트+2', Color(0xFFEA580C), 8, hints: 2),
    RouletteSlot('100', Color(0xFF9333EA), 7, coins: 100),
    RouletteSlot('200', Color(0xFFE11D48), 3, coins: 200),
  ];

  /// 비중에 따라 칸 하나 고르기
  static int pick(math.Random r) {
    final total = all.fold<int>(0, (a, s) => a + s.weight);
    var v = r.nextInt(total);
    for (int i = 0; i < all.length; i++) {
      v -= all[i].weight;
      if (v < 0) return i;
    }
    return 0;
  }
}

/// 행운 룰렛: 하루 한 번 무료, 광고 보고 한 번 더
Future<void> showRouletteSheet(BuildContext context, {math.Random? random}) {
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: '닫기',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 360),
    pageBuilder: (_, __, ___) => _RouletteDialog(random: random ?? math.Random()),
    transitionBuilder: (_, anim, __, child) => ScaleTransition(
      scale: CurvedAnimation(parent: anim, curve: Curves.easeOutBack),
      child: FadeTransition(opacity: anim, child: child),
    ),
  );
}

class _RouletteDialog extends StatefulWidget {
  final math.Random random;
  const _RouletteDialog({required this.random});

  @override
  State<_RouletteDialog> createState() => _RouletteDialogState();
}

class _RouletteDialogState extends State<_RouletteDialog> with SingleTickerProviderStateMixin {
  static const double _sweep = 2 * math.pi / 8;
  late final AnimationController _ctrl = AnimationController(
      vsync: this, animationBehavior: AnimationBehavior.preserve, duration: const Duration(milliseconds: 3500))
    ..addListener(_onTick);
  double _from = 0;
  double _to = 0;
  double _rotation = 0;
  int _lastTick = 0;
  bool _spinning = false;
  String? _result;
  int? _resultIndex;
  int _resultColor = 0;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _onTick() {
    final v = Curves.easeOutCubic.transform(_ctrl.value);
    setState(() => _rotation = _from + (_to - _from) * v);
    final tick = (_rotation / _sweep).floor();
    if (tick != _lastTick) {
      _lastTick = tick;
      SoundManager.play(Sfx.tick);
      SoundManager.haptic(HapticKind.select);
    }
  }

  Future<void> _spin({required bool ad}) async {
    if (_spinning) return;
    final data = GameData.instance;
    if (ad) {
      if (!data.adSpinReady) return;
      AdHelper.showRewarded(context, onRewardEarned: () {
        if (!mounted) return;
        data.useAdSpin();
        _run();
      });
      return;
    }
    if (!data.freeSpinReady) return;
    data.useFreeSpin();
    _run();
  }

  Future<void> _run() async {
    GameData.instance.track(Stat.spin);
    final index = RouletteSlot.pick(widget.random);
    // 바늘(위쪽)에 index 칸 가운데가 오도록: 회전 r ≡ -(index + 0.5) * sweep
    final target = -(index + 0.5) * _sweep;
    final base = _rotation;
    var delta = (target - base) % (2 * math.pi);
    if (delta < 0) delta += 2 * math.pi;
    setState(() {
      _spinning = true;
      _result = null;
      _resultIndex = null;
      _from = base;
      _to = base + 5 * 2 * math.pi + delta + (widget.random.nextDouble() - 0.5) * _sweep * 0.6;
      _lastTick = (base / _sweep).floor();
    });
    SoundManager.play(Sfx.spin);
    await _ctrl.forward(from: 0);
    if (!mounted) return;
    _give(index);
  }

  void _give(int index) {
    final data = GameData.instance;
    final slot = RouletteSlot.all[index];
    String text;
    if (slot.coins > 0) {
      data.addCoins(slot.coins);
      text = '${slot.coins}코인';
    } else if (slot.hints > 0) {
      data.addHintTokens(slot.hints);
      text = '힌트 ${slot.hints}개';
    } else {
      final c = widget.random.nextInt(GameData.treasureColors);
      data.collectTreasures([c]);
      _resultColor = c;
      text = treasureName(c);
    }
    SoundManager.play(Sfx.jackpot);
    SoundManager.haptic(HapticKind.heavy);
    setState(() {
      _spinning = false;
      _resultIndex = index;
      _result = text;
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = GameData.instance;
    return ListenableBuilder(
      listenable: data,
      builder: (context, _) => Center(
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: GlassPanel(
              color: data.theme.panel,
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.casino_rounded, color: Color(0xFFFFD54F), size: 28),
                      SizedBox(width: 8),
                      Text('행운 룰렛', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text('하루 한 번 무료! 광고를 보면 한 번 더', style: TextStyle(color: Colors.white60, fontSize: 13)),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: 260,
                    height: 276,
                    child: Stack(
                      alignment: Alignment.topCenter,
                      children: [
                        Positioned(
                          top: 16,
                          child: Transform.rotate(
                            angle: _rotation,
                            child: CustomPaint(
                              key: const ValueKey('roulette_wheel'),
                              size: const Size(256, 256),
                              painter: _WheelPainter(highlight: _spinning ? null : _resultIndex),
                            ),
                          ),
                        ),
                        // 바늘
                        const Positioned(
                          top: 0,
                          child: Icon(Icons.arrow_drop_down_rounded,
                              size: 54, color: Color(0xFFFFD54F), shadows: [Shadow(blurRadius: 8)]),
                        ),
                        // 가운데 버튼
                        Positioned(
                          top: 16 + 128 - 30,
                          child: Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const RadialGradient(colors: [Color(0xFFFFF59D), Color(0xFFF59E0B)]),
                              border: Border.all(color: Colors.white, width: 3),
                              boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 8)],
                            ),
                            child: const Icon(Icons.star_rounded, color: Colors.white, size: 34),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 44,
                    child: _result == null
                        ? null
                        : Row(
                            key: const ValueKey('roulette_result'),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_resultIndex != null && RouletteSlot.all[_resultIndex!].treasure)
                                TreasureIcon(color: _resultColor, size: 36)
                              else if (_resultIndex != null && RouletteSlot.all[_resultIndex!].hints > 0)
                                const Icon(Icons.lightbulb_rounded, color: Color(0xFFFFD54F), size: 32)
                              else
                                const CoinIcon(size: 30),
                              const SizedBox(width: 8),
                              // 8차: 긴 보상 이름이 나오면 화면 밖으로 넘치던 문제 → 줄여서 맞춤
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text('$_result 받았어요!',
                                      style: const TextStyle(
                                          color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                                ),
                              ),
                            ],
                          ),
                  ),
                  const SizedBox(height: 8),
                  if (data.freeSpinReady)
                    Button3D(
                      key: const ValueKey('spin_free'),
                      onTap: _spinning ? null : () => _spin(ad: false),
                      color: const Color(0xFF22C55E),
                      shadowColor: const Color(0xFF15803D),
                      height: 52,
                      width: double.infinity,
                      child: const Text('무료로 돌리기',
                          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                    )
                  else if (data.adSpinReady)
                    Button3D(
                      key: const ValueKey('spin_ad'),
                      onTap: _spinning ? null : () => _spin(ad: true),
                      color: const Color(0xFFF59E0B),
                      shadowColor: const Color(0xFFB45309),
                      height: 52,
                      width: double.infinity,
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.smart_display_rounded, color: Colors.white),
                          SizedBox(width: 6),
                          Text('광고 보고 한 번 더',
                              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                        ],
                      ),
                    )
                  else
                    const Padding(
                      key: ValueKey('spin_done'),
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text('오늘은 다 돌렸어요. 내일 또 만나요!',
                          style: TextStyle(color: Colors.white70, fontSize: 15, fontWeight: FontWeight.w700)),
                    ),
                  const SizedBox(height: 10),
                  Button3D(
                    key: const ValueKey('roulette_close'),
                    onTap: _spinning ? null : () => Navigator.of(context).pop(),
                    color: const Color(0xFF475569),
                    shadowColor: const Color(0xFF1E293B),
                    height: 44,
                    width: double.infinity,
                    child: const Text('닫기',
                        style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  final int? highlight;
  _WheelPainter({this.highlight});

  static const double _sweep = 2 * math.pi / 8;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    // 바깥 테두리 (금색)
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const SweepGradient(colors: [Color(0xFFFDE68A), Color(0xFFB45309), Color(0xFFFDE68A)])
            .createShader(Rect.fromCircle(center: c, radius: r)),
    );
    final inner = r - 10;
    final rect = Rect.fromCircle(center: c, radius: inner);
    for (int i = 0; i < RouletteSlot.all.length; i++) {
      final slot = RouletteSlot.all[i];
      final start = -math.pi / 2 + i * _sweep;
      final base = slot.color;
      canvas.drawArc(
        rect,
        start,
        _sweep,
        true,
        Paint()..shader = RadialGradient(colors: [Color.lerp(base, Colors.white, 0.25)!, base]).createShader(rect),
      );
      if (highlight == i) {
        canvas.drawArc(rect, start, _sweep, true, Paint()..color = Colors.white.withValues(alpha: 0.35));
      }
      // 칸 경계선
      canvas.drawLine(
        c,
        c + Offset(math.cos(start), math.sin(start)) * inner,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.6)
          ..strokeWidth = 2,
      );
      // 글자
      final mid = start + _sweep / 2;
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(mid + math.pi / 2);
      final tp = TextPainter(
        text: TextSpan(
          text: slot.coins > 0 ? '${slot.label}\n코인' : slot.label,
          style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w900,
              height: 1.05,
              shadows: [Shadow(color: Colors.black54, blurRadius: 3)]),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(-tp.width / 2, -inner * 0.78));
      canvas.restore();
    }
    // 테두리 전구
    for (int k = 0; k < 16; k++) {
      final a = k * math.pi / 8;
      canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * (r - 5), 3,
          Paint()..color = k.isEven ? Colors.white : const Color(0xFFFFF59D));
    }
  }

  @override
  bool shouldRepaint(covariant _WheelPainter old) => old.highlight != highlight;
}
