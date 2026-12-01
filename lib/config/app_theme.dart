import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// iOS-inspired design tokens.
///
/// Solid surfaces, hairline separators, no gradients, glass or glow.
/// Light mode uses the iOS "grouped" look: light-grey page, white cards.
/// Dark mode uses black page, dark-grey cards. Status colours are tuned to
/// stay readable as text on both.
class AppColors {
  // Brand / tint (iOS system blue)
  static const Color primary = Color(0xFF007AFF);
  static const Color primaryDark = Color(0xFF0062CC);
  static const Color primaryLight = Color(0xFFE8F1FF);
  static const Color primaryMuted = Color(0xFFCCE2FF);

  // Light mode surfaces & text
  static const Color background = Color(0xFFF2F2F7); // grouped background
  static const Color backgroundSoft = Color(0xFFF2F2F7);
  static const Color surface = Color(0xFFFFFFFF); // cards, bars
  static const Color surfaceSoft = Color(0xFFF2F2F7); // input fill
  static const Color textPrimary = Color(0xFF1C1C1E);
  static const Color textSecondary = Color(0xFF636366);
  static const Color textTertiary = Color(0xFF8E8E93);
  static const Color divider = Color(0xFFD8D8DC);

  // Dark mode surfaces & text
  static const Color darkBackground = Color(0xFF000000);
  static const Color darkBackgroundSoft = Color(0xFF0F0F10);
  static const Color darkSurface = Color(0xFF1C1C1E);
  static const Color darkSurfaceSoft = Color(0xFF2C2C2E);
  static const Color darkTextPrimary = Color(0xFFFFFFFF);
  static const Color darkTextSecondary = Color(0xFFAEAEB2);
  static const Color darkTextTertiary = Color(0xFF8E8E93);
  static const Color darkDivider = Color(0xFF38383A);

  // Status (readable as text on white and on #1C1C1E)
  static const Color success = Color(0xFF1E9E4A);
  static const Color successLight = Color(0xFFE4F5EA);
  static const Color warning = Color(0xFFD97706);
  static const Color warningLight = Color(0xFFFDF1DE);
  static const Color error = Color(0xFFDC2626);
  static const Color errorLight = Color(0xFFFDE8E8);
  static const Color info = Color(0xFF007AFF);
  static const Color infoLight = Color(0xFFE8F1FF);

  /// Accent for the Parent role (replaces the old violet).
  static const Color parentAccent = Color(0xFF0E8A9C);

  /// Sex indicator for girls (replaces the old pink).
  static const Color female = Color(0xFFD63A6E);
}

class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;
  static const double pageHorizontal = 16;
}

class AppRadius {
  static const double sm = 8;
  static const double md = 10;
  static const double lg = 12;
  static const double xl = 16;
  static const double xxl = 20;
  static const double pill = 100;
}

class AppTheme {
  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  /// iOS type scale (Large Title 34 → Caption 12), mapped onto Material roles.
  static TextTheme _textTheme(Color primary, Color secondary) => TextTheme(
    displaySmall: TextStyle(
      fontSize: 34,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.4,
      height: 1.2,
      color: primary,
    ),
    headlineLarge: TextStyle(
      fontSize: 28,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.4,
      height: 1.2,
      color: primary,
    ),
    headlineMedium: TextStyle(
      fontSize: 22,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.3,
      height: 1.25,
      color: primary,
    ),
    headlineSmall: TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.2,
      height: 1.25,
      color: primary,
    ),
    titleLarge: TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.2,
      height: 1.3,
      color: primary,
    ),
    titleMedium: TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      height: 1.3,
      color: primary,
    ),
    titleSmall: TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      height: 1.3,
      color: primary,
    ),
    bodyLarge: TextStyle(fontSize: 17, height: 1.4, color: primary),
    bodyMedium: TextStyle(fontSize: 15, height: 1.4, color: primary),
    bodySmall: TextStyle(fontSize: 13, height: 1.35, color: secondary),
    labelLarge: TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.1,
      color: secondary,
    ),
    labelMedium: TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w500,
      color: secondary,
    ),
    labelSmall: TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w500,
      color: secondary,
    ),
  );

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.background;
    final card = isDark ? AppColors.darkSurface : AppColors.surface;
    final fill = isDark ? AppColors.darkSurfaceSoft : AppColors.surfaceSoft;
    final text = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final text2 = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;
    final text3 = isDark ? AppColors.darkTextTertiary : AppColors.textTertiary;
    final sep = isDark ? AppColors.darkDivider : AppColors.divider;
    final tint = isDark ? const Color(0xFF0A84FF) : AppColors.primary;
    final tintFill = isDark ? const Color(0xFF0A2A4D) : AppColors.primaryLight;
    // Text fields must stand out on both the grey page and white cards:
    // white with a hairline border in light mode, raised grey in dark mode.
    final fieldFill = isDark ? AppColors.darkSurfaceSoft : Colors.white;
    final fieldBorder = isDark ? const Color(0xFF48484A) : const Color(0xFFC7C7CC);

    final scheme = ColorScheme(
      brightness: brightness,
      primary: tint,
      onPrimary: Colors.white,
      primaryContainer: tintFill,
      onPrimaryContainer: isDark
          ? const Color(0xFFCFE3FF)
          : AppColors.primaryDark,
      secondary: tint,
      onSecondary: Colors.white,
      secondaryContainer: tintFill,
      onSecondaryContainer: isDark
          ? const Color(0xFFCFE3FF)
          : AppColors.primaryDark,
      tertiary: tint,
      onTertiary: Colors.white,
      tertiaryContainer: tintFill,
      onTertiaryContainer: isDark
          ? const Color(0xFFCFE3FF)
          : AppColors.primaryDark,
      error: AppColors.error,
      onError: Colors.white,
      errorContainer: isDark ? const Color(0xFF3B1414) : AppColors.errorLight,
      onErrorContainer: isDark
          ? const Color(0xFFFFDAD6)
          : const Color(0xFF7F1D1D),
      surface: card,
      onSurface: text,
      onSurfaceVariant: text2,
      surfaceContainerLowest: card,
      surfaceContainerLow: card,
      surfaceContainer: card,
      surfaceContainerHigh: fill,
      surfaceContainerHighest: fill,
      surfaceTint: Colors.transparent,
      outline: sep,
      outlineVariant: sep,
      shadow: Colors.transparent,
    );

    final radius = BorderRadius.circular(AppRadius.md);
    OutlineInputBorder field(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: c, width: w),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      visualDensity: VisualDensity.standard,
      scaffoldBackgroundColor: bg,
      canvasColor: bg,
      splashFactory: NoSplash.splashFactory, // iOS uses highlight, not ripples
      highlightColor: text.withValues(alpha: 0.06),
      textTheme: _textTheme(text, text2),
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true, // iOS inline navigation title
        titleSpacing: AppSpacing.pageHorizontal,
        iconTheme: IconThemeData(color: tint),
        actionsIconTheme: IconThemeData(color: tint),
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
          statusBarBrightness: brightness,
          systemNavigationBarColor: card,
          systemNavigationBarIconBrightness: isDark
              ? Brightness.light
              : Brightness.dark,
        ),
        titleTextStyle: TextStyle(
          color: text,
          fontSize: 17,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: tint,
        titleTextStyle: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: text,
        ),
        subtitleTextStyle: TextStyle(fontSize: 13, color: text2, height: 1.35),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        shadowColor: Colors.transparent,
      ),
      dividerTheme: DividerThemeData(color: sep, thickness: 0.5, space: 0.5),
      chipTheme: ChipThemeData(
        backgroundColor: fill,
        selectedColor: tint,
        labelStyle: TextStyle(
          color: text,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        side: BorderSide.none,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark
            ? AppColors.darkSurfaceSoft
            : AppColors.textPrimary,
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 15),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        titleTextStyle: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: text,
        ),
        contentTextStyle: TextStyle(fontSize: 15, color: text, height: 1.4),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.xxl),
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: fieldFill,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: field(fieldBorder),
        enabledBorder: field(fieldBorder),
        disabledBorder: field(fieldBorder.withValues(alpha: 0.5)),
        focusedBorder: field(tint, 1.5),
        errorBorder: field(AppColors.error),
        focusedErrorBorder: field(AppColors.error, 1.5),
        labelStyle: TextStyle(color: text2, fontSize: 15),
        floatingLabelStyle: TextStyle(color: tint, fontSize: 13),
        hintStyle: TextStyle(color: text3, fontSize: 15),
        helperStyle: TextStyle(color: text2, fontSize: 12),
        errorStyle: const TextStyle(
          color: AppColors.error,
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
        ),
        prefixIconColor: text2,
        suffixIconColor: text2,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: tint,
          foregroundColor: Colors.white,
          minimumSize: const Size(64, 50),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: tint,
          foregroundColor: Colors.white,
          elevation: 0,
          shadowColor: Colors.transparent,
          minimumSize: const Size(64, 50),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: tint,
          minimumSize: const Size(64, 50),
          side: BorderSide(color: sep),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: tint,
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: fill,
          selectedBackgroundColor: card,
          selectedForegroundColor: text,
          foregroundColor: text2,
          side: BorderSide(color: sep),
        ),
      ),
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.success : fill,
        ),
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: tint,
        linearTrackColor: fill,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: tint,
        unselectedLabelColor: text2,
        indicatorColor: tint,
        indicatorSize: TabBarIndicatorSize.tab,
        tabAlignment: TabAlignment.fill,
        dividerColor: sep,
        labelStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        unselectedLabelStyle: const TextStyle(fontSize: 15),
      ),
    );
  }
}
