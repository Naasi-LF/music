import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/aurora_theme.dart';

class AuroraBackground extends StatefulWidget {
  const AuroraBackground({super.key});

  @override
  State<AuroraBackground> createState() => _AuroraBackgroundState();
}

class _AuroraBackgroundState extends State<AuroraBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // 两团光晕只构建一次，动画只改变它们的位置，配合 RepaintBoundary 缓存栅格。
  static final _orbGold = _GlowOrb(
    size: 380,
    colors: [AuroraColors.gold.withValues(alpha: .16)],
  );
  static final _orbAccent = _GlowOrb(
    size: 360,
    colors: [AuroraColors.accent.withValues(alpha: .07)],
  );

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: RepaintBoundary(
        child: ColoredBox(
          color: AuroraColors.background,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              final value = Curves.easeInOut.transform(_controller.value);
              return Stack(
                fit: StackFit.expand,
                children: [
                  Positioned(
                    top: -190 + (18 * value),
                    right: -130 + (14 * value),
                    child: _orbGold,
                  ),
                  Positioned(
                    bottom: -240 - (14 * value),
                    left: -180 + (18 * value),
                    child: _orbAccent,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({required this.size, required this.colors});

  final double size;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    // RepaintBoundary 让这团模糊只栅格化一次并缓存，之后每帧只是平移合成，
    // 不再每帧重算 sigma 72 的高斯模糊（省电、省 GPU）。
    return RepaintBoundary(
      child: ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 72, sigmaY: 72),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: colors + const [Colors.transparent],
            ),
          ),
        ),
      ),
    );
  }
}

class GlassPanel extends StatelessWidget {
  const GlassPanel({
    required this.child,
    super.key,
    this.borderRadius = 24,
    this.padding,
    this.color = const Color(0x801A1714),
    this.borderColor = const Color(0x14FFFFFF),
  });

  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final Color color;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(color: borderColor),
          ),
          child: child,
        ),
      ),
    );
  }
}
