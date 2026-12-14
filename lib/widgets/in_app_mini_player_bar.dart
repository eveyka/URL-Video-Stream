import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import '../providers/in_app_mini_player_provider.dart';
import '../providers/theme_provider.dart';
import 'fast_network_image.dart';

class InAppMiniPlayerBar extends StatefulWidget {
  const InAppMiniPlayerBar({super.key});

  @override
  State<InAppMiniPlayerBar> createState() => _InAppMiniPlayerBarState();
}

class _InAppMiniPlayerBarState extends State<InAppMiniPlayerBar> {
  Offset? _position;
  bool _isDragging = false;

  // System PiP Window dimensions (16:9 Aspect Ratio)
  double _customWidth = 190.0;
  double _baseWidthForPinch = 190.0;

  double get _width => _customWidth.clamp(140.0, 320.0);
  double get _height => (_width * (9.0 / 16.0)).clamp(78.0, 180.0);

  bool _showControls = true;
  Timer? _hideControlsTimer;

  void _triggerControlsOverlay() {
    _hideControlsTimer?.cancel();
    setState(() {
      _showControls = !_showControls;
    });
    if (_showControls) {
      _startHideTimer();
    }
  }

  void _startHideTimer() {
    _hideControlsTimer?.cancel();
    _hideControlsTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && _showControls) {
        setState(() {
          _showControls = false;
        });
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _startHideTimer();
  }

  @override
  void dispose() {
    _hideControlsTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isVisible = context.select<InAppMiniPlayerProvider, bool>(
      (m) => m.isVisible && m.currentLink != null,
    );
    if (!isVisible) {
      return const SizedBox.shrink();
    }

    final miniPlayer = context.watch<InAppMiniPlayerProvider>();
    final link = miniPlayer.currentLink;
    if (link == null) {
      return const SizedBox.shrink();
    }
    final isPlaying = miniPlayer.isPlaying;
    final colors = context.appColors;

    final mq = MediaQuery.of(context);
    final screenSize = mq.size;
    final padding = mq.padding;
    final keyboardBottom = mq.viewInsets.bottom;

    final minX = 8.0;
    final maxX = (screenSize.width - _width - 8.0).clamp(8.0, screenSize.width);
    final minY = padding.top + 8.0;
    final bottomReserve = keyboardBottom > 0 ? keyboardBottom + 12.0 : padding.bottom + 8.0;
    final maxY = (screenSize.height - _height - bottomReserve).clamp(minY, screenSize.height);

    // Default position at bottom-right corner above bottom navigation / keyboard
    final defaultX = maxX - 6.0;
    final defaultY = (screenSize.height - _height - (keyboardBottom > 0 ? keyboardBottom + 16.0 : padding.bottom + 74.0))
        .clamp(minY, maxY);

    final currentX = (_position?.dx ?? defaultX).clamp(minX, maxX);
    final currentY = (_position?.dy ?? defaultY).clamp(minY, maxY);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        AnimatedPositioned(
          duration: _isDragging
              ? Duration.zero
              : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          left: currentX,
          top: currentY,
          child: GestureDetector(
            onScaleStart: (details) {
              _baseWidthForPinch = _customWidth;
              if (details.pointerCount == 1) {
                setState(() => _isDragging = true);
              }
            },
            onScaleUpdate: (details) {
              setState(() {
                if (details.pointerCount >= 2) {
                  _customWidth =
                      (_baseWidthForPinch * details.scale).clamp(140.0, 320.0);
                } else {
                  final newX = (currentX + details.focalPointDelta.dx).clamp(minX, maxX);
                  final newY = (currentY + details.focalPointDelta.dy).clamp(minY, maxY);
                  _position = Offset(newX, newY);
                }
              });
            },
            onScaleEnd: (_) {
              // Magnetic horizontal edge-snapping on drag end
              final midX = screenSize.width / 2;
              final center = currentX + _width / 2;
              final snappedX = center < midX ? minX : maxX;
              setState(() {
                _isDragging = false;
                _position = Offset(snappedX, currentY);
              });
            },
            // Single-tap only (no onDoubleTap conflict / zero 300ms delay)
            onTap: _triggerControlsOverlay,
            child: Material(
              color: Colors.transparent,
              elevation: 12,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                width: _width,
                height: _height,
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: colors.primaryLight.withValues(alpha: 0.35),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.55),
                      blurRadius: 20,
                      spreadRadius: 2,
                      offset: const Offset(0, 6),
                    ),
                    BoxShadow(
                      color: colors.primary.withValues(alpha: 0.25),
                      blurRadius: 10,
                      spreadRadius: -1,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    // 1. Edge-to-Edge Pure Video Viewport
                    Positioned.fill(
                      child: _buildMiniVideoWidget(miniPlayer, colors),
                    ),

                    // 2. Animated Overlay Controls
                    AnimatedOpacity(
                      opacity: _showControls ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 200),
                      child: IgnorePointer(
                        ignoring: !_showControls,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.black.withValues(alpha: 0.55),
                                      Colors.black.withValues(alpha: 0.2),
                                      Colors.black.withValues(alpha: 0.7),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            // Top-Left: Fullscreen / Expand Button
                            Positioned(
                              top: 6,
                              left: 6,
                              child: GestureDetector(
                                onTap: () => miniPlayer.restoreToFullScreen(context),
                                child: Container(
                                  padding: const EdgeInsets.all(5),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.6),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.25),
                                      width: 1,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.open_in_full_rounded,
                                    color: Colors.white,
                                    size: 14,
                                  ),
                                ),
                              ),
                            ),

                            // Top-Right: Close 'X' Button
                            Positioned(
                              top: 6,
                              right: 6,
                              child: GestureDetector(
                                onTap: () => miniPlayer.dismissMiniPlayer(),
                                child: Container(
                                  padding: const EdgeInsets.all(5),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.6),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.25),
                                      width: 1,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.close_rounded,
                                    color: Colors.white,
                                    size: 14,
                                  ),
                                ),
                              ),
                            ),

                            // Center: Play / Pause Button
                            Center(
                              child: GestureDetector(
                                onTap: () {
                                  miniPlayer.togglePlayPause();
                                  _startHideTimer();
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.65),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.3),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: miniPlayer.isBuffering
                                      ? const SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(
                                            color: Colors.white,
                                            strokeWidth: 2.2,
                                          ),
                                        )
                                      : Icon(
                                          isPlaying
                                              ? Icons.pause_rounded
                                              : Icons.play_arrow_rounded,
                                          color: Colors.white,
                                          size: _width < 200 ? 20 : 24,
                                        ),
                                ),
                              ),
                            ),

                            // Bottom: 1-Line Video Title (Tap to Expand)
                            Positioned(
                              left: 10,
                              right: 10,
                              bottom: 6,
                              child: GestureDetector(
                                onTap: () => miniPlayer.restoreToFullScreen(context),
                                child: Text(
                                  link.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.95),
                                    fontSize: _width < 200 ? 10.0 : 11.5,
                                    fontWeight: FontWeight.w600,
                                    shadows: const [
                                      Shadow(
                                        color: Colors.black,
                                        blurRadius: 4,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMiniVideoWidget(
      InAppMiniPlayerProvider miniPlayer, AppThemeColors colors) {
    if (miniPlayer.isYouTube && miniPlayer.youtubeController != null) {
      return Center(
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: YoutubePlayer(
            controller: miniPlayer.youtubeController!,
            showVideoProgressIndicator: false,
          ),
        ),
      );
    } else if (miniPlayer.videoPlayerController != null &&
        miniPlayer.videoPlayerController!.value.isInitialized) {
      return Center(
        child: AspectRatio(
          aspectRatio: miniPlayer.videoPlayerController!.value.aspectRatio > 0
              ? miniPlayer.videoPlayerController!.value.aspectRatio
              : 16 / 9,
          child: VideoPlayer(miniPlayer.videoPlayerController!),
        ),
      );
    } else {
      return Stack(
        fit: StackFit.expand,
        children: [
          if (miniPlayer.currentLink?.thumbnailUrl.isNotEmpty == true)
            FastNetworkImage(
              imageUrl: miniPlayer.currentLink!.thumbnailUrl,
              fit: BoxFit.cover,
            )
          else
            Container(
              color: colors.surface,
              child: Center(
                child: Icon(Icons.video_library_rounded,
                    color: colors.textMuted, size: 24),
              ),
            ),
          if (miniPlayer.isExtractingInBackground)
            Positioned.fill(
              child: Container(
                color: Colors.black45,
                child: Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(colors.primaryLight),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    }
  }
}
