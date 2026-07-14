import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class TrackArtwork extends StatelessWidget {
  const TrackArtwork({
    required this.title,
    this.size = 56,
    this.heroTag,
    super.key,
  });

  final String title;
  final double size;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final artwork = Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * .24),
        gradient: _gradientForTitle(title),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .3),
            blurRadius: size * .22,
            spreadRadius: -size * .1,
            offset: Offset(0, size * .12),
          ),
        ],
      ),
      child: Center(
        child: Icon(
          CupertinoIcons.music_note_2,
          color: const Color(0xFFE6CE97),
          size: size * .44,
        ),
      ),
    );

    if (heroTag == null) return artwork;
    return Hero(tag: heroTag!, child: artwork);
  }

  LinearGradient _gradientForTitle(String value) {
    const gradients = <List<Color>>[
      [Color(0xFF3F3626), Color(0xFF221E17)],
      [Color(0xFF4A3E2A), Color(0xFF26201A)],
      [Color(0xFF39352A), Color(0xFF201D17)],
      [Color(0xFF473A2C), Color(0xFF28221B)],
    ];
    final colors = gradients[value.hashCode.abs() % gradients.length];
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: colors,
    );
  }
}

/// 正在播放页的黑胶唱片：播放时缓慢旋转，中心是放大的金色音符。
class VinylDisc extends StatefulWidget {
  const VinylDisc({
    required this.isPlaying,
    this.size = 280,
    this.heroTag,
    super.key,
  });

  final bool isPlaying;
  final double size;
  final Object? heroTag;

  @override
  State<VinylDisc> createState() => _VinylDiscState();
}

class _VinylDiscState extends State<VinylDisc>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );

  @override
  void initState() {
    super.initState();
    if (widget.isPlaying) _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant VinylDisc oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying == oldWidget.isPlaying) return;
    if (widget.isPlaying) {
      _controller.repeat();
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final disc = SizedBox(
      width: s,
      height: s,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: .5),
              blurRadius: s * .16,
              spreadRadius: s * .006,
              offset: Offset(0, s * .07),
            ),
            BoxShadow(
              color: const Color(0xFFC9A96A).withValues(alpha: .12),
              blurRadius: s * .25,
              spreadRadius: s * .015,
            ),
          ],
        ),
        child: RotationTransition(
          turns: _controller,
          // 唱片纹理只栅格化一次，旋转时只是变换缓存图层，避免每帧重绘沟槽/渐变。
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _DiscPainter(),
              child: Center(
                child: Container(
                  width: s * .46,
                  height: s * .46,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const RadialGradient(
                      colors: [Color(0xFF2C261C), Color(0xFF19140E)],
                    ),
                    border: Border.all(
                      color: const Color(0xFFC9A96A).withValues(alpha: .35),
                      width: 1,
                    ),
                  ),
                  child: Center(
                    child: Icon(
                      CupertinoIcons.music_note_2,
                      color: const Color(0xFFE6CE97),
                      size: s * .24,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (widget.heroTag == null) return disc;
    return Hero(tag: widget.heroTag!, child: disc);
  }
}

class _DiscPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;

    // 唱片主体：从中心向外的暖色深黑径向渐变。
    final disc = Paint()
      ..shader = const RadialGradient(
        colors: [Color(0xFF262019), Color(0xFF15110C), Color(0xFF090705)],
        stops: [0, .55, 1],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, disc);

    // 细密的沟槽。
    final groove = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var i = 0; i < 16; i++) {
      groove.color = Colors.white.withValues(alpha: i.isEven ? .045 : .02);
      canvas.drawCircle(center, radius * (.42 + i * .034), groove);
    }

    // 金色光泽扫过。
    final sheen = Paint()
      ..shader = SweepGradient(
        colors: [
          Colors.transparent,
          const Color(0xFFC9A96A).withValues(alpha: .10),
          Colors.transparent,
          const Color(0xFFE6CE97).withValues(alpha: .08),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, sheen);

    // 外圈细金边。
    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * .012
      ..color = const Color(0xFFC9A96A).withValues(alpha: .3);
    canvas.drawCircle(center, radius - rim.strokeWidth, rim);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class AnimatedWave extends StatefulWidget {
  const AnimatedWave({
    required this.isPlaying,
    this.color = Colors.white,
    this.width = 44,
    this.height = 28,
    super.key,
  });

  final bool isPlaying;
  final Color color;
  final double width;
  final double height;

  @override
  State<AnimatedWave> createState() => _AnimatedWaveState();
}

class _AnimatedWaveState extends State<AnimatedWave>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 850),
  );

  @override
  void initState() {
    super.initState();
    if (widget.isPlaying) _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant AnimatedWave oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying == widget.isPlaying) return;
    widget.isPlaying ? _controller.repeat() : _controller.animateTo(0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return SizedBox(
          width: widget.width,
          height: widget.height,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: List.generate(5, (index) {
              final phase = (_controller.value * math.pi * 2) + (index * .95);
              final activity = widget.isPlaying ? (math.sin(phase).abs()) : .08;
              final barHeight = 5 + (widget.height - 5) * activity;
              return Container(
                width: widget.width / 10,
                height: barHeight,
                decoration: BoxDecoration(
                  color: widget.color.withValues(alpha: .65 + activity * .35),
                  borderRadius: BorderRadius.circular(99),
                ),
              );
            }),
          ),
        );
      },
    );
  }
}
