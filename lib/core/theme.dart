import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppColors {
  static const primary = Color(0xFFFF3D6E);
  static const violet = Color(0xFF7C4DFF);
  static const gold = Color(0xFFFFB020);
  static const cyan = Color(0xFF35E0D8);
  static const gradient = LinearGradient(colors: [primary, violet]);
}

/// Colours that differ between the white and black themes.
extension ThemeColors on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get bg => Theme.of(this).scaffoldBackgroundColor;
  Color get ink => Theme.of(this).colorScheme.onSurface;
  Color fade(double alpha) => ink.withValues(alpha: alpha);
  Color get muted => isDark ? const Color(0xFF9B9BB0) : const Color(0xFF5F5F73);
  Color get accentText => isDark ? AppColors.cyan : const Color(0xFF00766E);
}

SystemUiOverlayStyle overlayStyle(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  return (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: dark ? Colors.black : Colors.white,
    systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
  );
}

/// White is the primary theme, black the secondary one.
ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final background = dark ? Colors.black : Colors.white;
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: brightness,
    ).copyWith(
      primary: AppColors.primary,
      onPrimary: Colors.white,
      inverseSurface: dark ? const Color(0xFF2A2A32) : const Color(0xFF14141C),
      onInverseSurface: Colors.white,
      surface: dark ? const Color(0xFF101014) : Colors.white,
      onSurface: dark ? Colors.white : const Color(0xFF14141C),
    ),
    scaffoldBackgroundColor: background,
  );
  return base.copyWith(
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      systemOverlayStyle: overlayStyle(brightness),
    ),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: base.colorScheme.surface),
    dialogTheme: DialogThemeData(backgroundColor: base.colorScheme.surface),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
