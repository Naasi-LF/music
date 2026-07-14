import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

abstract final class AuroraColors {
  static const background = Color(0xFF0F0E0C);
  static const surface = Color(0xFF1A1714);
  static const surfaceStrong = Color(0xFF231F19);
  static const gold = Color(0xFFC9A96A);
  static const goldSoft = Color(0xFFE6CE97);
  static const accent = Color(0xFFD8BE84);
  static const textPrimary = Color(0xFFF4F0E8);
  static const textSecondary = Color(0xFF938C7C);
  static const line = Color(0x12FFFFFF);

  static const goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [goldSoft, gold],
  );
}

abstract final class AuroraTheme {
  static ThemeData dark() {
    final base = ThemeData.dark(useMaterial3: true);
    final type = base.textTheme.apply(
      fontFamily: 'LXGW WenKai',
      bodyColor: AuroraColors.textPrimary,
      displayColor: AuroraColors.textPrimary,
    );

    return base.copyWith(
      scaffoldBackgroundColor: AuroraColors.background,
      colorScheme: const ColorScheme.dark(
        primary: AuroraColors.gold,
        secondary: AuroraColors.accent,
        surface: AuroraColors.surface,
        onSurface: AuroraColors.textPrimary,
        error: Color(0xFFE58AA2),
      ),
      textTheme: type,
      dividerColor: AuroraColors.line,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      sliderTheme: const SliderThemeData(
        activeTrackColor: AuroraColors.textPrimary,
        inactiveTrackColor: Color(0x1FFFFFFF),
        thumbColor: AuroraColors.textPrimary,
        overlayColor: Color(0x1AFFFFFF),
        trackHeight: 3,
        thumbShape: RoundSliderThumbShape(enabledThumbRadius: 5),
        overlayShape: RoundSliderOverlayShape(overlayRadius: 14),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }
}
