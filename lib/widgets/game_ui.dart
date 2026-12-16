import 'package:flutter/material.dart';
import '../utils/sound_manager.dart';

/// 눌리면 아래로 꺼지는 입체 버튼
class Button3D extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  final Color shadowColor;
  final double height;
  final double? width;
  final double depth;
  final BorderRadius radius;

  /// 누를 때 버튼 효과음
  final bool sound;

  const Button3D({
    super.key,
    required this.child,
    required this.onTap,
    required this.color,
    required this.shadowColor,
    this.height = 56,
    this.width,
    this.depth = 6,
    this.radius = const BorderRadius.all(Radius.circular(18)),
    this.sound = true,
  });

  @override
  State<Button3D> createState() => _Button3DState();
}

class _Button3DState extends State<Button3D> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final pressed = _down && enabled;
    final top = HSLColor.fromColor(widget.color);
    final light = top.withLightness((top.lightness + 0.12).clamp(0.0, 1.0)).toColor();
    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapCancel: () => setState(() => _down = false),
      onTapUp: enabled
          ? (_) {
              setState(() => _down = false);
              if (widget.sound) SoundManager.play(Sfx.tap);
              SoundManager.haptic(HapticKind.select);
              widget.onTap!();
            }
          : null,
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: SizedBox(
          height: widget.height + widget.depth,
          width: widget.width,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: widget.height,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: widget.shadowColor,
                    borderRadius: widget.radius,
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 4)),
                    ],
                  ),
                ),
              ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 70),
                left: 0,
                right: 0,
                top: pressed ? widget.depth : 0,
                height: widget.height,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: widget.radius,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [light, widget.color],
                    ),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.25), width: 1.2),
                  ),
                  child: Stack(
                    children: [
                      // 윗부분 광택
                      Positioned(
                        left: 10,
                        right: 10,
                        top: 4,
                        height: widget.height * 0.32,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            color: Colors.white.withValues(alpha: 0.18),
                          ),
                        ),
                      ),
                      Center(child: widget.child),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 코인 표시 알약
class CoinPill extends StatelessWidget {
  final int coins;
  const CoinPill({super.key, required this.coins});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 4, 12, 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: const Color(0xFFFFD54F).withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CoinIcon(size: 22),
          const SizedBox(width: 6),
          Text(
            '$coins',
            key: const ValueKey('coin_count'),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15),
          ),
        ],
      ),
    );
  }
}

class CoinIcon extends StatelessWidget {
  final double size;
  const CoinIcon({super.key, this.size = 20});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(
          center: Alignment(-0.3, -0.4),
          colors: [Color(0xFFFFF3C4), Color(0xFFFFC107), Color(0xFFB8860B)],
          stops: [0, 0.55, 1],
        ),
        border: Border.all(color: const Color(0xFF8D6E00), width: 1),
      ),
      alignment: Alignment.center,
      child: Text('C',
          style:
              TextStyle(fontSize: size * 0.55, fontWeight: FontWeight.w900, color: const Color(0xFF8D6E00), height: 1)),
    );
  }
}

/// 동그란 아이콘 버튼 (게임 화면 상단·아이템 바)
class RoundIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final String? badge;
  final String? label;
  final Color color;
  final String? tooltip;

  const RoundIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.badge,
    this.label,
    this.color = const Color(0xFF334155),
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final button = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            Button3D(
              onTap: onTap,
              color: color,
              shadowColor: HSLColor.fromColor(color)
                  .withLightness(
                    (HSLColor.fromColor(color).lightness - 0.15).clamp(0.0, 1.0),
                  )
                  .toColor(),
              height: 48,
              width: 52,
              depth: 4,
              radius: BorderRadius.circular(16),
              child: Icon(icon, color: Colors.white, size: 24),
            ),
            if (badge != null)
              Positioned(
                right: -6,
                top: -6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: Text(badge!,
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                ),
              ),
          ],
        ),
        if (label != null) ...[
          const SizedBox(height: 4),
          Text(label!, style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600)),
        ],
      ],
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

/// 테두리에 광택 있는 반투명 패널
class GlassPanel extends StatelessWidget {
  final Widget child;
  final Color color;
  final EdgeInsets padding;
  const GlassPanel({super.key, required this.child, required this.color, this.padding = const EdgeInsets.all(20)});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.96), Color.lerp(color, Colors.black, 0.35)!.withValues(alpha: 0.96)],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18), width: 1.5),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 30, offset: const Offset(0, 12))],
      ),
      child: child,
    );
  }
}
