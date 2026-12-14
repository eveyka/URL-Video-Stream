import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../utils/constants.dart';
import '../../widgets/in_app_notification.dart';
import '../main_layout_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late final PageController _pageController;
  Timer? _autoSlideTimer;
  int _currentFeatureIndex = 0;

  final List<Map<String, dynamic>> _features = [
    {
      'icon': Icons.bolt_rounded,
      'color': AppColors.secondary,
      'gradient': const LinearGradient(colors: [Color(0xFF06B6D4), Color(0xFF3B82F6)]),
      'title': "Smart MP4 Stream Extractor",
      'subtitle': "Paste YouTube, Instagram Reels, Pinterest, HotPic or MP4 links to auto-sniff direct video streams.",
      'chips': ["⚡ Auto MP4 Sniffer", "🔥 Multi-Host Support", "🚀 Instant Stream"],
    },
    {
      'icon': Icons.play_circle_fill_rounded,
      'color': AppColors.primaryLight,
      'gradient': const LinearGradient(colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)]),
      'title': "Built-In Ultra Video Player",
      'subtitle': "Stream saved links directly with background audio, quality switching, speed control & subtitles.",
      'chips': ["🎬 Fullscreen Player", "⚡ Speed 0.5x-2.0x", "🔊 Background Play"],
    },
    {
      'icon': Icons.live_tv_rounded,
      'color': const Color(0xFFEC4899),
      'gradient': const LinearGradient(colors: [Color(0xFFEC4899), Color(0xFFF43F5E)]),
      'title': "Live IPTV & Online TV",
      'subtitle': "Access 100+ live IPTV channels, news & sports feeds with real-time stream status verification.",
      'chips': ["📺 100+ Live Channels", "⚡ M3U Playlist", "🔥 Realtime Verification"],
    },
    {
      'icon': Icons.lock_rounded,
      'color': AppColors.successGreen,
      'gradient': const LinearGradient(colors: [Color(0xFF10B981), Color(0xFF059669)]),
      'title': "Cloud Sync & Secret Vault",
      'subtitle': "Keep your personal video links secure with PIN & biometric lock, plus cloud backup across devices.",
      'chips': ["🔒 Encrypted Vault", "☁️ Firestore Sync", "📁 Tag Manager"],
    },
  ];

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _startAutoSlide();
  }

  void _startAutoSlide() {
    _autoSlideTimer?.cancel();
    _autoSlideTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (!mounted) return;
      if (_pageController.hasClients) {
        final nextPage = (_currentFeatureIndex + 1) % _features.length;
        _pageController.animateToPage(
          nextPage,
          duration: const Duration(milliseconds: 600),
          curve: Curves.fastOutSlowIn,
        );
      }
    });
  }

  @override
  void dispose() {
    _autoSlideTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _handleGoogleSignIn(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final success = await auth.signInWithGoogle();

    if (success && context.mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const MainLayoutScreen()),
      );
    } else if (auth.errorMessage != null && context.mounted) {
      InAppNotification.show(
        context,
        message: "Auth notice: ${auth.errorMessage}",
        type: NotificationType.info,
      );
    }
  }

  Future<void> _handleGuestSignIn(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final success = await auth.loginAsGuest();
    if (success && context.mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const MainLayoutScreen()),
      );
    } else if (auth.errorMessage != null && context.mounted) {
      InAppNotification.show(
        context,
        message: "Guest login failed: ${auth.errorMessage}",
        type: NotificationType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          // 🌌 Ambient Glowing Background Orbs
          Positioned(
            top: -90,
            left: -80,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.35),
                    blurRadius: 110,
                    spreadRadius: 40,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: -100,
            right: -90,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.secondary.withValues(alpha: 0.3),
                    blurRadius: 120,
                    spreadRadius: 40,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: size.height * 0.4,
            right: -60,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFEC4899).withValues(alpha: 0.2),
                    blurRadius: 90,
                    spreadRadius: 20,
                  ),
                ],
              ),
            ),
          ),

          // 📱 Main Body Scroll Content
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // ✨ Top Version Pill Badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceLight.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.glassBorder),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.auto_awesome_rounded, size: 14, color: AppColors.secondary),
                          SizedBox(width: 6),
                          Text(
                            "NEXT-GEN LINK & STREAM SAVER",
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    Image.asset(
                      'assets/images/image.png',
                      width: 90,
                      height: 90,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(height: 16),

                    // 🏷️ App Title & Subtitle
                    Text(
                      AppConstants.appName,
                      style: Theme.of(context).textTheme.displayLarge?.copyWith(
                            letterSpacing: 0.8,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      "Extract Stream Links • Watch In-App • Live IPTV",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // 🎠 Interactive Feature Showcase Carousel
                    Container(
                      height: 210,
                      decoration: BoxDecoration(
                        color: AppColors.cardBg.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.glassBorder.withValues(alpha: 0.8)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.25),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                          child: PageView.builder(
                            controller: _pageController,
                            onPageChanged: (index) {
                              setState(() {
                                _currentFeatureIndex = index;
                              });
                            },
                            itemCount: _features.length,
                            itemBuilder: (context, index) {
                              final item = _features[index];
                              return Padding(
                                padding: const EdgeInsets.all(20.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            gradient: item['gradient'] as LinearGradient,
                                            borderRadius: BorderRadius.circular(14),
                                            boxShadow: [
                                              BoxShadow(
                                                color: (item['color'] as Color).withValues(alpha: 0.4),
                                                blurRadius: 12,
                                                offset: const Offset(0, 4),
                                              ),
                                            ],
                                          ),
                                          child: Icon(
                                            item['icon'] as IconData,
                                            color: Colors.white,
                                            size: 24,
                                          ),
                                        ),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                item['title'] as String,
                                                style: TextStyle(
                                                  color: AppColors.textPrimary,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 16,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                "FEATURE ${index + 1} OF ${_features.length}",
                                                style: TextStyle(
                                                  color: item['color'] as Color,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                  letterSpacing: 0.8,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      item['subtitle'] as String,
                                      style: TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 12.5,
                                        height: 1.35,
                                      ),
                                    ),
                                    const Spacer(),
                                    // 🏷️ Feature Highlight Chips
                                    SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: Row(
                                        children: (item['chips'] as List<String>).map((chip) {
                                          return Container(
                                            margin: const EdgeInsets.only(right: 8),
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: (item['color'] as Color).withValues(alpha: 0.15),
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(
                                                color: (item['color'] as Color).withValues(alpha: 0.3),
                                              ),
                                            ),
                                            child: Text(
                                              chip,
                                              style: TextStyle(
                                                color: item['color'] as Color,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // 🔘 Page Indicator Dots
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(_features.length, (index) {
                        final isActive = _currentFeatureIndex == index;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: isActive ? 24 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: isActive
                                ? AppColors.secondary
                                : AppColors.surfaceLight.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(4),
                            boxShadow: isActive
                                ? [
                                    BoxShadow(
                                      color: AppColors.secondary.withValues(alpha: 0.5),
                                      blurRadius: 8,
                                    ),
                                  ]
                                : [],
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 28),

                    // 🔑 Google Sign-In Button
                    ElevatedButton(
                      onPressed: authProvider.isLoading ? null : () => _handleGoogleSignIn(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.black87,
                        minimumSize: const Size(double.infinity, 54),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 6,
                        shadowColor: AppColors.primary.withValues(alpha: 0.3),
                      ),
                      child: authProvider.isLoading
                          ? SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: AppColors.primary,
                              ),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: const [
                                Icon(Icons.g_mobiledata_rounded, size: 28, color: Colors.blue),
                                SizedBox(width: 12),
                                Text(
                                  "Sign in with Google",
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                              ],
                            ),
                    ),
                    const SizedBox(height: 12),

                    // 🚀 Quick Guest Demo Login Option
                    OutlinedButton(
                      onPressed: () => _handleGuestSignIn(context),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 50),
                        side: BorderSide(color: AppColors.glassBorder.withValues(alpha: 0.9)),
                        backgroundColor: AppColors.surface.withValues(alpha: 0.5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.explore_rounded, size: 18, color: AppColors.secondary),
                          SizedBox(width: 8),
                          Text(
                            "Continue as Guest Demo",
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // 🛡️ Footer Note
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.shield_rounded, size: 14, color: AppColors.successGreen),
                        SizedBox(width: 6),
                        Text(
                          "Encrypted Link Vault • Multi-Device Cloud Sync",
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}