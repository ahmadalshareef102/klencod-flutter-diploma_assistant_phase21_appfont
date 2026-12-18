import 'package:flutter/material.dart';

import 'app_font.dart';

class AppColors {
  static const Color primary = Color(0xFF4F46E5);
  static const Color violet = Color(0xFF7C3AED);
  static const Color cyan = Color(0xFF06B6D4);
  static const Color amber = Color(0xFFF59E0B);
  static const Color green = Color(0xFF10B981);
  static const Color red = Color(0xFFEF4444);
  static const Color pink = Color(0xFFEC4899);

  static const LinearGradient gradient = LinearGradient(
    colors: <Color>[Color(0xFF4F46E5), Color(0xFF7C3AED)],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );
}

ThemeData buildTheme(Brightness brightness,
    [AppFontSettings font = const AppFontSettings()]) {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    brightness: brightness,
  );
  final dark = brightness == Brightness.dark;
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: font.fontFamily,
    textTheme: _textTheme(font),
    scaffoldBackgroundColor:
        dark ? const Color(0xFF0F1020) : const Color(0xFFF5F6FC),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      foregroundColor: scheme.onSurface,
      titleTextStyle: TextStyle(
        fontFamily: font.fontFamily,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: scheme.onSurface,
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      constraints: BoxConstraints(maxWidth: 680),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      backgroundColor: dark ? const Color(0xFF171830) : Colors.white,
      indicatorColor: AppColors.primary.withValues(alpha: 0.16),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontFamily: font.fontFamily,
          fontSize: 12,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
        );
      }),
    ),
  );
}


/// سماكة متن الواجهة من إعداد خط التطبيق: عند تفعيل «أسمك» ترتفع
/// أوزان نصوص المتن والعناوين درجة، وتبقى الأحجام كما هي (الحجم
/// يطبَّق بمقياس نص الواجهة في main.dart فيشمل النصوص الصريحة أيضاً).
TextTheme _textTheme(AppFontSettings font) {
  final body = font.boldBody ? FontWeight.w600 : FontWeight.w400;
  final title = font.boldBody ? FontWeight.w800 : FontWeight.w700;
  TextStyle st(double size, FontWeight w) =>
      TextStyle(fontFamily: font.fontFamily, fontSize: size, fontWeight: w);
  return TextTheme(
    displayLarge: st(57, title),
    displayMedium: st(45, title),
    displaySmall: st(36, title),
    headlineLarge: st(32, title),
    headlineMedium: st(28, title),
    headlineSmall: st(24, title),
    titleLarge: st(22, title),
    titleMedium: st(16, title),
    titleSmall: st(14, title),
    bodyLarge: st(16, body),
    bodyMedium: st(14, body),
    bodySmall: st(12, body),
    labelLarge: st(14, title),
    labelMedium: st(12, title),
    labelSmall: st(11, title),
  );
}
