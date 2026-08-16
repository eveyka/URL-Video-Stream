import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import '../../models/link_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/link_provider.dart';
import '../../services/duplicate_detector_service.dart';
import '../../services/url_extractor_service.dart';
import '../../services/playback_settings_service.dart';
import '../../utils/constants.dart';
import '../../widgets/duplicate_video_dialog.dart';
import 'video_player_screen.dart';

class RecentStreamItem {
  final String url;
  final String title;
  final String thumbnailUrl;
  final String category;
  final DateTime timestamp;

  RecentStreamItem({
    required this.url,
    required this.title,
    required this.thumbnailUrl,
    required this.category,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'url': url,
        'title': title,
        'thumbnailUrl': thumbnailUrl,
        'category': category,
        'timestamp': timestamp.toIso8601String(),
      };

  factory RecentStreamItem.fromJson(Map<String, dynamic> json) => RecentStreamItem(
        url: json['url'] ?? '',
        title: json['title'] ?? '',
        thumbnailUrl: json['thumbnailUrl'] ?? '',
        category: json['category'] ?? 'Video Stream',
        timestamp: DateTime.tryParse(json['timestamp'] ?? '') ?? DateTime.now(),
      );
}

class PlayByUrlScreen extends StatefulWidget {
  const PlayByUrlScreen({super.key});

  @override
  State<PlayByUrlScreen> createState() => _PlayByUrlScreenState();
}

class _PlayByUrlScreenState extends State<PlayByUrlScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _urlController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  bool _isLoading = false;
  bool _isSaving = false;
  String? _errorMessage;

  // Persisted Recent Stream Links with Thumbnails & Titles
  final List<RecentStreamItem> _recentItems = [];

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _loadRecentStreamItems();
  }

  @override
  void dispose() {
    _urlController.dispose();
    _focusNode.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _loadRecentStreamItems() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = prefs.getStringList('key_recent_play_urls');
      if (jsonList != null && jsonList.isNotEmpty) {
        setState(() {
          _recentItems.clear();
          for (final str in jsonList) {
            try {
              final Map<String, dynamic> map = jsonDecode(str);
              _recentItems.add(RecentStreamItem.fromJson(map));
            } catch (_) {}
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _saveRecentStreamItems() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final strList = _recentItems.map((item) => jsonEncode(item.toJson())).toList();
      await prefs.setStringList('key_recent_play_urls', strList);
    } catch (_) {}
  }

  void _addRecentStreamItem(String url, {String? title, String? thumbnailUrl, String? category}) {
    final ytId = YoutubePlayer.convertUrlToId(url);
    final defaultThumb = (thumbnailUrl != null && thumbnailUrl.isNotEmpty)
        ? thumbnailUrl
        : (ytId != null && ytId.isNotEmpty
            ? 'https://img.youtube.com/vi/$ytId/hqdefault.jpg'
            : '');

    final cleanTitle = (title != null && title.isNotEmpty) ? title : _cleanUrlForTitle(url);
    final cat = (category != null && category.isNotEmpty)
        ? category
        : (ytId != null ? 'YouTube' : 'Web Stream');

    // Deduplicate
    _recentItems.removeWhere((item) => item.url.toLowerCase() == url.toLowerCase());

    _recentItems.insert(
      0,
      RecentStreamItem(
        url: url,
        title: cleanTitle,
        thumbnailUrl: defaultThumb,
        category: cat,
        timestamp: DateTime.now(),
      ),
    );

    if (_recentItems.length > 8) {
      _recentItems.removeLast();
    }

    _saveRecentStreamItems();
    if (mounted) setState(() {});

    // Enrich metadata in background if thumbnail or title is basic
    if (defaultThumb.isEmpty || title == null) {
      UrlExtractorService.extractMediaUrl(url).then((extraction) {
        if (!mounted) return;
        final idx = _recentItems.indexWhere((item) => item.url.toLowerCase() == url.toLowerCase());
        if (idx != -1) {
          final old = _recentItems[idx];
          final enrichedTitle = (extraction.title != null && extraction.title!.isNotEmpty) ? extraction.title! : old.title;
          final enrichedThumb = (extraction.thumbnailUrl != null && extraction.thumbnailUrl!.isNotEmpty) ? extraction.thumbnailUrl! : old.thumbnailUrl;
          final enrichedCat = (extraction.category != null && extraction.category!.isNotEmpty) ? extraction.category! : old.category;

          _recentItems[idx] = RecentStreamItem(
            url: old.url,
            title: enrichedTitle,
            thumbnailUrl: enrichedThumb,
            category: enrichedCat,
            timestamp: old.timestamp,
          );
          _saveRecentStreamItems();
          setState(() {});
        }
      }).catchError((_) {});
    }
  }

  String? _extractUrl(String text) {
    final regExp = RegExp(r'(https?://[^\s]+)');
    final match = regExp.firstMatch(text.trim());
    return match?.group(0)?.trim();
  }

  /// Direct Temporary Playback — Auto-Saves to database if user enabled setting
  Future<void> _playUrl([String? overrideUrl]) async {
    final rawInput = overrideUrl ?? _urlController.text.trim();
    if (rawInput.isEmpty) {
      setState(() => _errorMessage = "Please paste or enter a video URL first.");
      return;
    }

    final url = _extractUrl(rawInput) ?? rawInput;

    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      setState(() =>
          _errorMessage = "Invalid URL. Make sure it starts with https://");
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    _focusNode.unfocus();

    final user = context.read<AuthProvider>().userModel;

    // Track in recent stream list with thumbnail & title
    _addRecentStreamItem(url);

    String cleanOriginalUrl = url;
    final ytId = YoutubePlayer.convertUrlToId(url);
    if (ytId != null && ytId.isNotEmpty) {
      cleanOriginalUrl = "https://www.youtube.com/watch?v=$ytId";
    }

    final tempLink = LinkModel(
      id: 'url_play_${DateTime.now().millisecondsSinceEpoch}',
      userId: user.uid,
      userName: user.displayName.isNotEmpty ? user.displayName : 'Guest User',
      userAvatar: user.photoUrl,
      title: _cleanUrlForTitle(cleanOriginalUrl),
      originalUrl: cleanOriginalUrl,
      isPublic: false,
      createdAt: DateTime.now(),
    );

    // If Auto-Save Played Links setting is ON, save to database with chosen privacy mode
    if (PlaybackSettingsService.autoSavePlayedLinks) {
      final isPublic = PlaybackSettingsService.autoSavePrivacyIsPublic;
      final linkProvider = context.read<LinkProvider>();

      if (!linkProvider.isUrlAlreadySaved(cleanOriginalUrl)) {
        UrlExtractorService.extractMediaUrl(cleanOriginalUrl).then((extraction) {
          final autoSavedLink = LinkModel(
            id: 'auto_play_${DateTime.now().millisecondsSinceEpoch}',
            userId: user.uid,
            userName: user.displayName.isNotEmpty ? user.displayName : 'User',
            userAvatar: user.photoUrl,
            title: (extraction.title != null && extraction.title!.isNotEmpty)
                ? extraction.title!
                : _cleanUrlForTitle(cleanOriginalUrl),
            originalUrl: cleanOriginalUrl,
            extractedMp4Url: extraction.extractedMp4Url,
            thumbnailUrl: extraction.thumbnailUrl ?? '',
            category: (extraction.category != null && extraction.category!.isNotEmpty)
                ? extraction.category!
                : 'Play History',
            isPublic: isPublic,
            createdAt: DateTime.now(),
          );
          linkProvider.addLink(autoSavedLink);
        }).catchError((_) {
          final fallbackLink = tempLink.copyWith(
            isPublic: isPublic,
            category: 'Play History',
          );
          linkProvider.addLink(fallbackLink);
        });
      }
    }

    if (!mounted) return;
    setState(() => _isLoading = false);

    // Launch player
    Navigator.push(
      context,
      VideoPlayerScreen.route(link: tempLink, isTempPlayback: true),
    );
  }

  /// Explicit Save Action — ALWAYS saves as PRIVATE (isPublic: false) by default
  Future<void> _saveUrlToLibrary([String? overrideUrl]) async {
    final rawInput = overrideUrl ?? _urlController.text.trim();
    if (rawInput.isEmpty) {
      setState(() => _errorMessage = "Please paste or enter a video URL first.");
      return;
    }

    final url = _extractUrl(rawInput) ?? rawInput;
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      setState(() =>
          _errorMessage = "Invalid URL. Make sure it starts with https://");
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    _focusNode.unfocus();

    try {
      final duplicateMatch = await DuplicateDetectorService.detectDuplicate(
        context,
        url,
      );

      if (duplicateMatch != null && mounted) {
        final proceed = await DuplicateVideoDialog.show(
          context,
          match: duplicateMatch,
          inputUrl: url,
        );
        if (!proceed) {
          setState(() => _isSaving = false);
          return;
        }
      }

      if (!mounted) return;
      final user = context.read<AuthProvider>().userModel;
      final linkProvider = context.read<LinkProvider>();

      final extraction = await UrlExtractorService.extractMediaUrl(url);

      final newLink = LinkModel(
        id: 'saved_url_${DateTime.now().millisecondsSinceEpoch}',
        userId: user.uid,
        userName: user.displayName,
        userAvatar: user.photoUrl,
        title: (extraction.title != null && extraction.title!.isNotEmpty)
            ? extraction.title!
            : _cleanUrlForTitle(url),
        originalUrl: url,
        extractedMp4Url: extraction.extractedMp4Url,
        thumbnailUrl: extraction.thumbnailUrl ?? '',
        category: extraction.category ?? "Other",
        isPublic: false, // Default: ALWAYS Private
        createdAt: DateTime.now(),
      );

      final success = await linkProvider.addLink(newLink);

      // Save to recent stream list
      _addRecentStreamItem(
        url,
        title: newLink.title,
        thumbnailUrl: newLink.thumbnailUrl,
        category: newLink.category,
      );

      if (!mounted) return;
      setState(() => _isSaving = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? "🔒 Saved to your Private Library!"
                : "❌ Failed to save link. Please try again.",
          ),
          backgroundColor: success ? AppColors.success : AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
    }
  }

  String _cleanUrlForTitle(String url) {
    try {
      final uri = Uri.parse(url);
      return uri.host.replaceAll('www.', '');
    } catch (_) {
      return 'Video Playback';
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null && data!.text!.isNotEmpty) {
      setState(() {
        _urlController.text = data.text!.trim();
        _errorMessage = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          // 🌌 Ambient Glowing Backdrops
          Positioned(
            top: -90,
            left: -70,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.primary.withValues(alpha: 0.3),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -110,
            right: -80,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.secondary.withValues(alpha: 0.22),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // 📱 Main Body
          SafeArea(
            child: Column(
              children: [
                // ── App Bar Header ──────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Row(
                    children: [
                      InkWell(
                        onTap: () => Navigator.pop(context),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceLight.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.glassBorder),
                          ),
                          child: Icon(
                            Icons.arrow_back_rounded,
                            color: AppColors.textPrimary,
                            size: 20,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Text(
                                  "Play Instant & Stream",
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppColors.secondary.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: AppColors.secondary.withValues(alpha: 0.4)),
                                  ),
                                  child: Text(
                                    "INSTANT",
                                    style: TextStyle(
                                      color: AppColors.secondary,
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              "Paste any video link to play or save privately",
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ── Hero Animated Banner ───────────────────────────
                        Center(
                          child: AnimatedBuilder(
                            animation: _pulseAnimation,
                            builder: (context, child) => Transform.scale(
                              scale: _pulseAnimation.value,
                              child: child,
                            ),
                            child: Image.asset(
                              'assets/images/image.png',
                              width: 88,
                              height: 88,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),

                        const SizedBox(height: 20),

                        // ── URL Input Card ─────────────────────────────────
                        ClipRRect(
                          borderRadius: BorderRadius.circular(22),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                            child: Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: AppColors.cardBg.withValues(alpha: 0.85),
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                  color: AppColors.primaryLight.withValues(alpha: 0.4),
                                  width: 1.2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.35),
                                    blurRadius: 24,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(Icons.link_rounded,
                                          color: AppColors.secondary, size: 20),
                                      const SizedBox(width: 8),
                                      Text(
                                        "Enter Stream URL",
                                        style: TextStyle(
                                          color: AppColors.textPrimary,
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const Spacer(),
                                      // 1-Tap Paste Button
                                      ElevatedButton.icon(
                                        onPressed: _pasteFromClipboard,
                                        icon: const Icon(Icons.content_paste_rounded, size: 13),
                                        label: const Text("Paste"),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.secondary.withValues(alpha: 0.18),
                                          foregroundColor: AppColors.secondary,
                                          elevation: 0,
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                          minimumSize: Size.zero,
                                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(10),
                                            side: BorderSide(
                                              color: AppColors.secondary.withValues(alpha: 0.4),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),

                                  // Text Field
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    decoration: BoxDecoration(
                                      color: AppColors.background.withValues(alpha: 0.7),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: _errorMessage != null
                                            ? AppColors.danger.withValues(alpha: 0.7)
                                            : AppColors.glassBorder,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: TextField(
                                            controller: _urlController,
                                            focusNode: _focusNode,
                                            style: TextStyle(
                                              color: AppColors.textPrimary,
                                              fontSize: 13.5,
                                            ),
                                            decoration: InputDecoration(
                                              hintText: "https://youtube.com/... or mp4/eporner link",
                                              hintStyle: TextStyle(
                                                color: AppColors.textMuted,
                                                fontSize: 13,
                                              ),
                                              border: InputBorder.none,
                                              contentPadding: EdgeInsets.symmetric(
                                                  horizontal: 16, vertical: 14),
                                            ),
                                            keyboardType: TextInputType.url,
                                            textInputAction: TextInputAction.go,
                                            onSubmitted: (_) => _playUrl(),
                                            onChanged: (_) {
                                              if (_errorMessage != null) {
                                                setState(() => _errorMessage = null);
                                              }
                                            },
                                          ),
                                        ),
                                        if (_urlController.text.isNotEmpty)
                                          IconButton(
                                            icon: Icon(Icons.clear_rounded,
                                                color: AppColors.textMuted, size: 18),
                                            onPressed: () => setState(() {
                                              _urlController.clear();
                                              _errorMessage = null;
                                            }),
                                          ),
                                      ],
                                    ),
                                  ),

                                  // Error message
                                  if (_errorMessage != null) ...[
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Icon(Icons.error_outline_rounded,
                                            color: AppColors.danger, size: 14),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            _errorMessage!,
                                            style: TextStyle(
                                              color: AppColors.danger,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],

                                  const SizedBox(height: 16),

                                  // 🔘 Action Buttons Row: [Play Instant] & [Save Link (Private)]
                                  Row(
                                    children: [
                                      // 1. Instant Play Button
                                      Expanded(
                                        flex: 6,
                                        child: ElevatedButton.icon(
                                          onPressed: _isLoading ? null : () => _playUrl(),
                                          icon: _isLoading
                                              ? const SizedBox(
                                                  width: 18,
                                                  height: 18,
                                                  child: CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    color: Colors.white,
                                                  ),
                                                )
                                              : const Icon(Icons.play_arrow_rounded, size: 22),
                                          label: Text(
                                            _isLoading ? "Buffering..." : "Play Instant",
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: AppColors.primary,
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(vertical: 14),
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(14),
                                            ),
                                            elevation: 4,
                                            shadowColor: AppColors.primary.withValues(alpha: 0.4),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),

                                      // 2. Private Save Button
                                      Expanded(
                                        flex: 5,
                                        child: OutlinedButton.icon(
                                          onPressed: _isSaving ? null : () => _saveUrlToLibrary(),
                                          icon: _isSaving
                                              ? SizedBox(
                                                  width: 16,
                                                  height: 16,
                                                  child: CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    color: AppColors.secondary,
                                                  ),
                                                )
                                              : const Icon(Icons.lock_outline_rounded, size: 18),
                                          label: Text(
                                            _isSaving ? "Saving..." : "Save Private",
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: AppColors.secondary,
                                            side: BorderSide(
                                              color: AppColors.secondary.withValues(alpha: 0.6),
                                            ),
                                            padding: const EdgeInsets.symmetric(vertical: 14),
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(14),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 20),

                        // ── Supported Sources Grid ─────────────────────────
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.surface.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.glassBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.video_library_rounded,
                                      color: AppColors.secondary, size: 16),
                                  SizedBox(width: 6),
                                  Text(
                                    "Supported Formats",
                                    style: TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  _buildFormatChip("YouTube", Icons.play_circle_filled, Colors.red),
                                  _buildFormatChip("Instagram / Reels", Icons.camera_alt_rounded, const Color(0xFFE1306C)),
                                  _buildFormatChip("MP4 / M3U8", Icons.movie_rounded, AppColors.success),
                                  _buildFormatChip("Eporner / 18+", Icons.explicit_rounded, AppColors.warningYellow),
                                  _buildFormatChip("Live IPTV", Icons.live_tv_rounded, const Color(0xFFEC4899)),
                                ],
                              ),
                            ],
                          ),
                        ),

                        // ── Rich Recent Stream Links with Thumbnails & Titles ─────────
                        if (_recentItems.isNotEmpty) ...[
                          const SizedBox(height: 22),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                "Recent Stream Links",
                                style: TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              TextButton(
                                onPressed: () {
                                  setState(() => _recentItems.clear());
                                  _saveRecentStreamItems();
                                },
                                child: Text("Clear All", style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ..._recentItems.map((item) => _buildRecentStreamCard(item)),
                        ],

                        const SizedBox(height: 30),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentStreamCard(RecentStreamItem item) {
    final hostName = _cleanUrlForTitle(item.url);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.glassBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            // 📸 Thumbnail Image Preview
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: 64,
                height: 64,
                color: Colors.black45,
                child: item.thumbnailUrl.isNotEmpty
                    ? Image.network(
                        item.thumbnailUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => _buildFallbackThumbIcon(item.category),
                      )
                    : _buildFallbackThumbIcon(item.category),
              ),
            ),
            const SizedBox(width: 12),

            // 📝 Title, Category Tag & Host
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          item.category,
                          style: TextStyle(
                            color: AppColors.primaryLight,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          hostName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // 🔘 Action Buttons: [Save Private] & [Play Instant]
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: Icon(Icons.lock_outline_rounded, color: AppColors.secondary, size: 20),
                  tooltip: "Save to Private Library",
                  onPressed: () => _saveUrlToLibrary(item.url),
                ),
                IconButton(
                  icon: Icon(Icons.play_circle_fill_rounded, color: AppColors.primaryLight, size: 28),
                  tooltip: "Play Instant",
                  onPressed: () => _playUrl(item.url),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFallbackThumbIcon(String category) {
    IconData icon = Icons.movie_outlined;
    if (category.contains("YouTube")) icon = Icons.play_circle_filled;
    if (category.contains("18+")) icon = Icons.explicit_rounded;

    return Center(
      child: Icon(icon, color: AppColors.primaryLight.withValues(alpha: 0.7), size: 26),
    );
  }

  Widget _buildFormatChip(String label, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 13),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}