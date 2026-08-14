import 'package:flutter/material.dart';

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

  static const double borderRadius = 14.0;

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
  // Custom Dark Palette (#26282B, #353941, #5F85DB, #90B8F8)
  static const Color background = Color(0xFF1E2024); // Dark Background
  static const Color surface = Color(0xFF2E323A);    // Card / Surface Color
  static const Color surfaceLight = Color(0xFF3E434E); // Highlight Surface / Border
  static const Color cardBg = Color(0xFF2E323A);
  static const Color glassBorder = Color(0x33F8FAFC); // Subtle Glass Border Overlay

  // Floating Bar & Glassmorphism Surfaces
  static const Color navBarBg = Color(0xD926282B);     // Frosted Glass Nav Background
  static const Color glassSurface = Color(0x26FFFFFF);  // Ultra translucent glass surface

  // Periwinkle & Light Blue Accent Palette
  static const Color primary = Color(0xFF5F85DB);      // Periwinkle Primary Accent
  static const Color primaryLight = Color(0xFF90B8F8); // Soft Light Blue
  static const Color primaryAccent = Color(0xFFA5C4F9); // Light Highlight Blue
  
  static const Color secondary = Color(0xFF90B8F8);    // Clean Light Blue
  static const Color success = Color(0xFF10B981);      // Emerald Green
  static const Color warning = Color(0xFFF59E0B);      // Amber
  static const Color danger = Color(0xFFEF4444);       // Coral Red

  // Aliases for smooth compatibility
  static const Color accentPink = Color(0xFFEF4444);
  static const Color successGreen = Color(0xFF10B981);
  static const Color warningYellow = Color(0xFFF59E0B);

  // Text Colors
  static const Color textPrimary = Color(0xFFF8FAFC);  // Crisp White/Slate 50
  static const Color textSecondary = Color(0xFF90B8F8); // Soft Blue Accent Text
  static const Color textMuted = Color(0xFF8E96A4);     // Muted Slate Text

  // Standard Gradients
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF5F85DB), Color(0xFF90B8F8)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient cardGradient = LinearGradient(
    colors: [Color(0xFF323640), Color(0xFF26282B)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient activeTabGradient = LinearGradient(
    colors: [Color(0xFF5F85DB), Color(0xFF7B9EFA)],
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
  static List<BoxShadow> glassShadow = [
    BoxShadow(
      color: Colors.black.withOpacity(0.25),
      blurRadius: 16,
      spreadRadius: 0,
      offset: const Offset(0, 8),
    ),
  ];

  static List<BoxShadow> glowShadow = [
    BoxShadow(
      color: const Color(0xFF5F85DB).withOpacity(0.35),
      blurRadius: 12,
      spreadRadius: 1,
      offset: const Offset(0, 4),
    ),
  ];
}
