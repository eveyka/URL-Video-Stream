import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'home/home_feed_screen.dart';
import 'my_links/my_links_screen.dart';
import 'add_link/add_link_screen.dart';
import 'profile/profile_screen.dart';
import 'profile/sub_screens/extracted_links_screen.dart';
import '../utils/constants.dart';
import '../providers/theme_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/link_provider.dart';
import '../providers/album_provider.dart';
import '../providers/wallet_provider.dart';
import '../providers/coupon_provider.dart';
import '../providers/app_lock_provider.dart';
import '../providers/in_app_mini_player_provider.dart';
import '../models/link_model.dart';
import '../services/url_extractor_service.dart';
import '../widgets/in_app_notification.dart';
import 'player/video_player_screen.dart';
import 'player/play_by_url_screen.dart';

/// Global notifier — HomeFeedScreen sets this, MainLayoutScreen listens
final scrollBarVisible = ValueNotifier<bool>(true);

class MainLayoutScreen extends StatefulWidget {
  const MainLayoutScreen({super.key});

  @override
  State<MainLayoutScreen> createState() => _MainLayoutScreenState();
}

class _MainLayoutScreenState extends State<MainLayoutScreen> {
  int _currentIndex = 0;
  DateTime? _lastBackPressTime;
  StreamSubscription? _intentTextStreamSubscription;

  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _screens = [
      HomeFeedScreen(
        onSelectTab: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
      ),
      const ExtractedLinksScreen(),
      const AddLinkScreen(),
      const MyLinksScreen(initialTab: 0),
      const ProfileScreen(),
    ];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = context.read<AuthProvider>();
      final user = authProvider.userModel;
      context.read<LinkProvider>().loadLinks(user.uid);
      context.read<AlbumProvider>().loadAlbums(user.uid);
      context.read<WalletProvider>().loadWallet(user.uid);
      context.read<CouponProvider>().loadUserCoupons(user.uid);
      if (authProvider.isAdmin) {
        context.read<CouponProvider>().loadAdminCoupons();
      }
      _initSharingListener();
    });
  }

  @override
  void dispose() {
    _intentTextStreamSubscription?.cancel();
    super.dispose();
  }

  void _initSharingListener() {
    final user = context.read<AuthProvider>().userModel;
    if (user.uid.isEmpty) return;

    // 1. Listen for incoming shares while app is open in background/memory
    _intentTextStreamSubscription =
        ReceiveSharingIntent.instance.getMediaStream().listen((value) {
      if (value.isNotEmpty) {
        _handleSharedText(value.first.path, user.uid);
      }
    }, onError: (err) {
      debugPrint("getMediaStream error: $err");
    });

    // 2. Handle sharing intent when app is opened from closed state (cold start)
    ReceiveSharingIntent.instance.getInitialMedia().then((value) {
      if (value.isNotEmpty) {
        _handleSharedText(value.first.path, user.uid);
      }
      ReceiveSharingIntent.instance.reset();
    }).catchError((err) {
      debugPrint("getInitialMedia error: $err");
    });
  }

  String? _extractUrl(String text) {
    final regExp = RegExp(r'(https?://[^\s]+)');
    final match = regExp.firstMatch(text);
    return match?.group(0);
  }

  Future<void> _handleSharedText(String text, String userId) async {
    final cleanUrl = _extractUrl(text);
    if (cleanUrl == null || !mounted) return;

    final linkProvider = context.read<LinkProvider>();
    final authProvider = context.read<AuthProvider>();

    // Reuse already-saved link if present (avoids duplicate extraction)
    final existing = linkProvider.getExistingLink(cleanUrl);
    if (existing != null) {
      InAppNotification.show(
        context,
        title: "Opening Saved Video",
        message: "Already in your library — launching player.",
        type: NotificationType.info,
      );
      Navigator.push(context, VideoPlayerScreen.route(link: existing));
      return;
    }

    InAppNotification.show(
      context,
      title: "Preparing Shared Video ⚡",
      message: "Extracting stream & saving privately to your library...",
      type: NotificationType.info,
    );

    // Single deduplicated extraction for both player & private save
    LinkModel linkToPlay;
    try {
      final result = await UrlExtractorService.extractMediaUrl(cleanUrl);
      final title = (result.title != null && result.title!.isNotEmpty)
          ? result.title!
          : "Shared Video Link";
      final thumbnailUrl =
          (result.thumbnailUrl != null && result.thumbnailUrl!.isNotEmpty)
              ? result.thumbnailUrl!
              : "";
      final extractedUrl = (result.extractedMp4Url != null &&
              UrlExtractorService.shouldSaveExtractedUrl(result.extractedMp4Url!))
          ? result.extractedMp4Url
          : null;

      linkToPlay = LinkModel(
        id: 'share_${DateTime.now().millisecondsSinceEpoch}',
        userId: userId,
        userName: authProvider.userModel.displayName,
        userAvatar: authProvider.userModel.photoUrl,
        title: title,
        description: "Shared via LinkStream Play share sheet.",
        originalUrl: cleanUrl,
        extractedMp4Url: extractedUrl,
        thumbnailUrl: thumbnailUrl,
        category: (result.category != null && result.category!.isNotEmpty)
            ? result.category!
            : "Other",
        isPublic: false,
        duration: result.duration,
        videoUploadDate: result.videoUploadDate,
        createdAt: DateTime.now(),
      );

      final saved = await linkProvider.addLink(linkToPlay);
      if (saved && mounted) {
        InAppNotification.show(
          context,
          title: "Saved Privately",
          message: "Saved to library: $title",
          type: NotificationType.success,
        );
      }
    } catch (e) {
      debugPrint("Error extracting shared link: $e");
      linkToPlay = LinkModel(
        id: 'temp_${DateTime.now().millisecondsSinceEpoch}',
        userId: userId,
        title: "Shared Playback",
        originalUrl: cleanUrl,
        isPublic: false,
        createdAt: DateTime.now(),
      );
    }

    if (mounted) {
      Navigator.push(
        context,
        VideoPlayerScreen.route(link: linkToPlay),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final navBottom = (bottomInset > 0 ? bottomInset + 4 : 12).toDouble();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;

        if (_currentIndex != 0) {
          setState(() {
            _currentIndex = 0;
          });
          return;
        }

        final now = DateTime.now();
        if (_lastBackPressTime == null ||
            now.difference(_lastBackPressTime!) > const Duration(seconds: 2)) {
          _lastBackPressTime = now;
          InAppNotification.show(
            context,
            message: "Press back again to exit",
            type: NotificationType.info,
            duration: const Duration(seconds: 2),
          );
          return;
        }

        try {
          context.read<AppLockProvider>().lockApp();
          final miniPlayer = context.read<InAppMiniPlayerProvider>();
          if (!miniPlayer.isVisible) {
            miniPlayer.forcePauseIfInvisible();
          }
        } catch (_) {}

        SystemNavigator.pop();
      },
      child: Scaffold(
        backgroundColor: theme.backgroundColor,
        body: Stack(
        children: [
          // 1. Full-Height Screen Viewport with animated tab switching
          Positioned.fill(
            child: _AnimatedTabSwitcher(
              currentIndex: _currentIndex,
              screens: _screens,
            ),
          ),

          // 2. Scroll-Aware Floating Bottom Navigation Bar
          ValueListenableBuilder<bool>(
            valueListenable: scrollBarVisible,
            builder: (context, visible, child) {
              // Always show bottom bar when not on home tab
              final show = _currentIndex != 0 || visible;
              return AnimatedPositioned(
                duration: const Duration(milliseconds: 200),
                curve: Curves.fastEaseInToSlowEaseOut,
                left: 16,
                right: 16,
                bottom: show ? navBottom : -(80 + navBottom),
                child: child!,
              );
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(32),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.navBarBg,
                    borderRadius: BorderRadius.circular(32),
                    border: Border.all(
                      color: AppColors.glassBorder,
                      width: 1.2,
                    ),
                    boxShadow: AppColors.glassShadow,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildNavItem(
                        index: 0,
                        icon: Icons.home_outlined,
                        activeIcon: Icons.home_rounded,
                        label: "Home",
                        activeColor: AppColors.primaryLight,
                      ),
                      _buildNavItem(
                        index: 1,
                        icon: Icons.flash_on_outlined,
                        activeIcon: Icons.flash_on_rounded,
                        label: "Recent",
                        activeColor: AppColors.success,
                      ),
                      _buildNavItem(
                        index: 2,
                        icon: Icons.add_circle_outline_rounded,
                        activeIcon: Icons.add_circle_rounded,
                        label: "Add",
                        activeColor: AppColors.primaryLight,
                        isCenter: true,
                      ),
                      _buildNavItem(
                        index: 3,
                        icon: Icons.bookmark_border_rounded,
                        activeIcon: Icons.bookmark_rounded,
                        label: "Bookmarks",
                        activeColor: AppColors.primaryLight,
                      ),
                      _buildNavItem(
                        index: 4,
                        icon: Icons.person_outline_rounded,
                        activeIcon: Icons.person_rounded,
                        label: "Profile",
                        activeColor: AppColors.primaryLight,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 3. Floating "Play by URL" Button (above nav bar on right side)
          ValueListenableBuilder<bool>(
            valueListenable: scrollBarVisible,
            builder: (context, visible, _) {
              final show = _currentIndex != 0 || visible;
              return AnimatedPositioned(
                duration: const Duration(milliseconds: 200),
                curve: Curves.fastEaseInToSlowEaseOut,
                right: 20,
                bottom: show ? (navBottom + 74) : navBottom + 10,
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const PlayByUrlScreen(),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      gradient: AppColors.primaryGradient,
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: AppColors.glowShadow,
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.play_circle_rounded,
                            color: Colors.white, size: 19),
                        SizedBox(width: 7),
                        Text(
                          "Play URL",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    ),
  );
  }

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
    required Color activeColor,
    bool isCenter = false,
  }) {
    final isSelected = _currentIndex == index;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _currentIndex = index);
      },
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.symmetric(
          horizontal: isSelected ? 14 : 10,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? activeColor.withValues(alpha: 0.18)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(22),
          border: isSelected
              ? Border.all(color: activeColor.withValues(alpha: 0.4), width: 1.2)
              : Border.all(color: Colors.transparent),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedScale(
              duration: const Duration(milliseconds: 200),
              scale: isSelected ? 1.12 : 1.0,
              child: Icon(
                isSelected ? activeIcon : icon,
                size: isCenter ? 22 : 19,
                color: isSelected ? activeColor : AppColors.textMuted,
              ),
            ),
            if (isSelected) ...[
              const SizedBox(width: 6),
              AnimatedOpacity(
                duration: const Duration(milliseconds: 200),
                opacity: isSelected ? 1.0 : 0.0,
                child: Text(
                  label,
                  style: TextStyle(
                    color: activeColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.1,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Animated tab switcher — crossfade + scale between tabs
class _AnimatedTabSwitcher extends StatefulWidget {
  final int currentIndex;
  final List<Widget> screens;

  const _AnimatedTabSwitcher({
    required this.currentIndex,
    required this.screens,
  });

  @override
  State<_AnimatedTabSwitcher> createState() => _AnimatedTabSwitcherState();
}

class _AnimatedTabSwitcherState extends State<_AnimatedTabSwitcher> {
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.currentIndex;
  }

  @override
  void didUpdateWidget(_AnimatedTabSwitcher old) {
    super.didUpdateWidget(old);
    if (old.currentIndex != widget.currentIndex) {
      setState(() => _currentIndex = widget.currentIndex);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: List.generate(widget.screens.length, (i) {
        final isActive = i == _currentIndex;
        return AnimatedOpacity(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          opacity: isActive ? 1.0 : 0.0,
          child: IgnorePointer(
            ignoring: !isActive,
            child: widget.screens[i],
          ),
        );
      }),
    );
  }
}