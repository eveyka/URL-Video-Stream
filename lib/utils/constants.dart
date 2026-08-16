import 'package:flutter/material.dart';
import '../providers/theme_provider.dart';

class AppConstants {
  static const String appName = "LinkStream";
  static const String appVersion = "1.0.0";

  // Cloud Serverless API Endpoints
  static const String cloudflareWorkerUrl = "https://link-sever.baniarohan009.workers.dev";
  static const String renderBackendUrl = "https://tv-stream-server-its3.onrender.com";
  static const String vercelServerUrl = "https://iptv-verifier-server.vercel.app";

  // Network Headers for CDN Image Loading
  static const Map<String, String> imageHeaders = {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
    'Referer': 'https://www.pornhub.com/',
  };

  // Fixed Card Sizes (Portrait vs Horizontal)
  static const double cardMaxWidth = 360.0;

  // Portrait Cards (Reels, Shorts, 9:16 Vertical Videos)
  static const double portraitCardMaxWidth = 360.0;
  static const double portraitCardMaxHeight = 460.0;
  static const double portraitCardAspectRatio = 3 / 4; // Fixed 3:4 vertical aspect ratio for portrait cards

  // Horizontal Cards (YouTube 16:9, Movies, Standard Landscape Videos)
  static const double horizontalCardMaxWidth = 360.0;
  static const double horizontalCardMaxHeight = 320.0;
  static const double horizontalCardAspectRatio = 16 / 9; // Fixed 16:9 landscape aspect ratio for horizontal cards

  // Dynamic Theme-Bound Corner Radius & Animation Control
  static double get borderRadius => ThemeProvider.currentCornerRadius;
  static bool get enableAnimations => ThemeProvider.currentEnableAnimations;

  // Categories (Includes all YouTube categories & standard video presets)
  static const List<String> categories = [
    "All",
    "Albums",
    "Movies",
    "Film & Animation",
    "Music",
    "Sports",
    "Gaming",
    "Entertainment",
    "Comedy",
    "News & Politics",
    "Educational",
    "Science & Technology",
    "People & Blogs",
    "Autos & Vehicles",
    "Pets & Animals",
    "Travel & Events",
    "Howto & Style",
    "Nonprofits & Activism",
    "Trailers",
    "TV Series",
    "Anime",
    "Shorts / Reels",
    "Vlogs",
    "Podcasts",
    "Beauty & Fashion",
    "Tech & Gadgets",
    "Fitness & Health",
    "Cooking & Food",
    "Documentary",
    "18+ / Adult",
    "Other"
  ];
}

class AppColors {
  // Dynamic Background & Surfaces
  static Color get background => ThemeProvider.currentBackground;
  static Color get surface => ThemeProvider.currentSurface;
  static Color get surfaceLight => ThemeProvider.currentSurfaceLight;
  static Color get cardBg => ThemeProvider.currentCardBg;
  static Color get glassBorder => ThemeProvider.currentGlassBorder;

  // Floating Bar & Glassmorphism Surfaces
  static Color get navBarBg => ThemeProvider.currentNavBarBg;
  static const Color glassSurface = Color(0x26FFFFFF); // Ultra translucent glass surface

  // Dynamic Accent Palette
  static Color get primary => ThemeProvider.currentPrimary;
  static Color get primaryLight => ThemeProvider.currentPrimaryLight;
  static Color get primaryAccent => ThemeProvider.currentPrimaryAccent;
  
  static Color get secondary => ThemeProvider.currentSecondary;
  static const Color success = Color(0xFF10B981);      // Emerald Green
  static const Color warning = Color(0xFFF59E0B);      // Amber
  static const Color danger = Color(0xFFEF4444);       // Coral Red

  // Aliases for smooth compatibility
  static const Color accentPink = Color(0xFFEF4444);
  static const Color successGreen = Color(0xFF10B981);
  static const Color warningYellow = Color(0xFFF59E0B);

  // Dynamic Text Colors
  static Color get textPrimary => ThemeProvider.currentTextPrimary;
  static Color get textSecondary => ThemeProvider.currentTextSecondary;
  static Color get textMuted => ThemeProvider.currentTextMuted;

  // Dynamic Gradients
  static LinearGradient get primaryGradient => LinearGradient(
    colors: [ThemeProvider.currentPrimary, ThemeProvider.currentPrimaryLight],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static LinearGradient get cardGradient => LinearGradient(
    colors: [ThemeProvider.currentSurface, ThemeProvider.currentBackground],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static LinearGradient get activeTabGradient => LinearGradient(
    colors: [ThemeProvider.currentPrimary, ThemeProvider.currentPrimaryLight],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static const LinearGradient extractBadgeGradient = LinearGradient(
    colors: [Color(0xFF059669), Color(0xFF10B981)],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static const LinearGradient imageScrimGradient = LinearGradient(
    colors: [Colors.transparent, Color(0x99000000), Color(0xE6000000)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  // Modern Box Shadows
  static List<BoxShadow> get glassShadow => [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.25),
      blurRadius: 16,
      spreadRadius: 0,
      offset: const Offset(0, 8),
    ),
  ];

  static List<BoxShadow> get glowShadow => [
    BoxShadow(
      color: ThemeProvider.currentPrimary.withValues(alpha: 0.35),
      blurRadius: 12,
      spreadRadius: 1,
      offset: const Offset(0, 4),
    ),
  ];
}
