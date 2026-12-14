import 'dart:async';
import 'dart:collection';
import 'dart:ui';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/link_model.dart';
import '../utils/constants.dart';
import '../utils/content_filter_util.dart';
import '../providers/auth_provider.dart';
import '../providers/link_provider.dart';
import '../providers/album_provider.dart';
import '../providers/theme_provider.dart';
import '../views/player/video_player_screen.dart';
import '../views/player/image_viewer_screen.dart';
import '../services/url_extractor_service.dart';
import '../services/watch_history_service.dart';
import 'fast_network_image.dart';
import 'in_app_notification.dart';

class LinkCard extends StatefulWidget {
  final LinkModel link;
  final VoidCallback? onExtractTap;
  final VoidCallback? onDeleteTap;
  final VoidCallback? onEditTap;
  final bool isOwner;
  final bool showManagementOptions;
  final bool isLocked;
  final bool isDemo;
  final VoidCallback? onLockedTap;
  final bool showDemoToggle;
  final bool isDemoSelected;
  final VoidCallback? onToggleDemo;
  final bool showSetCoverOption;
  final VoidCallback? onSetCoverTap;
  final bool showPublicPinOption;
  final bool isPublicPinned;
  final VoidCallback? onTogglePublicPin;
  // Playlist support: pass album links so VideoPlayerScreen can auto-play next
  final List<LinkModel>? playlist;
  final int playlistIndex;

  const LinkCard({
    super.key,
    required this.link,
    this.onExtractTap,
    this.onDeleteTap,
    this.onEditTap,
    this.isOwner = false,
    this.showManagementOptions = false,
    this.isLocked = false,
    this.isDemo = false,
    this.onLockedTap,
    this.showDemoToggle = false,
    this.isDemoSelected = false,
    this.onToggleDemo,
    this.showSetCoverOption = false,
    this.onSetCoverTap,
    this.showPublicPinOption = false,
    this.isPublicPinned = false,
    this.onTogglePublicPin,
    this.playlist,
    this.playlistIndex = 0,
  });

  @override
  State<LinkCard> createState() => _LinkCardState();
}

class _LinkCardState extends State<LinkCard> {
  String? _liveThumbnailUrl;
  bool _isAutoFetching = false;
  static const int _maxAspectCacheEntries = 200;
  static final LinkedHashMap<String, double> _aspectRatioCache = LinkedHashMap();

  // Throttled queue (max 2 concurrent) for auto-fetching missing thumbnails
  static int _activeExtractions = 0;
  static const int _maxConcurrentExtractions = 2;
  static final Queue<Completer<void>> _extractionWaiters = Queue<Completer<void>>();

  static Future<void> _acquireExtractionSlot() async {
    if (_activeExtractions < _maxConcurrentExtractions) {
      _activeExtractions++;
      return;
    }
    final completer = Completer<void>();
    _extractionWaiters.addLast(completer);
    await completer.future;
  }

  static void _releaseExtractionSlot() {
    if (_extractionWaiters.isNotEmpty) {
      final next = _extractionWaiters.removeFirst();
      next.complete();
    } else if (_activeExtractions > 0) {
      _activeExtractions--;
    }
  }

  static void _putAspectRatioCache(String url, double ratio) {
    if (_aspectRatioCache.containsKey(url)) {
      _aspectRatioCache.remove(url);
    } else if (_aspectRatioCache.length >= _maxAspectCacheEntries) {
      _aspectRatioCache.remove(_aspectRatioCache.keys.first);
    }
    _aspectRatioCache[url] = ratio;
  }

  void _resolveImageAspectRatio(String url) {
    if (url.isEmpty || _aspectRatioCache.containsKey(url)) return;
    try {
      // Reuse CachedNetworkImageProvider so we share FastNetworkImage's disk/memory cache
      final ImageStream stream = CachedNetworkImageProvider(
        url,
        headers: AppConstants.imageHeaders,
      ).resolve(ImageConfiguration.empty);
      late final ImageStreamListener listener;
      listener = ImageStreamListener((ImageInfo info, bool _) {
        final w = info.image.width;
        final h = info.image.height;
        if (w > 0 && h > 0) {
          _putAspectRatioCache(url, w / h);
          if (mounted) setState(() {});
        }
        stream.removeListener(listener);
      }, onError: (dynamic err, dynamic stackTrace) {
        _putAspectRatioCache(url, 16 / 9);
        stream.removeListener(listener);
      });
      stream.addListener(listener);
    } catch (_) {}
  }

  String? _initialThumbnailForLink(LinkModel link) {
    if (link.thumbnailUrl.isNotEmpty) return link.thumbnailUrl;
    if (link.isImage) {
      if (link.extractedMp4Url != null && link.extractedMp4Url!.isNotEmpty) {
        return link.extractedMp4Url;
      }
      if (link.originalUrl.isNotEmpty) return link.originalUrl;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _liveThumbnailUrl = _initialThumbnailForLink(widget.link);
    if (_liveThumbnailUrl == null || _liveThumbnailUrl!.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _autoFetchLiveThumbnail();
      });
    }
  }

  @override
  void didUpdateWidget(covariant LinkCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.link != widget.link ||
        oldWidget.link.thumbnailUrl != widget.link.thumbnailUrl ||
        oldWidget.link.title != widget.link.title ||
        oldWidget.link.duration != widget.link.duration ||
        oldWidget.link.originalUrl != widget.link.originalUrl) {
      final nextThumb = _initialThumbnailForLink(widget.link);
      _liveThumbnailUrl = nextThumb;
      if (nextThumb == null || nextThumb.isEmpty) {
        _autoFetchLiveThumbnail();
      }
    }
  }

  Future<void> _autoFetchLiveThumbnail() async {
    if (_isAutoFetching || widget.link.originalUrl.isEmpty || widget.link.isImage) return;
    _isAutoFetching = true;

    await _acquireExtractionSlot();
    try {
      if (!mounted) return;
      final result = await UrlExtractorService.extractMediaUrl(widget.link.originalUrl);
      if (!mounted) return;

      final freshThumb = result.thumbnailUrl;
      if (freshThumb != null && freshThumb.isNotEmpty) {
        final isCurrentR2 = widget.link.thumbnailUrl.contains('r2.cloudflarestorage.com') ||
            widget.link.thumbnailUrl.contains('pub-') ||
            widget.link.thumbnailUrl.contains('/r2-stream');
        final isFreshR2 = freshThumb.contains('r2.cloudflarestorage.com') ||
            freshThumb.contains('pub-') ||
            freshThumb.contains('/r2-stream');

        final finalThumb = (isCurrentR2 && !isFreshR2) ? widget.link.thumbnailUrl : freshThumb;

        setState(() {
          _liveThumbnailUrl = finalThumb;
        });

        // Only persist metadata to backend if the current user owns the link
        final currentUid = context.read<AuthProvider>().userModel.uid;
        if (currentUid.isNotEmpty && widget.link.userId == currentUid) {
          final updatedLink = widget.link.copyWith(
            thumbnailUrl: finalThumb,
            extractedMp4Url: result.extractedMp4Url ?? widget.link.extractedMp4Url,
            title: (!widget.link.hasCustomTitle && result.title != null && result.title!.isNotEmpty)
                ? result.title
                : widget.link.title,
          );
          context.read<LinkProvider>().updateLink(updatedLink);
        }
      }
    } catch (_) {
    } finally {
      _releaseExtractionSlot();
      _isAutoFetching = false;
    }
  }

  void _openPlayer(BuildContext context) {
    if (widget.isLocked) {
      if (widget.onLockedTap != null) widget.onLockedTap!();
      return;
    }

    if (widget.link.isProcessing) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.hourglass_top_rounded, color: Colors.amber, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.link.processingStatus ?? '⏳ Preparing video on server... Not ready to play yet!',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
            ],
          ),
          backgroundColor: Colors.grey.shade900,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          duration: const Duration(seconds: 3),
        ),
      );
      return;
    }

    if (widget.link.isImage) {
      final fullResUrl = (widget.link.extractedMp4Url != null && widget.link.extractedMp4Url!.isNotEmpty)
          ? widget.link.extractedMp4Url!
          : (widget.link.originalUrl.isNotEmpty
              ? widget.link.originalUrl
              : (widget.link.thumbnailUrl.isNotEmpty ? widget.link.thumbnailUrl : (_liveThumbnailUrl ?? '')));

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ImageViewerScreen(
            imageUrl: fullResUrl,
            title: widget.link.title,
            originalUrl: widget.link.originalUrl,
          ),
        ),
      );
      return;
    }

    Navigator.push(
      context,
      VideoPlayerScreen.route(
        link: widget.link,
        playlist: widget.playlist,
        playlistIndex: widget.playlistIndex,
      ),
    );
  }

  Future<void> _handleDefaultReExtract(BuildContext context, LinkModel targetLink) async {
    InAppNotification.show(
      context,
      title: "Re-extracting Stream...",
      message: "Fetching fresh video stream & thumbnail...",
      type: NotificationType.info,
    );

    try {
      final result = await UrlExtractorService.extractMediaUrl(targetLink.originalUrl);
      if (result.extractedMp4Url != null ||
          (result.thumbnailUrl != null && result.thumbnailUrl!.isNotEmpty) ||
          (result.title != null && result.title!.isNotEmpty)) {
        final shouldUpdateTitle = !targetLink.hasCustomTitle &&
            (result.title != null && result.title!.isNotEmpty);

        final newTitle = shouldUpdateTitle
            ? result.title!
            : targetLink.title;

        final newCategory = (result.category != null &&
                result.category!.isNotEmpty &&
                result.category != 'Other')
            ? result.category!
            : targetLink.category;

        final shouldUpdateThumb = !targetLink.hasCustomThumbnail &&
            (result.thumbnailUrl != null && result.thumbnailUrl!.isNotEmpty);

        final newThumb = shouldUpdateThumb
            ? result.thumbnailUrl!
            : targetLink.thumbnailUrl;

        final updatedLink = targetLink.copyWith(
          extractedMp4Url: result.extractedMp4Url ?? targetLink.extractedMp4Url,
          thumbnailUrl: newThumb,
          title: newTitle,
          category: newCategory,
          duration: (result.duration != null && result.duration!.isNotEmpty)
              ? result.duration
              : targetLink.duration,
          videoUploadDate: (result.videoUploadDate != null && result.videoUploadDate!.isNotEmpty)
              ? result.videoUploadDate
              : targetLink.videoUploadDate,
          hasCustomThumbnail: targetLink.hasCustomThumbnail,
          hasCustomTitle: targetLink.hasCustomTitle,
          extractedAt: DateTime.now(),
        );

        if (context.mounted) {
          setState(() {
            _liveThumbnailUrl = newThumb;
          });
          await context.read<LinkProvider>().updateLink(updatedLink);
          if (context.mounted) {
            context.read<AlbumProvider>().updateCachedLinkInAlbums(updatedLink);
          }
          if (context.mounted) {
            InAppNotification.show(
              context,
              title: "Re-extract Complete! 🎉",
              message: "Successfully updated video stream, title & details!",
              type: NotificationType.success,
            );
          }
        }
      } else {
        if (context.mounted) {
          InAppNotification.show(
            context,
            title: "Re-extract Result",
            message: result.message.isNotEmpty ? result.message : "Could not extract fresh stream.",
            type: NotificationType.warning,
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        InAppNotification.show(
          context,
          title: "Extraction Error",
          message: e.toString(),
          type: NotificationType.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final link = widget.link;
    final currentUserId = context.select<AuthProvider, String>((a) => a.userModel.uid);
    final isOwner = widget.isOwner || (currentUserId.isNotEmpty && link.userId == currentUserId);

    if (!ContentFilterUtil.isLinkVisible(link, isPublicContext: link.isPublic && !isOwner, currentUserId: currentUserId)) {
      return const SizedBox.shrink();
    }

    final showManagementOptions = widget.showManagementOptions;
    final isLocked = widget.isLocked;
    final isDemo = widget.isDemo;

    final theme = context.watch<ThemeProvider>();
    final isBookmarked = link.isSavedBy(currentUserId);

    final VoidCallback effectiveExtractTap = widget.onExtractTap ?? () => _handleDefaultReExtract(context, link);

    String domainHost = '';
    try {
      final uri = Uri.parse(link.originalUrl);
      domainHost = uri.host.replaceFirst(RegExp(r'^www\.'), '');
    } catch (_) {}

    final String faviconUrl = domainHost.isNotEmpty
        ? 'https://www.google.com/s2/favicons?domain=$domainHost&sz=64'
        : '';

    final displayImageUrl = (_liveThumbnailUrl != null && _liveThumbnailUrl!.isNotEmpty)
        ? _liveThumbnailUrl!
        : (widget.link.thumbnailUrl.isNotEmpty
            ? widget.link.thumbnailUrl
            : (widget.link.isImage
                ? ((widget.link.extractedMp4Url != null && widget.link.extractedMp4Url!.isNotEmpty)
                    ? widget.link.extractedMp4Url!
                    : widget.link.originalUrl)
                : ''));

    if (displayImageUrl.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _resolveImageAspectRatio(displayImageUrl);
      });
    }

    final double? cachedRatio = displayImageUrl.isNotEmpty ? _aspectRatioCache[displayImageUrl] : null;

    final String categoryLower = widget.link.category.toLowerCase();
    final String urlLower = widget.link.originalUrl.toLowerCase();
    final bool isShortsOrReels = categoryLower.contains('shorts') ||
        categoryLower.contains('reels') ||
        categoryLower.contains('tiktok') ||
        urlLower.contains('/shorts/') ||
        urlLower.contains('/reel/') ||
        urlLower.contains('tiktok.com');

    final bool isUrlVertical = isShortsOrReels ||
        urlLower.contains('pinterest') ||
        urlLower.contains('pin.it') ||
        urlLower.contains('instagr.am') ||
        urlLower.contains('instagram.com/reel');

    bool isVerticalMedia = widget.link.isPortrait || isUrlVertical;

    if (widget.link.isPortrait) {
      isVerticalMedia = true;
    } else if (cachedRatio != null) {
      if (cachedRatio < 0.95) {
        // Portrait / Vertical Media
        isVerticalMedia = true;
      } else {
        // Horizontal / Landscape Media
        isVerticalMedia = false;
      }
    }

    final watchEntry = WatchHistoryService.getCachedEntry(link.id, originalUrl: link.originalUrl);
    final int watchPosMs = watchEntry?.positionMs ?? 0;
    final int watchDurMs = watchEntry?.totalDurationMs ?? 0;
    final double watchProgressPct = watchEntry?.watchProgressPercentage ?? 0.0;

    return RepaintBoundary(
      child: Center(
        child: GestureDetector(
          onTap: () => _openPlayer(context),
          child: Container(
          constraints: BoxConstraints(
            maxWidth: isVerticalMedia
                ? AppConstants.portraitCardMaxWidth
                : AppConstants.horizontalCardMaxWidth,
            maxHeight: isVerticalMedia
                ? AppConstants.portraitCardMaxHeight
                : AppConstants.horizontalCardMaxHeight,
          ),
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: theme.cardBgColor,
            borderRadius: BorderRadius.circular(AppConstants.borderRadius),
            border: Border.all(
              color: isLocked
                  ? Colors.amber.withValues(alpha: 0.6)
                  : isDemo
                      ? AppColors.successGreen.withValues(alpha: 0.6)
                      : link.isImage
                          ? Colors.cyan.withValues(alpha: 0.5)
                          : theme.glassBorderColor,
              width: isLocked || isDemo || link.isImage ? 1.5 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.white.withValues(alpha: 0.15),
                blurRadius: 10,
                spreadRadius: 0.5,
                offset: const Offset(0, 2),
              ),
              BoxShadow(
                color: link.isImage
                    ? Colors.cyan.withValues(alpha: 0.15)
                    : Colors.black.withValues(alpha: 0.3),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppConstants.borderRadius),
            child: Stack(
              children: [
                // ── 1. Full Card Color-Matched Ambient Blur Background (Landscape only) ──
                if (displayImageUrl.isNotEmpty && !isVerticalMedia)
                  Positioned.fill(
                    child: ImageFiltered(
                      imageFilter: ImageFilter.blur(
                        sigmaX: 45,
                        sigmaY: 45,
                      ),
                      child: Transform.scale(
                        scaleX: 1.5,
                        scaleY: 1.5,
                        child: FastNetworkImage(
                          imageUrl: displayImageUrl,
                          fit: BoxFit.cover,
                          memCacheWidth: 150,
                        ),
                      ),
                    ),
                  ),

                // ── 2. Dark Glassmorphic Tint Overlay for High Text Readability ──────
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      color: theme.cardBgColor.withValues(alpha: 0.84),
                    ),
                  ),
                ),

                // ── 3. Foreground Card Content ──────────────────────────────────────
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 1. THUMBNAIL VIEWPORT (Occupies 90% visual height)
              ClipRRect(
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(AppConstants.borderRadius),
                  topRight: Radius.circular(AppConstants.borderRadius),
                ),
                child: SizedBox(
                  height: isVerticalMedia ? 330.0 : 190.0,
                  width: double.infinity,
                  child: Stack(
                    children: [
                      // Video / Image Thumbnail
                      Container(
                        width: double.infinity,
                        height: double.infinity,
                        color: AppColors.surfaceLight,
                        child: displayImageUrl.isNotEmpty
                            ? Stack(
                                fit: StackFit.expand,
                                children: [
                                  // 1. Color-Matched Ambient Blur Layer (Side-only for vertical/portrait, Full for landscape)
                                  Positioned.fill(
                                    child: ImageFiltered(
                                      imageFilter: ImageFilter.blur(
                                        sigmaX: 35,
                                        sigmaY: isVerticalMedia ? 0.0 : 35.0,
                                      ),
                                      child: Transform.scale(
                                        scaleX: isVerticalMedia ? 1.6 : 1.4,
                                        scaleY: isVerticalMedia ? 1.0 : 1.4,
                                        child: FastNetworkImage(
                                          imageUrl: displayImageUrl,
                                          fit: isVerticalMedia ? BoxFit.fitHeight : BoxFit.cover,
                                          memCacheWidth: 250,
                                        ),
                                      ),
                                    ),
                                  ),
                                  // Dark contrast tint overlay for rich color blending
                                  Positioned.fill(
                                    child: Container(
                                      color: Colors.black.withValues(alpha: 0.18),
                                    ),
                                  ),
                                  Center(
                                    child: FastNetworkImage(
                                      imageUrl: displayImageUrl,
                                      fit: BoxFit.cover,
                                      memCacheWidth: 720,
                                    ),
                                  ),
                                ],
                              )
                            : _buildDefaultThumbnail(),
                      ),

                      // Dark Gradient Overlay
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.black.withValues(alpha: 0.35),
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.65)
                              ],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            ),
                          ),
                        ),
                      ),

                      // Processing / Preparing Overlay Badge (Not Ready to Play)
                      if (link.isProcessing)
                        Positioned.fill(
                          child: Container(
                            color: Colors.black.withValues(alpha: 0.82),
                            padding: const EdgeInsets.all(12),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const SizedBox(
                                    width: 30,
                                    height: 30,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 3,
                                      valueColor: AlwaysStoppedAnimation<Color>(Colors.amber),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: Colors.amber.shade900.withValues(alpha: 0.9),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: Colors.amber.shade400, width: 1),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.hourglass_empty_rounded, color: Colors.amber, size: 14),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            link.processingStatus ?? 'Preparing... Not Ready to Play',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                      // Locked Center Badge
                      if (isLocked)
                        Positioned.fill(
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.7),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: Colors.amber, width: 1.5),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black45,
                                    blurRadius: 8,
                                  ),
                                ],
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.lock_rounded,
                                      color: Colors.amber, size: 18),
                                  SizedBox(width: 6),
                                  Text(
                                    "LOCKED • TAP TO UNLOCK",
                                    style: TextStyle(
                                      color: Colors.amber,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                      // Bottom Left Overlay: Tap to View Image indicator
                      if (link.isImage && !isLocked)
                        Positioned(
                          bottom: 10,
                          left: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.cyan.withValues(alpha: 0.6)),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.zoom_in_rounded, color: Colors.cyanAccent, size: 14),
                                SizedBox(width: 4),
                                Text(
                                  "TAP TO VIEW IMAGE",
                                  style: TextStyle(
                                    color: Colors.cyanAccent,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                      // Red Watch History Progress Line at the bottom edge of thumbnail
                      if (watchPosMs > 2000 && !link.isImage)
                        Positioned(
                          bottom: 0,
                          left: 0,
                          right: 0,
                          child: Container(
                            height: 4,
                            color: Colors.black.withValues(alpha: 0.5),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: FractionallySizedBox(
                                widthFactor: (watchProgressPct > 0 ? (watchProgressPct / 100.0) : 0.35).clamp(0.04, 1.0),
                                child: Container(
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [Color(0xFFFF1744), Color(0xFFFF5252)],
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.redAccent.withValues(alpha: 0.9),
                                        blurRadius: 4,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                      // Watched Progress Pill Badge
                      if (watchPosMs > 2000 && !link.isImage && !isLocked)
                        Positioned(
                          bottom: 10,
                          left: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: Colors.redAccent.withValues(alpha: 0.7), width: 0.8),
                              boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 4)],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: const BoxDecoration(
                                    color: Colors.redAccent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  watchDurMs > 0
                                      ? "${watchProgressPct.round()}% WATCHED"
                                      : "RESUME ${(watchPosMs ~/ 60000)}:${((watchPosMs ~/ 1000) % 60).toString().padLeft(2, '0')}",
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                      // Date & Duration Pill Badge (Bottom Right of Thumbnail)
                      Builder(
                        builder: (context) {
                          final String cardDate = (link.videoUploadDate != null && link.videoUploadDate!.trim().isNotEmpty)
                              ? link.videoUploadDate!.trim()
                              : _formatCardDate(link.createdAt);
                          final bool hasDuration = !link.isImage && link.duration != null && link.duration!.trim().isNotEmpty;
                          final bool hasDate = cardDate.trim().isNotEmpty;

                          if (!hasDate && !hasDuration) return const SizedBox.shrink();

                          return Positioned(
                            bottom: 8,
                            right: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.82),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: Colors.white24, width: 0.6),
                                boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 4)],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (hasDate) ...[
                                    Icon(Icons.calendar_today_rounded, color: Colors.white.withValues(alpha: 0.9), size: 10),
                                    const SizedBox(width: 4),
                                    Text(
                                      cardDate,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 0.2,
                                      ),
                                    ),
                                  ],
                                  if (hasDuration) ...[
                                    if (hasDate) ...[
                                      const SizedBox(width: 5),
                                      Container(
                                        width: 3,
                                        height: 3,
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(alpha: 0.6),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 5),
                                    ],
                                    const Icon(Icons.timer_outlined, color: Colors.white, size: 10.5),
                                    const SizedBox(width: 3.5),
                                    Text(
                                      link.duration!.trim(),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 0.2,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),

                      // Top Header Bar (Category & Tags on Left, Save & 3-Dot Icons on Right)
                      Positioned(
                        top: 8,
                        left: 8,
                        right: 8,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                if (widget.isPublicPinned && widget.showPublicPinOption) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFF8C00)]),
                                      borderRadius: BorderRadius.circular(6),
                                      boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 4)],
                                    ),
                                    child: const Row(
                                      children: [
                                        Icon(Icons.push_pin_rounded, color: Colors.black, size: 11),
                                        SizedBox(width: 3),
                                        Text(
                                          "PINNED TO TOP",
                                          style: TextStyle(color: Colors.black, fontSize: 9.5, fontWeight: FontWeight.w900),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                if (link.isImage) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [Colors.cyan.shade700, Colors.blue.shade700],
                                      ),
                                      borderRadius: BorderRadius.circular(6),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Colors.black26,
                                          blurRadius: 4,
                                        ),
                                      ],
                                    ),
                                    child: const Row(
                                      children: [
                                        Icon(Icons.image_rounded, color: Colors.white, size: 12),
                                        SizedBox(width: 4),
                                        Text(
                                          "IMAGE",
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary.withValues(alpha: 0.9),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    link.category,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                if (isDemo) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: AppColors.successGreen,
                                      borderRadius: BorderRadius.circular(6),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Colors.black26,
                                          blurRadius: 4,
                                        ),
                                      ],
                                    ),
                                    child: const Row(
                                      children: [
                                        Icon(Icons.play_circle_fill_rounded,
                                            color: Colors.white, size: 12),
                                        SizedBox(width: 4),
                                        Text(
                                          "FREE DEMO",
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                if (isLocked) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.amber.shade800,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Row(
                                      children: [
                                        Icon(Icons.lock_outline_rounded,
                                            color: Colors.white, size: 12),
                                        SizedBox(width: 4),
                                        Text(
                                          "LOCKED",
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),

                            // Top Right Actions (Bookmark Button + 3-Dot Menu)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                            // Bookmark / Save Link Button
                            GestureDetector(
                              onTap: () {
                                context.read<LinkProvider>().toggleBookmarkLink(currentUserId, link);
                                InAppNotification.show(
                                  context,
                                  title: isBookmarked ? "Removed Bookmark 🔖" : "Bookmark Saved 📌",
                                  message: isBookmarked ? "Link removed from My Saved Links." : "Link saved to My Saved Links!",
                                  type: isBookmarked ? NotificationType.info : NotificationType.success,
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.all(5.5),
                                decoration: BoxDecoration(
                                  color: isBookmarked ? AppColors.primary : Colors.black.withValues(alpha: 0.65),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isBookmarked ? AppColors.primaryLight : Colors.white30,
                                    width: 0.8,
                                  ),
                                  boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4)],
                                ),
                                child: Icon(
                                  isBookmarked ? Icons.bookmark_rounded : Icons.bookmark_outline_rounded,
                                  color: Colors.white,
                                  size: 16,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),

                            // 3-Dot Options Menu
                            Theme(
                              data: Theme.of(context).copyWith(
                                cardColor: AppColors.surface,
                              ),
                              child: PopupMenuButton<String>(
                                offset: const Offset(0, 36),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  side: BorderSide(color: AppColors.glassBorder),
                                ),
                                onSelected: (value) {
                                  if (value == 'toggle_demo' && widget.onToggleDemo != null) {
                                    widget.onToggleDemo!();
                                  } else if (value == 'set_cover' && widget.onSetCoverTap != null) {
                                    widget.onSetCoverTap!();
                                  } else if (value == 'reextract') {
                                    effectiveExtractTap();
                                  } else if (value == 'bookmark') {
                                    context.read<LinkProvider>().toggleBookmarkLink(currentUserId, link);
                                    InAppNotification.show(
                                      context,
                                      title: isBookmarked ? "Removed Bookmark 🔖" : "Bookmark Saved 📌",
                                      message: isBookmarked ? "Link removed from My Saved Links." : "Link saved to My Saved Links!",
                                      type: isBookmarked ? NotificationType.info : NotificationType.success,
                                    );
                                  } else if (value == 'pin' && widget.onTogglePublicPin != null) {
                                    widget.onTogglePublicPin!();
                                  } else if (value == 'edit' && widget.onEditTap != null) {
                                    widget.onEditTap!();
                                  } else if (value == 'delete' && widget.onDeleteTap != null) {
                                    widget.onDeleteTap!();
                                  }
                                },
                                itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                                  // Option 1: Toggle Demo Video
                                  if (widget.showDemoToggle && widget.onToggleDemo != null)
                                    PopupMenuItem<String>(
                                      value: 'toggle_demo',
                                      child: Row(
                                        children: [
                                          Icon(
                                            widget.isDemoSelected ? Icons.star_rounded : Icons.star_border_rounded,
                                            color: Colors.amber,
                                            size: 18,
                                          ),
                                          const SizedBox(width: 10),
                                          Text(
                                            widget.isDemoSelected ? 'Remove Free Demo' : 'Set as Free Demo Video',
                                            style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                                          ),
                                        ],
                                      ),
                                    ),

                                  // Option 2: Set as Album Cover
                                  if (widget.showSetCoverOption && widget.onSetCoverTap != null)
                                    const PopupMenuItem<String>(
                                      value: 'set_cover',
                                      child: Row(
                                        children: [
                                          Icon(Icons.collections_rounded, color: Colors.cyanAccent, size: 18),
                                          SizedBox(width: 10),
                                          Text('Set as Album Cover', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                                        ],
                                      ),
                                    ),

                                  // Option 3: Re-extract Stream
                                  PopupMenuItem<String>(
                                    value: 'reextract',
                                    child: Row(
                                      children: [
                                        Icon(Icons.refresh_rounded, color: AppColors.primaryLight, size: 18),
                                        SizedBox(width: 10),
                                        Text('Re-extract Direct Stream URL', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                                      ],
                                    ),
                                  ),

                                  // Option 4: Bookmark / Save Link
                                  PopupMenuItem<String>(
                                    value: 'bookmark',
                                    child: Row(
                                      children: [
                                        Icon(
                                          isBookmarked ? Icons.bookmark_rounded : Icons.bookmark_outline_rounded,
                                          color: isBookmarked ? AppColors.primaryLight : Colors.white70,
                                          size: 18,
                                        ),
                                        const SizedBox(width: 10),
                                        Text(
                                          isBookmarked ? 'Remove Bookmark' : 'Save / Bookmark Link',
                                          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                                        ),
                                      ],
                                    ),
                                  ),

                                  // Option 5: Admin Pin to Public Feed
                                  if (widget.showPublicPinOption && widget.onTogglePublicPin != null)
                                    PopupMenuItem<String>(
                                      value: 'pin',
                                      child: Row(
                                        children: [
                                          Icon(
                                            widget.isPublicPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                                            color: Colors.amber,
                                            size: 18,
                                          ),
                                          const SizedBox(width: 10),
                                          Text(
                                            widget.isPublicPinned ? 'Unpin from Top' : 'Pin to Public Feed Top',
                                            style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                                          ),
                                        ],
                                      ),
                                    ),

                                  // Option 6: Edit Link Details
                                  if (widget.onEditTap != null)
                                    PopupMenuItem<String>(
                                      value: 'edit',
                                      child: Row(
                                        children: [
                                          Icon(Icons.edit_rounded, color: AppColors.secondary, size: 18),
                                          SizedBox(width: 10),
                                          Text('Edit Video Details', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                                        ],
                                      ),
                                    ),

                                  // Option 7: Delete Link
                                  if (widget.onDeleteTap != null)
                                    const PopupMenuItem<String>(
                                      value: 'delete',
                                      child: Row(
                                        children: [
                                          Icon(Icons.delete_outline_rounded, color: AppColors.danger, size: 18),
                                          SizedBox(width: 10),
                                          Text('Delete Video', style: TextStyle(color: Colors.redAccent, fontSize: 13, fontWeight: FontWeight.bold)),
                                        ],
                                      ),
                                    ),
                                ],
                                child: Container(
                                  padding: const EdgeInsets.all(5.5),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.65),
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white30, width: 0.8),
                                    boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4)],
                                  ),
                                  child: const Icon(
                                    Icons.more_vert_rounded,
                                    color: Colors.white,
                                    size: 16,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

              // 2. TITLE VIEWPORT (Occupies remaining 10% visual height - TITLE & OPTIONS)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (faviconUrl.isNotEmpty)
                          Container(
                            margin: const EdgeInsets.only(top: 2, right: 6),
                            padding: const EdgeInsets.all(1.5),
                            decoration: BoxDecoration(
                              color: Colors.white10,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: FastNetworkImage(
                                imageUrl: faviconUrl,
                                width: 14,
                                height: 14,
                                memCacheWidth: 40,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        Expanded(
                          child: Text(
                            link.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),


                    if (showManagementOptions && isOwner) ...[
                      const SizedBox(height: 6),
                      Divider(color: AppColors.glassBorder, height: 1),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(
                                link.isPublic ? Icons.public_rounded : Icons.lock_outline_rounded,
                                size: 14,
                                color: link.isPublic ? AppColors.primaryLight : AppColors.warningYellow,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                link.isPublic ? "Public Feed (ON)" : "Private Collection",
                                style: TextStyle(
                                  color: link.isPublic ? AppColors.primaryLight : AppColors.warningYellow,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(
                            height: 24,
                            child: Switch(
                              value: link.isPublic,
                              activeThumbColor: AppColors.primaryLight,
                              activeTrackColor: AppColors.primary.withValues(alpha: 0.3),
                              inactiveThumbColor: AppColors.textMuted,
                              inactiveTrackColor: AppColors.glassBorder,
                              onChanged: (val) {
                                final updatedLink = link.copyWith(isPublic: val);
                                context.read<LinkProvider>().updateLink(updatedLink);
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  ),
),
),
);
  }

  String _formatCardDate(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inDays > 365) {
      return "${dt.day}/${dt.month}/${dt.year}";
    } else if (diff.inDays >= 30) {
      final months = (diff.inDays / 30).floor();
      return "$months mo ago";
    } else if (diff.inDays > 0) {
      return "${diff.inDays}d ago";
    } else if (diff.inHours > 0) {
      return "${diff.inHours}h ago";
    } else if (diff.inMinutes > 0) {
      return "${diff.inMinutes}m ago";
    } else {
      return "Just now";
    }
  }

  Widget _buildDefaultThumbnail() {
    return Container(
      color: AppColors.surface,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              widget.link.isImage ? Icons.image_rounded : Icons.video_library_rounded,
              color: widget.link.isImage ? Colors.cyan : AppColors.textMuted,
              size: 40,
            ),
            const SizedBox(height: 6),
            Text(
              widget.link.isImage ? "Image Preview" : "LinkStream Player",
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}