import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/constants.dart';

class ThemePreset {
  final String name;
  final Color background;
  final Color surface;
  final Color cardBg;
  final Color glassBorder;
  final String desc;

  const ThemePreset({
    required this.name,
    required this.background,
    required this.surface,
    required this.cardBg,
    required this.glassBorder,
    required this.desc,
  });
}

class ColorPreset {
  final String name;
  final Color primary;
  final Color primaryLight;

  const ColorPreset({
    required this.name,
    required this.primary,
    required this.primaryLight,
  });
}

@immutable
class AppThemeColors extends ThemeExtension<AppThemeColors> {
  final Color background;
  final Color surface;
  final Color surfaceLight;
  final Color cardBg;
  final Color glassBorder;
  final Color navBarBg;
  final Color primary;
  final Color primaryLight;
  final Color primaryAccent;
  final Color secondary;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final bool isLight;

  const AppThemeColors({
    required this.background,
    required this.surface,
    required this.surfaceLight,
    required this.cardBg,
    required this.glassBorder,
    required this.navBarBg,
    required this.primary,
    required this.primaryLight,
    required this.primaryAccent,
    required this.secondary,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.isLight,
  });

  static const AppThemeColors fallbackDark = AppThemeColors(
    background: Color(0xFF26282B),
    surface: Color(0xFF353941),
    surfaceLight: Color(0xFF424752),
    cardBg: Color(0xFF353941),
    glassBorder: Color(0xFF424752),
    navBarBg: Color(0xD926282B),
    primary: Color(0xFF5F85DB),
    primaryLight: Color(0xFF90B8F8),
    primaryAccent: Color(0xFFA5C4F9),
    secondary: Color(0xFF90B8F8),
    textPrimary: Color(0xFFF8FAFC),
    textSecondary: Color(0xFF90B8F8),
    textMuted: Color(0xFF8E96A4),
    isLight: false,
  );

  @override
  AppThemeColors copyWith({
    Color? background,
    Color? surface,
    Color? surfaceLight,
    Color? cardBg,
    Color? glassBorder,
    Color? navBarBg,
    Color? primary,
    Color? primaryLight,
    Color? primaryAccent,
    Color? secondary,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    bool? isLight,
  }) {
    return AppThemeColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceLight: surfaceLight ?? this.surfaceLight,
      cardBg: cardBg ?? this.cardBg,
      glassBorder: glassBorder ?? this.glassBorder,
      navBarBg: navBarBg ?? this.navBarBg,
      primary: primary ?? this.primary,
      primaryLight: primaryLight ?? this.primaryLight,
      primaryAccent: primaryAccent ?? this.primaryAccent,
      secondary: secondary ?? this.secondary,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      isLight: isLight ?? this.isLight,
    );
  }

  @override
  AppThemeColors lerp(ThemeExtension<AppThemeColors>? other, double t) {
    if (other is! AppThemeColors) return this;
    return AppThemeColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceLight: Color.lerp(surfaceLight, other.surfaceLight, t)!,
      cardBg: Color.lerp(cardBg, other.cardBg, t)!,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t)!,
      navBarBg: Color.lerp(navBarBg, other.navBarBg, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primaryLight: Color.lerp(primaryLight, other.primaryLight, t)!,
      primaryAccent: Color.lerp(primaryAccent, other.primaryAccent, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      isLight: t < 0.5 ? isLight : other.isLight,
    );
  }
}

extension AppThemeColorsContext on BuildContext {
  AppThemeColors get appColors =>
      Theme.of(this).extension<AppThemeColors>() ?? AppThemeColors.fallbackDark;
}

class ThemeProvider extends ChangeNotifier {
  static const String _prefThemeKey = 'pref_theme_preset_index';
  static const String _prefColorKey = 'pref_color_preset_index';
  static const String _prefAnimKey = 'pref_enable_animations';
  static const String _prefThemeModeKey = 'pref_theme_mode';
  static const String _prefCornerRadiusKey = 'pref_corner_radius';

  int _selectedThemeIndex = 0;
  int _selectedColorIndex = 0;
  bool _enableAnimations = true;
  ThemeMode _themeMode = ThemeMode.dark;
  double _cornerRadius = 14.0;

  int get selectedThemeIndex => _selectedThemeIndex;
  int get selectedColorIndex => _selectedColorIndex;
  bool get enableAnimations => _enableAnimations;
  ThemeMode get themeMode => _themeMode;
  double get cornerRadius => _cornerRadius;

  static const List<ThemePreset> themes = [
    ThemePreset(
      name: "Dark Charcoal (Default)",
      background: Color(0xFF26282B),
      surface: Color(0xFF353941),
      cardBg: Color(0xFF353941),
      glassBorder: Color(0xFF424752),
      desc: "Custom dark charcoal background with modern slate cards",
    ),
    ThemePreset(
      name: "OLED Pitch Black",
      background: Color(0xFF000000),
      surface: Color(0xFF121212),
      cardBg: Color(0xFF121212),
      glassBorder: Color(0xFF262626),
      desc: "Pure black for OLED battery saving & deep contrast",
    ),
    ThemePreset(
      name: "Midnight Blue",
      background: Color(0xFF0A0F1D),
      surface: Color(0xFF141C33),
      cardBg: Color(0xFF141C33),
      glassBorder: Color(0xFF1E294B),
      desc: "Deep space blue palette with subtle ambient glow",
    ),
    ThemePreset(
      name: "Cyberpunk Purple",
      background: Color(0xFF13091D),
      surface: Color(0xFF1F1030),
      cardBg: Color(0xFF1F1030),
      glassBorder: Color(0xFF361C52),
      desc: "Futuristic deep violet glow with neon vibrancy",
    ),
    ThemePreset(
      name: "Light Minimalist",
      background: Color(0xFFF8FAFC),
      surface: Color(0xFFFFFFFF),
      cardBg: Color(0xFFFFFFFF),
      glassBorder: Color(0xFFE2E8F0),
      desc: "Clean, bright, high readability light mode",
    ),
  ];

  static const List<ColorPreset> colorPresets = [
    ColorPreset(
      name: "Periwinkle Blue (Default)",
      primary: Color(0xFF5F85DB),
      primaryLight: Color(0xFF90B8F8),
    ),
    ColorPreset(
      name: "Electric Cyan",
      primary: Color(0xFF0891B2),
      primaryLight: Color(0xFF06B6D4),
    ),
    ColorPreset(
      name: "Emerald Green",
      primary: Color(0xFF059669),
      primaryLight: Color(0xFF10B981),
    ),
    ColorPreset(
      name: "Sunset Violet",
      primary: Color(0xFF7C3AED),
      primaryLight: Color(0xFF8B5CF6),
    ),
    ColorPreset(
      name: "Coral Pink",
      primary: Color(0xFFDC2626),
      primaryLight: Color(0xFFEF4444),
    ),
    ColorPreset(
      name: "Amber Gold",
      primary: Color(0xFFD97706),
      primaryLight: Color(0xFFF59E0B),
    ),
  ];

  // Static Active Properties kept synced for non-BuildContext call sites
  static Color currentBackground = const Color(0xFF26282B);
  static Color currentSurface = const Color(0xFF353941);
  static Color currentSurfaceLight = const Color(0xFF424752);
  static Color currentCardBg = const Color(0xFF353941);
  static Color currentGlassBorder = const Color(0xFF424752);
  static Color currentNavBarBg = const Color(0xD926282B);

  static Color currentPrimary = const Color(0xFF5F85DB);
  static Color currentPrimaryLight = const Color(0xFF90B8F8);
  static Color currentPrimaryAccent = const Color(0xFFA5C4F9);
  static Color currentSecondary = const Color(0xFF90B8F8);

  static Color currentTextPrimary = const Color(0xFFF8FAFC);
  static Color currentTextSecondary = const Color(0xFF90B8F8);
  static Color currentTextMuted = const Color(0xFF8E96A4);

  static double currentCornerRadius = 14.0;
  static bool currentEnableAnimations = true;

  void _syncStaticValues() {
    final theme = currentThemePreset;
    final accent = currentColorPreset;
    final isLight = isLightTheme;

    currentBackground = theme.background;
    currentSurface = theme.surface;
    currentSurfaceLight = isLight
        ? const Color(0xFFE2E8F0)
        : (Color.lerp(theme.surface, Colors.white, 0.08) ??
            const Color(0xFF3E434E));
    currentCardBg = theme.cardBg;
    currentGlassBorder = theme.glassBorder;
    currentNavBarBg =
        isLight ? const Color(0xF0FFFFFF) : theme.surface.withValues(alpha: 0.88);

    currentPrimary = accent.primary;
    currentPrimaryLight = accent.primaryLight;
    currentPrimaryAccent =
        Color.lerp(accent.primaryLight, Colors.white, 0.15) ??
            accent.primaryLight;
    currentSecondary = accent.primaryLight;

    currentTextPrimary =
        isLight ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    currentTextSecondary =
        isLight ? const Color(0xFF475569) : accent.primaryLight;
    currentTextMuted =
        isLight ? const Color(0xFF64748B) : const Color(0xFF8E96A4);

    currentCornerRadius = _cornerRadius;
    currentEnableAnimations = _enableAnimations;

    applySystemUiOverlayStyle();
  }

  void applySystemUiOverlayStyle() {
    final isLight = isLightTheme;
    try {
      SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isLight ? Brightness.dark : Brightness.light,
        statusBarBrightness: isLight ? Brightness.light : Brightness.dark,
        systemNavigationBarColor: currentBackground,
        systemNavigationBarIconBrightness:
            isLight ? Brightness.dark : Brightness.light,
      ));
    } catch (_) {}
  }

  ThemeProvider() {
    _syncStaticValues();
    _loadFromPrefs();
  }

  ThemePreset get currentThemePreset =>
      themes[_selectedThemeIndex.clamp(0, themes.length - 1)];

  ColorPreset get currentColorPreset =>
      colorPresets[_selectedColorIndex.clamp(0, colorPresets.length - 1)];

  Color get backgroundColor => currentThemePreset.background;
  Color get surfaceColor => currentThemePreset.surface;
  Color get cardBgColor => currentThemePreset.cardBg;
  Color get glassBorderColor => currentThemePreset.glassBorder;
  Color get primaryColor => currentColorPreset.primary;
  Color get primaryLightColor => currentColorPreset.primaryLight;

  bool get isLightTheme =>
      _selectedThemeIndex == 4 || _themeMode == ThemeMode.light;

  Color get textPrimaryColor =>
      isLightTheme ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
  Color get textSecondaryColor =>
      isLightTheme ? const Color(0xFF475569) : currentColorPreset.primaryLight;
  Color get textMutedColor =>
      isLightTheme ? const Color(0xFF64748B) : const Color(0xFF8E96A4);

  Future<void> _loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _selectedThemeIndex = prefs.getInt(_prefThemeKey) ?? 0;
      _selectedColorIndex = prefs.getInt(_prefColorKey) ?? 0;
      _enableAnimations = prefs.getBool(_prefAnimKey) ?? true;
      _cornerRadius = prefs.getDouble(_prefCornerRadiusKey) ?? 14.0;
      final modeStr = prefs.getString(_prefThemeModeKey);
      if (modeStr == 'light' || _selectedThemeIndex == 4) {
        _themeMode = ThemeMode.light;
      } else if (modeStr == 'system') {
        _themeMode = ThemeMode.system;
      } else {
        _themeMode = ThemeMode.dark;
      }
      _syncStaticValues();
      notifyListeners();
    } catch (e) {
      debugPrint("Error loading theme prefs: $e");
    }
  }

  Future<void> setThemeIndex(int index) async {
    if (index < 0 || index >= themes.length) return;
    _selectedThemeIndex = index;
    _themeMode = index == 4 ? ThemeMode.light : ThemeMode.dark;
    _syncStaticValues();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefThemeKey, index);
    await prefs.setString(_prefThemeModeKey, _themeMode.name);
  }

  Future<void> setColorIndex(int index) async {
    if (index < 0 || index >= colorPresets.length) return;
    _selectedColorIndex = index;
    _syncStaticValues();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefColorKey, index);
  }

  Future<void> setEnableAnimations(bool enable) async {
    _enableAnimations = enable;
    _syncStaticValues();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefAnimKey, enable);
  }

  Future<void> setCornerRadius(double radius) async {
    _cornerRadius = radius;
    _syncStaticValues();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_prefCornerRadiusKey, radius);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    if (mode == ThemeMode.light && _selectedThemeIndex != 4) {
      _selectedThemeIndex = 4;
    } else if (mode == ThemeMode.dark && _selectedThemeIndex == 4) {
      _selectedThemeIndex = 0;
    }
    _syncStaticValues();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefThemeModeKey, mode.name);
    await prefs.setInt(_prefThemeKey, _selectedThemeIndex);
  }

  ThemeData _buildThemeDataForPreset(ThemePreset theme, bool isLight) {
    final accent = currentColorPreset;
    final brightness = isLight ? Brightness.light : Brightness.dark;
    final primaryTxt =
        isLight ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final secondaryTxt =
        isLight ? const Color(0xFF475569) : accent.primaryLight;
    final mutedTxt =
        isLight ? const Color(0xFF64748B) : const Color(0xFF8E96A4);
    final surfaceLight = isLight
        ? const Color(0xFFE2E8F0)
        : (Color.lerp(theme.surface, Colors.white, 0.08) ??
            const Color(0xFF3E434E));
    final navBarBg =
        isLight ? const Color(0xF0FFFFFF) : theme.surface.withValues(alpha: 0.88);
    final primaryAccent =
        Color.lerp(accent.primaryLight, Colors.white, 0.15) ??
            accent.primaryLight;

    final extension = AppThemeColors(
      background: theme.background,
      surface: theme.surface,
      surfaceLight: surfaceLight,
      cardBg: theme.cardBg,
      glassBorder: theme.glassBorder,
      navBarBg: navBarBg,
      primary: accent.primary,
      primaryLight: accent.primaryLight,
      primaryAccent: primaryAccent,
      secondary: accent.primaryLight,
      textPrimary: primaryTxt,
      textSecondary: secondaryTxt,
      textMuted: mutedTxt,
      isLight: isLight,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: theme.background,
      primaryColor: accent.primary,
      extensions: [extension],
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: accent.primary,
        onPrimary: Colors.white,
        secondary: accent.primaryLight,
        onSecondary: Colors.white,
        surface: theme.surface,
        onSurface: primaryTxt,
        error: AppColors.danger,
        onError: Colors.white,
      ),
      textTheme: (isLight
              ? GoogleFonts.interTextTheme()
              : GoogleFonts.interTextTheme(ThemeData.dark().textTheme))
          .copyWith(
        displayLarge: GoogleFonts.outfit(
          color: primaryTxt,
          fontWeight: FontWeight.bold,
          fontSize: 26,
        ),
        titleLarge: GoogleFonts.outfit(
          color: primaryTxt,
          fontWeight: FontWeight.w600,
          fontSize: 18,
        ),
        titleMedium: GoogleFonts.inter(
          color: primaryTxt,
          fontWeight: FontWeight.w500,
          fontSize: 15,
        ),
        bodyLarge: GoogleFonts.inter(
          color: primaryTxt,
          fontSize: 14,
        ),
        bodyMedium: GoogleFonts.inter(
          color: secondaryTxt,
          fontSize: 12,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: theme.surface,
        foregroundColor: primaryTxt,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: 50,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: isLight ? Brightness.dark : Brightness.light,
        ),
        titleTextStyle: GoogleFonts.outfit(
          color: primaryTxt,
          fontSize: 17,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.2,
        ),
        iconTheme: IconThemeData(
          color: primaryTxt,
          size: 18,
        ),
        actionsIconTheme: IconThemeData(
          color: primaryTxt,
          size: 18,
        ),
      ),
      cardTheme: CardThemeData(
        color: theme.cardBg,
        elevation: isLight ? 1 : 2,
        shadowColor: isLight ? Colors.black12 : Colors.black26,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_cornerRadius),
          side: BorderSide(color: theme.glassBorder, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: theme.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: TextStyle(color: mutedTxt, fontSize: 13),
        labelStyle: TextStyle(color: secondaryTxt, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius:
              BorderRadius.circular(_cornerRadius > 12 ? 10 : _cornerRadius),
          borderSide: BorderSide(color: theme.glassBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius:
              BorderRadius.circular(_cornerRadius > 12 ? 10 : _cornerRadius),
          borderSide: BorderSide(color: theme.glassBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius:
              BorderRadius.circular(_cornerRadius > 12 ? 10 : _cornerRadius),
          borderSide: BorderSide(color: accent.primaryLight, width: 1.5),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: theme.surface,
        selectedItemColor: accent.primaryLight,
        unselectedItemColor: mutedTxt,
        type: BottomNavigationBarType.fixed,
        elevation: 8,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: theme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_cornerRadius + 4),
          side: BorderSide(color: theme.glassBorder),
        ),
      ),
    );
  }

  ThemeData get lightThemeData => _buildThemeDataForPreset(themes[4], true);

  ThemeData get darkThemeData => _buildThemeDataForPreset(
        _selectedThemeIndex == 4 ? themes[0] : currentThemePreset,
        false,
      );

  ThemeData get themeData =>
      isLightTheme ? lightThemeData : darkThemeData;
}
