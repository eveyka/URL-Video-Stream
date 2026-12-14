import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import 'package:provider/provider.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../models/link_model.dart';
import '../../utils/constants.dart';
import '../../providers/auth_provider.dart';
import '../../providers/link_provider.dart';
import '../../providers/album_provider.dart';
import '../../services/url_extractor_service.dart';
import '../../services/hls_downloader_service.dart';
import '../../services/youtube_downloader_service.dart';
import '../../services/download_notification_service.dart';
import '../../services/playback_settings_service.dart';
import '../../services/pip_service.dart';
import '../../providers/in_app_mini_player_provider.dart';
import '../../widgets/edit_link_dialog.dart';
import 'fullscreen_video_player.dart';

class VideoPlayerScreen extends StatefulWidget {
  final LinkModel link;
  // Optional playlist — pass all album links and the current index for auto-next
  final List<LinkModel>? playlist;
  final int playlistIndex;

  final bool isTempPlayback;

  final VideoPlayerController? existingVideoPlayerController;
  final ChewieController? existingChewieController;
  final YoutubePlayerController? existingYoutubeController;
  final bool? existingIsYouTube;

  const VideoPlayerScreen({
    super.key,
    required this.link,
    this.playlist,
    this.playlistIndex = 0,
    this.isTempPlayback = false,
    this.existingVideoPlayerController,
    this.existingChewieController,
    this.existingYoutubeController,
    this.existingIsYouTube,
  });

  /// Smooth Fade & Slide Page Route transition for opening & closing VideoPlayerScreen
  static Route<void> route({
    required LinkModel link,
    List<LinkModel>? playlist,
    int playlistIndex = 0,
    bool isTempPlayback = false,
    VideoPlayerController? existingVideoPlayerController,
    ChewieController? existingChewieController,
    YoutubePlayerController? existingYoutubeController,
    bool? existingIsYouTube,
  }) {
    return PageRouteBuilder(
      pageBuilder: (context, animation, secondaryAnimation) => VideoPlayerScreen(
        link: link,
        playlist: playlist,
        playlistIndex: playlistIndex,
        isTempPlayback: isTempPlayback,
        existingVideoPlayerController: existingVideoPlayerController,
        existingChewieController: existingChewieController,
        existingYoutubeController: existingYoutubeController,
        existingIsYouTube: existingIsYouTube,
      ),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final slideTween = Tween<Offset>(
          begin: const Offset(0.0, 0.06),
          end: Offset.zero,
        ).chain(CurveTween(curve: Curves.easeOutCubic));

        final fadeTween = Tween<double>(begin: 0.0, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOut));

        return SlideTransition(
          position: animation.drive(slideTween),
          child: FadeTransition(
            opacity: animation.drive(fadeTween),
            child: child,
          ),
        );
      },
      transitionDuration: const Duration(milliseconds: 240),
      reverseTransitionDuration: const Duration(milliseconds: 200),
    );
  }

  /// Extracts YouTube video ID from various YouTube URL formats
  static String? extractYouTubeId(String url) {
    return YoutubePlayer.convertUrlToId(url);
  }

  /// Checks if the URL is a YouTube URL
  static bool isYouTubeUrl(String url) {
    final lower = url.toLowerCase();
    return lower.contains('youtube.com/watch') ||
        lower.contains('youtu.be/') ||
        lower.contains('youtube.com/shorts/') ||
        lower.contains('youtube.com/embed/');
  }

  /// Checks if URL is a direct playable media file (.mp4, .m3u8, etc)
  static bool isDirectMediaUrl(String url) {
    final lower = url.toLowerCase();
    return lower.contains('.mp4') ||
        lower.contains('.m3u8') ||
        lower.contains('.mov') ||
        lower.contains('.flv') ||
        lower.contains('.webm') ||
        lower.contains('.m4v') ||
        lower.contains('.avi') ||
        lower.contains('.mkv');
  }

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> with WidgetsBindingObserver {
  late LinkModel _currentLink;

  // Playlist support
  late List<LinkModel> _playlist;
  late int _playlistIndex;

  // For regular video player (MP4/stream)
  VideoPlayerController? _videoPlayerController;
  ChewieController? _chewieController;

  // For YouTube player
  YoutubePlayerController? _youtubeController;

  bool _isYouTube = false;
  bool _isWebPlayer = false;
  WebViewController? _webViewController;
  bool _isInitializing = true;
  bool _isExtractingInBackground = false;
  bool _isAutoNextPending = false;
  bool _userPaused = false; // ignore: prefer_final_fields
  String _statusMessage = "Loading high-speed video player...";
  String? _errorMessage;
  Duration _lastKnownPosition = Duration.zero;
  String? _lastSyncedDurationForLinkId;

  // Video Quality Selection
  String _selectedQuality = "Auto (Adaptive)";
  final Map<String, String> _parsedQualities = {};

  // Audio Track Selection
  String _selectedAudioTrack = "Auto / Default";
  final List<HlsAudioTrack> _parsedAudioTracks = [];
  String? _rawMasterM3u8Content;
  String? _rawMasterM3u8Url;

  // Download State & Cancellation
  bool _isDownloading = false;
  bool _isFetchingQualities = false;
  double _downloadProgress = 0.0;
  String _downloadStatusText = "Downloading video...";
  DownloadCancellationToken? _cancelToken;

  // Swipe Gesture Seeking HUD
  double _dragAccumulator = 0.0;
  bool _showSwipeHUD = false;
  String _swipeHUDText = "";
  String _swipeHUDSubtext = "";
  IconData _swipeHUDIcon = Icons.fast_forward_rounded;
  Timer? _swipeHUDTimer;

  // Vertical Drag Brightness & Volume HUD
  static const MethodChannel _nativeChannel =
      MethodChannel('video.play.in.link_saver/media_scanner');
  double _brightness = 0.5;
  double _volume = 0.5;
  bool _isDraggingLeft = true;
  bool _showBrightnessHUD = false;
  bool _showVolumeHUD = false;
  Timer? _verticalHUDTimer;

  // YouTube Style Double Tap Seeking State
  bool _showDoubleTapLeft = false;
  bool _showDoubleTapRight = false;
  Timer? _doubleTapTimer;

  // 🚀 Playback Speed & 2X Long Press Boost
  final double _currentPlaybackSpeed = 1.0;
  bool _isLongPressBoosting = false;

  void _onLongPressStart(LongPressStartDetails details) {
    if (_videoPlayerController == null || !_videoPlayerController!.value.isInitialized) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _isLongPressBoosting = true;
    });
    _videoPlayerController!.setPlaybackSpeed(2.0);
  }

  void _onLongPressEnd(LongPressEndDetails details) {
    if (!_isLongPressBoosting) return;
    setState(() {
      _isLongPressBoosting = false;
    });
    _videoPlayerController?.setPlaybackSpeed(_currentPlaybackSpeed);
  }

  Widget _buildFullScreenRoute(BuildContext context, VideoPlayerController controller) {
    return FullScreenVideoPlayer(
      controller: controller,
      isPortrait: _currentLink.isPortrait,
      title: _currentLink.title,
      qualities: _parsedQualities,
      selectedQuality: _selectedQuality,
      onQualityChanged: (label, url) {
        _changeQuality(label, url);
      },
      audioTracks: _parsedAudioTracks.map((t) => t.displayName).toList(),
      selectedAudioTrack: _selectedAudioTrack,
      onAudioTrackChanged: (trackName) {
        final track = _parsedAudioTracks.firstWhere(
          (t) => t.displayName == trackName || t.rawName == trackName,
          orElse: () => _parsedAudioTracks.first,
        );
        _changeAudioTrack(track);
      },
    );
  }

  void _onDoubleTapDown(TapDownDetails details, double screenWidth) {
    final dx = details.globalPosition.dx;
    final controller = _videoPlayerController;
    if (controller == null || !controller.value.isInitialized) return;

    _doubleTapTimer?.cancel();

    if (dx < (screenWidth * 0.42)) {
      final pos = controller.value.position;
      final target = pos - const Duration(seconds: 10);
      controller.seekTo(target < Duration.zero ? Duration.zero : target);

      setState(() {
        _showDoubleTapLeft = true;
        _showDoubleTapRight = false;
      });
    } else if (dx > (screenWidth * 0.58)) {
      final pos = controller.value.position;
      final duration = controller.value.duration;
      final target = pos + const Duration(seconds: 10);
      final clamped = (duration > Duration.zero && target > duration) ? duration : target;
      controller.seekTo(clamped);

      setState(() {
        _showDoubleTapRight = true;
        _showDoubleTapLeft = false;
      });
    }

    _doubleTapTimer = Timer(const Duration(milliseconds: 650), () {
      if (mounted) {
        setState(() {
          _showDoubleTapLeft = false;
          _showDoubleTapRight = false;
        });
      }
    });
  }

  void _onVerticalDragStart(DragStartDetails details, double screenWidth) {
    _verticalHUDTimer?.cancel();
    _isDraggingLeft = details.globalPosition.dx < (screenWidth / 2);
  }

  void _onVerticalDragUpdate(DragUpdateDetails details, double screenHeight) {
    final delta = -details.primaryDelta! / (screenHeight * 0.5);
    _verticalHUDTimer?.cancel();
    setState(() {
      if (_isDraggingLeft) {
        _brightness = (_brightness + delta).clamp(0.01, 1.0);
        _showBrightnessHUD = true;
        _showVolumeHUD = false;
        _nativeChannel.invokeMethod('setBrightness', {'brightness': _brightness});
      } else {
        _volume = (_volume + delta).clamp(0.0, 1.0);
        _showVolumeHUD = true;
        _showBrightnessHUD = false;
        _nativeChannel.invokeMethod('setVolume', {'volume': _volume});
        _videoPlayerController?.setVolume(_volume);
      }
    });
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    _verticalHUDTimer?.cancel();
    _verticalHUDTimer = Timer(const Duration(milliseconds: 1000), () {
      if (mounted) {
        setState(() {
          _showBrightnessHUD = false;
          _showVolumeHUD = false;
        });
      }
    });

    // 🚀 Smooth Swipe-Down gesture on player viewport minimizes to Mini Player!
    if (details.primaryVelocity != null && details.primaryVelocity! > 350) {
      _onBackButtonPressed();
    }
  }

  String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes % 60;
    final seconds = d.inSeconds % 60;
    if (hours > 0) {
      return "$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}";
    }
    return "${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}";
  }

  /// Automatically monitors and syncs the exact, true video duration from active player to LinkProvider & Firestore
  void _checkAndSyncRealDuration(Duration d) {
    if (d <= Duration.zero || _isDisposed || !mounted) return;
    final formatted = _formatDuration(d);
    if (formatted.isEmpty || formatted == "00:00" || formatted == "0:00") return;

    // Check if already synchronized for this link in this session
    if (_lastSyncedDurationForLinkId == _currentLink.id && _currentLink.duration == formatted) {
      return;
    }

    if (_currentLink.duration != null && _currentLink.duration!.trim() == formatted) {
      _lastSyncedDurationForLinkId = _currentLink.id;
      return;
    }

    _lastSyncedDurationForLinkId = _currentLink.id;

    if (mounted) {
      setState(() {
        _currentLink = _currentLink.copyWith(duration: formatted);
      });
    }

    try {
      if (mounted && _currentLink.id.isNotEmpty) {
        context.read<LinkProvider>().updateVideoDuration(_currentLink.id, formatted);
      }
    } catch (e) {
      debugPrint("Failed to sync video duration: $e");
    }
  }

  void _onHorizontalDragStart(DragStartDetails details) {
    _dragAccumulator = 0.0;
    _swipeHUDTimer?.cancel();
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    _dragAccumulator += details.primaryDelta ?? 0;

    final controller = _videoPlayerController;
    if (controller == null || !controller.value.isInitialized) return;

    final duration = controller.value.duration;
    if (duration <= Duration.zero) return;

    // Calculate skip seconds (10s per 70px drag)
    final secondsDelta = (_dragAccumulator / 70.0 * 10).round();
    if (secondsDelta == 0) return;

    final newPos = controller.value.position + Duration(seconds: secondsDelta);
    final clampedPos = newPos < Duration.zero
        ? Duration.zero
        : (newPos > duration ? duration : newPos);

    _swipeHUDTimer?.cancel();
    setState(() {
      _showSwipeHUD = true;
      _swipeHUDIcon = secondsDelta > 0 ? Icons.fast_forward_rounded : Icons.fast_rewind_rounded;
      _swipeHUDText = "${secondsDelta > 0 ? '+' : ''}${secondsDelta}s";
      _swipeHUDSubtext = "${_formatDuration(clampedPos)} / ${_formatDuration(duration)}";
    });
  }

  void _onHorizontalDragEnd(DragEndDetails details) {
    if (_dragAccumulator.abs() < 25) {
      _dragAccumulator = 0.0;
      _swipeHUDTimer?.cancel();
      _swipeHUDTimer = Timer(const Duration(milliseconds: 600), () {
        if (mounted) {
          setState(() {
            _showSwipeHUD = false;
          });
        }
      });
      return;
    }

    final controller = _videoPlayerController;
    if (controller == null || !controller.value.isInitialized) return;

    final duration = controller.value.duration;
    if (duration <= Duration.zero) return;

    final secondsDelta = (_dragAccumulator / 70.0 * 10).round();
    if (secondsDelta != 0) {
      final newPos = controller.value.position + Duration(seconds: secondsDelta);
      final clampedPos = newPos < Duration.zero
          ? Duration.zero
          : (newPos > duration ? duration : newPos);

      controller.seekTo(clampedPos);
    }

    _swipeHUDTimer?.cancel();
    _swipeHUDTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted) {
        setState(() {
          _showSwipeHUD = false;
        });
      }
    });

    _dragAccumulator = 0.0;
  }

  void _cancelDownload() {
    if (_cancelToken != null) {
      _cancelToken!.cancel();
    }
    DownloadNotificationService.showCancelledNotification();
    if (mounted) {
      setState(() {
        _isDownloading = false;
        _downloadProgress = 0.0;
        _downloadStatusText = "Download cancelled";
      });
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("❌ Video download cancelled"),
          backgroundColor: AppColors.danger,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  bool _isInSystemPipMode = false;
  void Function()? _pipModeUnsubscribe;
  void Function()? _pipActionUnsubscribe;

  void _setupPipListener() {
    _pipModeUnsubscribe?.call();
    _pipActionUnsubscribe?.call();

    _pipModeUnsubscribe = PipService.listenPipMode((isPip) {
      if (mounted) {
        setState(() {
          _isInSystemPipMode = isPip;
        });
      }
    });

    _pipActionUnsubscribe = PipService.listenPipAction((action) {
      if (action == 'play_pause') {
        _toggleActivePlayPause();
      }
    });
  }

  void _toggleActivePlayPause() {
    if (_isYouTube && _youtubeController != null) {
      if (_youtubeController!.value.isPlaying) {
        _youtubeController!.pause();
      } else {
        _youtubeController!.play();
      }
    } else if (_videoPlayerController != null) {
      if (_videoPlayerController!.value.isPlaying) {
        _videoPlayerController!.pause();
        _chewieController?.pause();
      } else {
        _videoPlayerController!.play();
      }
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    PlaybackSettingsService.loadSettings();
    _setupPipListener();
    _currentLink = widget.link;
    _playlist = widget.playlist ?? [widget.link];
    _playlistIndex = widget.playlistIndex;

    if (widget.existingVideoPlayerController != null || widget.existingYoutubeController != null) {
      _videoPlayerController = widget.existingVideoPlayerController;
      _chewieController = widget.existingChewieController;
      _youtubeController = widget.existingYoutubeController;
      _isYouTube = widget.existingIsYouTube ?? false;
      _isInitializing = false;

      if (_isYouTube && _youtubeController != null) {
        _youtubeController!.addListener(_onYouTubeUpdate);
      }

      if (_videoPlayerController != null) {
        _videoPlayerController!.addListener(_onVideoUpdate);
        if (_chewieController == null && _videoPlayerController!.value.isInitialized) {
          _chewieController = ChewieController(
            videoPlayerController: _videoPlayerController!,
            aspectRatio: _videoPlayerController!.value.aspectRatio > 0
                ? _videoPlayerController!.value.aspectRatio
                : 16 / 9,
            autoPlay: _videoPlayerController!.value.isPlaying,
            looping: false,
            allowFullScreen: true,
            allowedScreenSleep: false,
            allowPlaybackSpeedChanging: true,
            routePageBuilder: (context, animation, secondaryAnimation, controllerProvider) {
              return FullScreenVideoPlayer(
                controller: _videoPlayerController!,
                isPortrait: _currentLink.isPortrait,
              );
            },
            bufferingBuilder: (context) => Center(
              child: CircularProgressIndicator(
                strokeWidth: 3.0,
                valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryLight),
              ),
            ),
            materialProgressColors: ChewieProgressColors(
              playedColor: AppColors.primary,
              handleColor: AppColors.primaryLight,
              backgroundColor: Colors.white24,
              bufferedColor: AppColors.primaryLight.withValues(alpha: 0.4),
            ),
          );
        }
      }
    } else {
      _initializePlayer();
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<LinkProvider>().recordVideoPlay(_currentLink.id, link: _currentLink);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    final bool isBackgroundPlay = PlaybackSettingsService.backgroundPlay;

    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      final bool wasPlaying = (_isYouTube && _youtubeController != null)
          ? _youtubeController!.value.isPlaying
          : (_videoPlayerController != null && _videoPlayerController!.value.isPlaying);

      if (isBackgroundPlay && wasPlaying) {
        // Keep video/audio stream playing smoothly in background ONLY if it was actively playing
        if (_videoPlayerController != null && _videoPlayerController!.value.isInitialized) {
          _videoPlayerController!.play();
        }
        if (_youtubeController != null) {
          _youtubeController!.play();
        }
      } else {
        // Explicitly pause playback if background play is disabled OR if video was paused
        try {
          _videoPlayerController?.pause();
          _chewieController?.pause();
          _youtubeController?.pause();
        } catch (_) {}
        PipService.setPipEnabled(enabled: false, isPlaying: false);
      }
    } else if (state == AppLifecycleState.resumed) {
      final isPlaying = (_isYouTube && _youtubeController != null)
          ? _youtubeController!.value.isPlaying
          : (_videoPlayerController != null && _videoPlayerController!.value.isPlaying);
      PipService.setPipEnabled(
        enabled: PlaybackSettingsService.showMiniPlayer && isPlaying,
        isPlaying: isPlaying,
      );
    }
  }

  /// Extracts YouTube video ID from various YouTube URL formats
  static String? extractYouTubeId(String url) {
    return YoutubePlayer.convertUrlToId(url);
  }

  /// Checks if the URL is a YouTube URL
  static bool isYouTubeUrl(String url) {
    final lower = url.toLowerCase();
    return lower.contains('youtube.com/watch') ||
        lower.contains('youtu.be/') ||
        lower.contains('youtube.com/shorts/') ||
        lower.contains('youtube.com/embed/');
  }

  /// Checks if URL is a direct playble media file (.mp4, .m3u8, etc)
  static bool isDirectMediaUrl(String url) {
    final lower = url.toLowerCase();
    return lower.contains('.mp4') ||
        lower.contains('.m3u8') ||
        lower.contains('.mov') ||
        lower.contains('.flv') ||
        lower.contains('.webm') ||
        lower.contains('.m4v') ||
        lower.contains('.avi') ||
        lower.contains('.mkv');
  }

  bool _isDisposed = false;

  void _stopAndDisposeImmediately() {
    _playerToastTimer?.cancel();
    try {
      _videoPlayerController?.pause();
      _chewieController?.pause();
      _youtubeController?.pause();
    } catch (_) {}
    _disposeControllers();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pipModeUnsubscribe?.call();
    _pipActionUnsubscribe?.call();
    _doubleTapTimer?.cancel();
    _swipeHUDTimer?.cancel();
    _verticalHUDTimer?.cancel();
    _playerToastTimer?.cancel();
    _isDisposed = true;

    // Reset window brightness back to system default normal brightness on closing player
    try {
      _nativeChannel.invokeMethod('resetBrightness');
    } catch (_) {}

    // Only disable PipService and stop controllers if they weren't transferred to mini player
    if (_videoPlayerController != null || _chewieController != null || _youtubeController != null) {
      _videoPlayerController?.removeListener(_onVideoUpdate);
      _youtubeController?.removeListener(_onYouTubeUpdate);
      PipService.setPipEnabled(enabled: false, isPlaying: false);
      _stopAndDisposeImmediately();
    }
    super.dispose();
  }


  void _disposeControllers() {
    _videoPlayerController?.removeListener(_onVideoUpdate);
    _videoPlayerController?.dispose();
    _videoPlayerController = null;
    _chewieController?.dispose();
    _chewieController = null;
    _youtubeController?.removeListener(_onYouTubeUpdate);
    _youtubeController?.dispose();
    _youtubeController = null;
    _webViewController = null;
    _isWebPlayer = false;
  }

  Future<void> _checkWebForDirectVideoUrl(WebViewController webController) async {
    for (int i = 0; i < 25; i++) {
      if (_isDisposed || !mounted || !_isWebPlayer) return;
      await Future.delayed(Duration(milliseconds: 500 * (i + 1)));
      if (_isDisposed || !mounted || !_isWebPlayer) return;

      try {
        final result = await webController.runJavaScriptReturningResult(r'''
          (function() {
            // 1. Check top-level <video> elements
            var videos = document.querySelectorAll('video');
            for (var v = 0; v < videos.length; v++) {
              var src = videos[v].currentSrc || videos[v].src;
              if (src && src.startsWith('http') && !src.startsWith('blob:')) {
                return src;
              }
            }
            // 2. Check <video source> elements
            var sources = document.querySelectorAll('video source');
            for (var i = 0; i < sources.length; i++) {
              if (sources[i].src && sources[i].src.startsWith('http')) {
                return sources[i].src;
              }
            }
            // 3. Check JWPlayer / VideoJS API instances
            try {
              if (window.jwplayer && typeof window.jwplayer === 'function') {
                var jw = window.jwplayer();
                if (jw && jw.getPlaylist) {
                  var pl = jw.getPlaylist();
                  if (pl && pl[0] && pl[0].file) return pl[0].file;
                }
              }
            } catch(e) {}
            // 4. Check player-x.php?q= base64 payload in DOM
            try {
              var html = document.documentElement.innerHTML;
              var qm = html.match(/player-x\.php\?q=([A-Za-z0-9+/=]+)/i);
              if (qm && qm[1]) {
                var decoded = atob(qm[1]);
                var sm = decoded.match(/src=["']([^"']+\.mp4[^"']*)["']/i);
                if (sm && sm[1]) return sm[1];
              }
              var m = html.match(/(https?:\/\/[^\s"'<>]+\.(?:mp4|m3u8)[^\s"'<>]*)/i);
              if (m && m[1]) return m[1];
            } catch(e) {}
            // 5. Check inside nested iframes
            try {
              var frames = document.querySelectorAll('iframe');
              for (var f = 0; f < frames.length; f++) {
                try {
                  var iDoc = frames[f].contentDocument || frames[f].contentWindow.document;
                  var iVideos = iDoc.querySelectorAll('video');
                  for (var iv = 0; iv < iVideos.length; iv++) {
                    var isrc = iVideos[iv].currentSrc || iVideos[iv].src;
                    if (isrc && isrc.startsWith('http') && !isrc.startsWith('blob:')) {
                      return isrc;
                    }
                  }
                  var iSources = iDoc.querySelectorAll('video source');
                  for (var is = 0; is < iSources.length; is++) {
                    if (iSources[is].src && iSources[is].src.startsWith('http')) {
                      return iSources[is].src;
                    }
                  }
                } catch(e) {}
              }
            } catch(e) {}
            return '';
          })();
        ''');

        String directUrl = result.toString().replaceAll('"', '').replaceAll(r'\"', '').trim();
        if (directUrl.isNotEmpty && directUrl.startsWith('http')) {
          debugPrint("🚀 DIRECT STREAM EXTRACTED VIA BACKGROUND SNIFFER: $directUrl");
          final success = await _tryPlay(directUrl);
          if (success && mounted) {
            setState(() {
              _isWebPlayer = false;
              _webViewController = null;
            });
            _showInPlayerToast("Direct HD stream active!");
            return;
          }
        }
      } catch (e) {
        debugPrint("JS extract error: $e");
      }
    }

    // Gracefully stop background web extraction if direct stream sniffer timed out
    if (mounted && _isWebPlayer) {
      setState(() {
        _isWebPlayer = false;
        _webViewController = null;
        _isInitializing = false;
        _errorMessage =
            "Could not extract direct video stream natively.\nNetwork restricted or website stream protected. Tap Retry to try again.";
      });
    }
  }

  void _initWebPlayer(String url) {
    _disposeControllers();
    String targetUrl = url;
    final lower = url.toLowerCase();

    // Instagram: convert to embed URL
    if (lower.contains('instagram.com') || lower.contains('instagr.am')) {
      final RegExp regExp = RegExp(r'instagram\.com/(?:p|reel|tv)/([^/?#&]+)', caseSensitive: false);
      final match = regExp.firstMatch(url);
      if (match != null) {
        final shortcode = match.group(1)!;
        targetUrl = "https://www.instagram.com/p/$shortcode/embed/captioned/";
      } else if (!targetUrl.contains('/embed')) {
        targetUrl = targetUrl.endsWith('/') ? '${targetUrl}embed/captioned/' : '$targetUrl/embed/captioned/';
      }
    }

    // Determine appropriate Referer for the target URL
    String referer = 'https://www.google.com/';
    if (lower.contains('instagram.com') || lower.contains('instagr.am')) {
      referer = 'https://www.instagram.com/';
    } else if (lower.contains('vidsrc.')) {
      referer = 'https://vidsrc.pm/';
    } else if (lower.contains('nextgencloudfabric')) {
      referer = 'https://vidsrc.pm/';
    } else if (lower.contains('hdmovieschannel') || lower.contains('allmovieland')) {
      referer = 'https://hdmovieschannel.com/';
    }

    final controller = WebViewController();
    controller
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (String url) {},
          onPageFinished: (String url) {
            _checkWebForDirectVideoUrl(controller);
          },
          onWebResourceError: (WebResourceError error) {},
        ),
      )
      ..loadRequest(
        Uri.parse(targetUrl),
        headers: {
          'User-Agent':
              'Mozilla/5.0 (Linux; Android 13; SM-S918B) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36',
          'Referer': referer,
        },
      );

    if (mounted) {
      setState(() {
        _webViewController = controller;
        _isWebPlayer = true;
        _isYouTube = false;
        _isInitializing = false;
        _errorMessage = null;
        _statusMessage = "Connecting to stream server...";
      });

      // Show a toast so user knows what's happening with JS-protected embeds
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _isWebPlayer) {
          _showInPlayerToast(
            "🔍 Extracting direct stream... this may take a few seconds",
            duration: const Duration(seconds: 6),
          );
        }
      });
    }
  }

  bool _isReExtracting = false;
  bool _wasBuffering = false;

  String? _playerToastMessage;
  bool _showPlayerToast = false;
  Timer? _playerToastTimer;

  void _showInPlayerToast(String message, {Duration duration = const Duration(seconds: 3)}) {
    _playerToastTimer?.cancel();
    if (!mounted) return;
    setState(() {
      _playerToastMessage = message;
      _showPlayerToast = true;
    });
    _playerToastTimer = Timer(duration, () {
      if (mounted) {
        setState(() => _showPlayerToast = false);
      }
    });
  }

  int _bufferingEventCount = 0;
  DateTime? _lastBufferingEventTime;
  bool _hasAutoSwitchedLowQuality = false;

  void _onVideoUpdate() {
    if (_videoPlayerController == null || !mounted) return;
    final value = _videoPlayerController!.value;

    final isPlaying = value.isPlaying;
    PipService.setPipEnabled(
      enabled: PlaybackSettingsService.showMiniPlayer && isPlaying,
      isPlaying: isPlaying,
    );

    if (value.isInitialized && value.position > Duration.zero) {
      _lastKnownPosition = value.position;
    }

    // ⏱️ Auto-monitor & sync 100% accurate video duration from player directly
    if (value.isInitialized && value.duration > Duration.zero) {
      _checkAndSyncRealDuration(value.duration);
    }

    if (value.hasError && !_isReExtracting) {
      debugPrint("ExoPlayer playback error detected: ${value.errorDescription}");
      _reExtractAndPlay();
      return;
    }

    // Auto-next: video finished playing
    if (value.isInitialized &&
        !value.isPlaying &&
        !_userPaused &&
        value.duration > Duration.zero &&
        value.position >= value.duration &&
        !_isAutoNextPending) {
      _playNext();
      return;
    }

    // Instant playback auto-resume once target seek byte range finishes buffering
    if (value.isInitialized && _wasBuffering && !value.isBuffering && !_userPaused) {
      _wasBuffering = false;
      _videoPlayerController!.play();
    } else if (value.isBuffering) {
      if (!_wasBuffering) {
        _wasBuffering = true;
        _handleLowNetworkBuffering();
      }
    }
  }

  void _handleLowNetworkBuffering() {
    final now = DateTime.now();
    if (_lastBufferingEventTime == null || now.difference(_lastBufferingEventTime!).inSeconds > 30) {
      _bufferingEventCount = 1;
    } else {
      _bufferingEventCount++;
    }
    _lastBufferingEventTime = now;

    // Gentle toast if persistent network buffer delay is detected without disposing active controller
    if (_bufferingEventCount >= 4 && !_hasAutoSwitchedLowQuality) {
      _hasAutoSwitchedLowQuality = true;
      _showInPlayerToast("⚡ Network buffer optimization active (Smoothing stream)", duration: const Duration(seconds: 3));
    }
  }

  /// Plays the next video in the playlist, if available
  void _playNext() {
    if (_isAutoNextPending) return;
    final nextIndex = _playlistIndex + 1;
    if (nextIndex >= _playlist.length) return; // no more videos

    setState(() => _isAutoNextPending = true);

    final nextLink = _playlist[nextIndex];
    // Small delay so the user sees the "ended" state briefly
    Future.delayed(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      _disposeControllers();
      setState(() {
        _playlistIndex = nextIndex;
        _currentLink = nextLink;
        _isInitializing = true;
        _isAutoNextPending = false;
        _isReExtracting = false;
        _lastKnownPosition = Duration.zero;
        _selectedQuality = "Auto (Adaptive)";
        _parsedQualities.clear();
        _errorMessage = null;
        _statusMessage = "Loading next video...";
      });
      _initializePlayer();
      context.read<LinkProvider>().recordVideoPlay(nextLink.id, link: nextLink);
    });
  }

  /// Plays a specific video from the playlist by index
  void _playAtIndex(int index) {
    if (index < 0 || index >= _playlist.length || index == _playlistIndex) return;
    _disposeControllers();
    setState(() {
      _playlistIndex = index;
      _currentLink = _playlist[index];
      _isInitializing = true;
      _isAutoNextPending = false;
      _isReExtracting = false;
      _lastKnownPosition = Duration.zero;
      _selectedQuality = "Auto (Adaptive)";
      _parsedQualities.clear();
      _errorMessage = null;
      _statusMessage = "Loading video...";
    });
    _initializePlayer();
    context.read<LinkProvider>().recordVideoPlay(_playlist[index].id, link: _playlist[index]);
  }

  Future<void> _reExtractAndPlay() async {
    if (_isReExtracting) return;
    _isReExtracting = true;

    // Save exact playback position BEFORE disposing current controllers
    final lastPos = (_videoPlayerController != null && _videoPlayerController!.value.position > Duration.zero)
        ? _videoPlayerController!.value.position
        : _lastKnownPosition;

    _disposeControllers();
    if (mounted) {
      setState(() {
        _isInitializing = true;
        _errorMessage = null;
        _statusMessage = "Stream link expired. Re-extracting fresh video stream...";
      });
      _showInPlayerToast("🔄 Stream expired — Auto re-extracting...");
    }

    try {
      final result = await UrlExtractorService.extractMediaUrl(_currentLink.originalUrl);
      if (!mounted) return;

      if (result.extractedMp4Url != null && result.extractedMp4Url!.isNotEmpty) {
        final updatedLink = _currentLink.copyWith(
          extractedMp4Url: result.extractedMp4Url,
          thumbnailUrl: (result.thumbnailUrl != null && result.thumbnailUrl!.isNotEmpty && !_currentLink.hasCustomThumbnail)
              ? result.thumbnailUrl!
              : _currentLink.thumbnailUrl,
          title: (result.title != null && result.title!.isNotEmpty && !_currentLink.hasCustomTitle)
              ? result.title!
              : _currentLink.title,
          category: (result.category != null && result.category!.isNotEmpty && result.category != 'Other')
              ? result.category!
              : _currentLink.category,
          duration: (result.duration != null && result.duration!.isNotEmpty)
              ? result.duration
              : _currentLink.duration,
          videoUploadDate: (result.videoUploadDate != null && result.videoUploadDate!.isNotEmpty)
              ? result.videoUploadDate
              : _currentLink.videoUploadDate,
          extractedAt: DateTime.now(),
        );
        setState(() => _currentLink = updatedLink);
        context.read<LinkProvider>().updateLink(updatedLink);
        context.read<AlbumProvider>().updateCachedLinkInAlbums(updatedLink);

        final ok = await _tryPlay(result.extractedMp4Url!, startAtPosition: lastPos);
        if (ok) {
          _isReExtracting = false;
          final mins = lastPos.inMinutes;
          final secs = (lastPos.inSeconds % 60).toString().padLeft(2, '0');
          _showInPlayerToast("✅ Auto-resumed from $mins:$secs");
          return;
        }
      }
    } catch (_) {}

    if (mounted) {
      setState(() {
        _isInitializing = false;
        _errorMessage =
            "🔒 Connection Reset / ISP Blocked (SSL Handshake Failed)\n\nIf adult video streams (Pornhub / phncdn) are restricted by your ISP (Jio/Airtel/Vi), please turn on a VPN or try another Wi-Fi network.";
      });
    }
    _isReExtracting = false;
  }

  // ── Initialize YouTube Player ──────────────────────────────────────────────
  void _initYouTubePlayer(String videoId) {
    final fullYtUrl = "https://www.youtube.com/watch?v=$videoId";

    _youtubeController = YoutubePlayerController(
      initialVideoId: videoId,
      flags: const YoutubePlayerFlags(
        autoPlay: true,
        mute: false,
        enableCaption: true,
        forceHD: true,
      ),
    );

    _youtubeController!.addListener(_onYouTubeUpdate);

    if (mounted) {
      setState(() {
        _isYouTube = true;
        _isInitializing = false;
        _errorMessage = null;
        _selectedQuality = "Auto (Adaptive)";
        _parsedQualities.clear();
        _parsedQualities["Auto (Adaptive)"] = fullYtUrl;
      });
    }
  }

  void _onYouTubeUpdate() {
    if (_youtubeController == null || !mounted || !_isYouTube) return;
    final value = _youtubeController!.value;

    final isPlaying = value.isPlaying;
    PipService.setPipEnabled(
      enabled: PlaybackSettingsService.showMiniPlayer && isPlaying,
      isPlaying: isPlaying,
      aspectRatio: 16.0 / 9.0,
    );

    // Auto-monitor & sync YouTube duration
    if (_youtubeController != null && _youtubeController!.metadata.duration > Duration.zero) {
      _checkAndSyncRealDuration(_youtubeController!.metadata.duration);
    }

    // Auto-play next on YouTube completion
    if (value.playerState == PlayerState.ended && !_isAutoNextPending) {
      _playNext();
    }
  }

  Future<void> _fetchAndParseQualities(String masterUrl) async {
    _parsedQualities.clear();
    _parsedQualities["Auto (Adaptive)"] = masterUrl;

    if (!masterUrl.toLowerCase().contains('.m3u8')) {
      return;
    }

    try {
      final Map<String, String> headers = {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36',
        'Accept': '*/*',
      };
      final origUrl = _currentLink.originalUrl;
      if (origUrl.isNotEmpty) {
        headers['Referer'] = origUrl;
        try {
          final uri = Uri.parse(origUrl);
          headers['Origin'] = '${uri.scheme}://${uri.host}';
        } catch (_) {}
      }

      final response = await http.get(
        Uri.parse(masterUrl),
        headers: headers,
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final body = response.body;
        final lines = body.split('\n');
        final baseUri = Uri.parse(masterUrl);

        for (int i = 0; i < lines.length - 1; i++) {
          final line = lines[i].trim();
          if (line.startsWith('#EXT-X-STREAM-INF:')) {
            String? label;
            final resMatch = RegExp(r'RESOLUTION=(\d+)x(\d+)', caseSensitive: false).firstMatch(line);
            if (resMatch != null) {
              label = "${resMatch.group(2)}p";
            } else {
              final nameMatch = RegExp(r'NAME="?([^",]+)"?', caseSensitive: false).firstMatch(line);
              if (nameMatch != null) {
                label = nameMatch.group(1);
              } else {
                final bwMatch = RegExp(r'BANDWIDTH=(\d+)', caseSensitive: false).firstMatch(line);
                if (bwMatch != null) {
                  final bw = int.tryParse(bwMatch.group(1)!) ?? 0;
                  if (bw > 3000000) {
                    label = "1080p";
                  } else if (bw > 1500000) {
                    label = "720p";
                  } else if (bw > 800000) {
                    label = "480p";
                  } else {
                    label = "360p";
                  }
                }
              }
            }

            if (label != null && label.isNotEmpty) {
              // Get sub-playlist stream URL on next line
              for (int j = i + 1; j < lines.length; j++) {
                final subUrlLine = lines[j].trim();
                if (subUrlLine.isNotEmpty && !subUrlLine.startsWith('#')) {
                  String absoluteSubUrl = subUrlLine;
                  if (!subUrlLine.startsWith('http')) {
                    final resolved = baseUri.resolve(subUrlLine);
                    absoluteSubUrl = resolved.toString();
                  }
                  _parsedQualities[label] = absoluteSubUrl;
                  break;
                }
              }
            }
          }
        }
      }
    } catch (_) {}
  }

  bool _isDiscoveringQualities = false;

  /// Non-blocking background worker to discover extra video qualities (1080p, 720p, etc.)
  /// while video playback is already running.
  Future<void> _discoverQualitiesInBackground(String masterUrl) async {
    if (_isDiscoveringQualities) return;
    _isDiscoveringQualities = true;

    try {
      final initialCount = _parsedQualities.length;
      await _fetchAndParseQualities(masterUrl);

      if (!mounted) {
        _isDiscoveringQualities = false;
        return;
      }

      if (_parsedQualities.length > initialCount) {
        setState(() {}); // refresh UI for quality picker

        final newQualities = _parsedQualities.keys
            .where((k) => k != "Auto (Adaptive)")
            .join(", ");

        if (newQualities.isNotEmpty) {
          _showInPlayerToast("✨ Qualities found: $newQualities");
        }
      }
    } catch (_) {
    } finally {
      _isDiscoveringQualities = false;
    }
  }

  /// Whether a URL is a Pornhub CDN stream (phncdn.com)
  bool _isPhnCdn(String url) {
    final lower = url.toLowerCase();
    return lower.contains('phncdn.com') ||
        lower.contains('pornhub.com') ||
        lower.contains('pornhub.org');
  }

  VideoPlayerController _createVideoController(String url, {bool forceHls = false}) {
    final cleanUrl = UrlExtractorService.cleanUrl(url);
    final lowerUrl = cleanUrl.toLowerCase();
    final isMkv = lowerUrl.contains('.mkv') ||
        cleanUrl.contains('filename%3d%22') && lowerUrl.contains('.mkv') ||
        cleanUrl.contains('filename=') && lowerUrl.contains('.mkv');

    VideoFormat? formatHint;
    if (forceHls || lowerUrl.contains('.m3u8') || lowerUrl.contains('hls') || lowerUrl.contains('mpegurl')) {
      formatHint = VideoFormat.hls;
    } else if (isMkv) {
      formatHint = VideoFormat.other;
    }

    // Determine origin page for Referer
    final origUrl = _currentLink.originalUrl;
    String referer = origUrl;
    String origin = '';
    try {
      final origUri = Uri.parse(origUrl);
      origin = '${origUri.scheme}://${origUri.host}';
      // For Pornhub CDN: Referer must be the domain root, NOT the full page URL
      if (_isPhnCdn(cleanUrl)) {
        referer = '$origin/';
      } else if (cleanUrl.contains('indiansexstories')) {
        referer = 'https://www.indiansexstories3.com/';
        origin = 'https://www.indiansexstories3.com';
      } else if (cleanUrl.contains('eporner') || cleanUrl.contains('gvideo')) {
        referer = 'https://www.eporner.com/';
        origin = 'https://www.eporner.com';
      } else if (cleanUrl.contains('acek-cdn.com') || cleanUrl.contains('hdstream')) {
        referer = origUrl.contains('/file/')
            ? origUrl.replaceAll('/file/', '/embed/')
            : '$origin/';
      } else if (cleanUrl.contains('hdm2') || cleanUrl.contains('hdmovie2')) {
        referer = 'https://hdm2.ink/';
      } else if (cleanUrl.contains('ok.ru') || cleanUrl.contains('okcdn.ru')) {
        referer = 'https://ok.ru/';
        origin = 'https://ok.ru';
      } else if (cleanUrl.contains('molop.art') || cleanUrl.contains('streamembed')) {
        referer = 'https://molop.art/';
        origin = 'https://molop.art';
      }
    } catch (_) {}

    // For KVS engine sites (e.g. freepornvideo.sex) or get_file URLs
    try {
      final streamUri = Uri.parse(cleanUrl);
      if (cleanUrl.contains('indiansexstories') || streamUri.host.contains('indiansexstories')) {
        origin = 'https://${streamUri.host}';
        referer = 'https://${streamUri.host}/';
      } else if (cleanUrl.contains('/get_file/') || streamUri.host.contains('freepornvideo')) {
        origin = 'https://${streamUri.host}';
        final vidMatch = RegExp(r'/(\d+)/(?:\1\.mp4)?').firstMatch(cleanUrl);
        if (vidMatch != null) {
          referer = 'https://${streamUri.host}/embed/${vidMatch.group(1)}/';
        } else if (origUrl.isNotEmpty && origUrl.startsWith('http')) {
          referer = origUrl;
        } else {
          referer = '$origin/';
        }
      }
    } catch (_) {}

    // For Cloudflare R2 / S3 / HubDrive signed storage URLs:
    // Exclude custom Referer, Origin, and Cookie headers so S3 signed URL signature validation
    // and HTTP 206 Partial Content byte-range seeking work seamlessly without resetting to 0:00.
    final isCloudStorage = cleanUrl.contains('cloudflarestorage.com') ||
        cleanUrl.contains('amazonaws.com') ||
        cleanUrl.contains('storage.googleapis.com') ||
        cleanUrl.contains('hubdrive') ||
        cleanUrl.contains('hubcloud');

    final Map<String, String> headers = {
      'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
      'Accept': lowerUrl.contains('.mkv')
          ? 'video/x-matroska,video/webm,video/*;q=0.9,*/*;q=0.8'
          : 'video/mp4,video/*;q=0.9,*/*;q=0.8',
      'Accept-Encoding': 'identity',
      'Accept-Language': 'en-US,en;q=0.9',
      'Connection': 'keep-alive',
      'Range': 'bytes=0-',
      'Cache-Control': 'no-cache',
    };

    final isInstagram = cleanUrl.contains('instagram.com') || cleanUrl.contains('cdninstagram.com');

    if (isInstagram) {
      headers['Referer'] = 'https://www.instagram.com/';
      headers['Origin'] = 'https://www.instagram.com';
    } else if (!isCloudStorage) {
      headers['Cookie'] =
          'platform=pc; ageVerified=1; hasVisited=1; cookiesBannerSeen=1; accessAgeDisclaimerPH=1; RTA=1; age_verified=1; disclaimer=1; IS_MOBILE=0';
      if (referer.isNotEmpty) {
        headers['Referer'] = referer;
      } else if (cleanUrl.contains('pussyspace') || cleanUrl.contains('workers.dev')) {
        headers['Referer'] = 'https://www.pussyspace.com/';
      }
      if (origin.isNotEmpty) {
        headers['Origin'] = origin;
      } else if (cleanUrl.contains('pussyspace') || cleanUrl.contains('workers.dev')) {
        headers['Origin'] = 'https://www.pussyspace.com';
      }
    }

    return VideoPlayerController.networkUrl(
      Uri.parse(cleanUrl),
      formatHint: formatHint,
      httpHeaders: headers,
      videoPlayerOptions: VideoPlayerOptions(
        allowBackgroundPlayback: PlaybackSettingsService.backgroundPlay,
        mixWithOthers: true,
      ),
    );
  }



  Future<void> _changeQuality(String label, String url) async {
    if (_selectedQuality == label) return;

    final currentPosition = _isYouTube
        ? (_youtubeController?.value.position ?? Duration.zero)
        : (_videoPlayerController?.value.position ?? Duration.zero);

    setState(() {
      _selectedQuality = label;
      _isInitializing = true;
      _errorMessage = null;
      _statusMessage = "Switching quality to $label...";
    });

    // If switching back to YouTube Auto Adaptive player
    final ytId = YoutubePlayer.convertUrlToId(_currentLink.originalUrl);
    if (label == "Auto (Adaptive)" && ytId != null && ytId.isNotEmpty) {
      _disposeControllers();
      _initYouTubePlayer(ytId);
      return;
    }

    _disposeControllers();

    try {
      final isHlsStream = url.toLowerCase().contains('.m3u8') ||
          url.toLowerCase().contains('hls') ||
          url.toLowerCase().contains('mpegurl');
      final controller = _createVideoController(url, forceHls: isHlsStream);

      controller.addListener(_onVideoUpdate);
      await controller.initialize();

      final chewie = ChewieController(
        videoPlayerController: controller,
        aspectRatio: controller.value.aspectRatio > 0
            ? controller.value.aspectRatio
            : 16 / 9,
        autoPlay: true,
        startAt: currentPosition,
        looping: false,
        allowFullScreen: true,
        allowedScreenSleep: false,
        allowPlaybackSpeedChanging: true,
        routePageBuilder: (context, animation, secondaryAnimation, controllerProvider) {
          return _buildFullScreenRoute(context, controller);
        },
        bufferingBuilder: (context) => Center(
          child: CircularProgressIndicator(
            strokeWidth: 3.0,
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryLight),
          ),
        ),
        materialProgressColors: ChewieProgressColors(
          playedColor: AppColors.primary,
          handleColor: AppColors.primaryLight,
          backgroundColor: Colors.white24,
          bufferedColor: AppColors.primaryLight.withValues(alpha: 0.4),
        ),
      );

      if (mounted) {
        setState(() {
          _isYouTube = false;
          _videoPlayerController = controller;
          _chewieController = chewie;
          _isInitializing = false;
        });
        if (controller.value.isInitialized && controller.value.duration > Duration.zero) {
          _checkAndSyncRealDuration(controller.value.duration);
        }
        _showInPlayerToast("🎬 Quality set to: $label");
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isInitializing = false;
          _errorMessage = "Failed to switch quality to $label. Falling back.";
        });
      }
      _initializePlayer();
    }
  }

  // ── Try playing a direct URL with Chewie ──────────────────────────────────
  Future<bool> _tryPlay(String url, {Duration? startAtPosition}) async {
    _disposeControllers();
    if (!_parsedQualities.containsKey("Auto (Adaptive)")) {
      _parsedQualities["Auto (Adaptive)"] = url;
    }

    final cleanUrl = UrlExtractorService.cleanUrl(url);
    final lowerUrl = cleanUrl.toLowerCase();

    try {
      VideoPlayerController controller = _createVideoController(url);

      try {
        await controller.initialize();
      } catch (_) {}

      if (_isDisposed || !mounted) {
        try {
          controller.dispose();
        } catch (_) {}
        return false;
      }

      // Retry with explicit HLS format hint ONLY if progressive MP4 sniffing failed and URL is NOT a direct .mp4
      if (controller.value.hasError && !lowerUrl.contains('.mp4')) {
        try {
          controller.dispose();
        } catch (_) {}
        controller = _createVideoController(url, forceHls: true);
        try {
          await controller.initialize();
        } catch (_) {}

        if (_isDisposed || !mounted) {
          try {
            controller.dispose();
          } catch (_) {}
          return false;
        }
      }

      // Auto-retry with Worker Proxy if direct native player failed (Connection Reset / ISP block on adult & restricted CDNs)
      if (controller.value.hasError &&
          !lowerUrl.contains('workers.dev') &&
          AppConstants.cloudflareWorkerUrl.isNotEmpty) {
        try {
          controller.dispose();
        } catch (_) {}

        String targetReferer = _currentLink.originalUrl;
        if (cleanUrl.contains('pussyspace')) {
          targetReferer = 'https://www.pussyspace.com/';
        } else if (cleanUrl.contains('indiansexstories')) {
          targetReferer = 'https://www.indiansexstories3.com/';
        } else if (cleanUrl.contains('eporner') || cleanUrl.contains('gvideo')) {
          targetReferer = 'https://www.eporner.com/';
        } else {
          try {
            final u = Uri.parse(cleanUrl);
            targetReferer = '${u.scheme}://${u.host}/';
          } catch (_) {}
        }
        final workerProxyUrl =
            '${AppConstants.cloudflareWorkerUrl}/proxy?url=${Uri.encodeComponent(cleanUrl)}&referer=${Uri.encodeComponent(targetReferer)}';
        controller = _createVideoController(workerProxyUrl);
        try {
          await controller.initialize();
        } catch (_) {}

        if (_isDisposed || !mounted) {
          try {
            controller.dispose();
          } catch (_) {}
          return false;
        }
      }

      if (controller.value.hasError || _isDisposed || !mounted) {
        try {
          controller.dispose();
        } catch (_) {}
        return false;
      }

      // Attach listener only after successful initialization
      controller.addListener(_onVideoUpdate);

      final chewie = ChewieController(
        videoPlayerController: controller,
        aspectRatio: controller.value.aspectRatio > 0
            ? controller.value.aspectRatio
            : 16 / 9,
        autoPlay: true,
        startAt: startAtPosition,
        looping: false,
        allowFullScreen: true,
        allowedScreenSleep: false,
        allowPlaybackSpeedChanging: true,
        routePageBuilder: (context, animation, secondaryAnimation, controllerProvider) {
          return _buildFullScreenRoute(context, controller);
        },
        bufferingBuilder: (context) => Center(
          child: CircularProgressIndicator(
            strokeWidth: 3.0,
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryLight),
          ),
        ),
        materialProgressColors: ChewieProgressColors(
          playedColor: AppColors.primary,
          handleColor: AppColors.primaryLight,
          backgroundColor: Colors.white24,
          bufferedColor: AppColors.primaryLight.withValues(alpha: 0.4),
        ),
      );

      if (_isDisposed || !mounted) {
        try {
          chewie.dispose();
          controller.dispose();
        } catch (_) {}
        return false;
      }

      if (mounted) {
        setState(() {
          _isYouTube = false;
          _videoPlayerController = controller;
          _chewieController = chewie;
          _isInitializing = false;
          _errorMessage = null;
        });
        if (controller.value.isInitialized && controller.value.duration > Duration.zero) {
          _checkAndSyncRealDuration(controller.value.duration);
        }
      }

      // 🚀 Instant Playback active: Scan for extra qualities & audio tracks in non-blocking background task
      _discoverQualitiesInBackground(url);
      _fetchAndParseHlsAudioTracks(url);

      return true;
    } catch (_) {
      _disposeControllers();
      return false;
    }
  }

  bool _isWebPlayerUrl(String url) {
    final lower = url.toLowerCase();
    return lower.contains('tiktok.com') ||
        lower.contains('pinterest.com') ||
        lower.contains('pin.it') ||
        lower.contains('hanna427def.com') ||
        lower.contains('play.php') ||
        lower.contains('vidcloud.eu.org') ||
        // Embed servers — WebView+JS sniffer extracts direct stream
        lower.contains('vidsrc.pm') ||
        lower.contains('vidsrc.to') ||
        lower.contains('vidsrc.me') ||
        lower.contains('vidsrc.cc') ||
        lower.contains('vidsrc.net') ||
        lower.contains('nextgencloudfabric.com') ||
        lower.contains('embed.su') ||
        lower.contains('vidlink.pro') ||
        lower.contains('videasy.net') ||
        lower.contains('autoembed.co') ||
        // Only use WebView for /embed/ paths that aren't extractable
        (lower.contains('/embed/') && !lower.contains('youtube.com') && !lower.contains('youtu.be'));
  }

  // ── Main Player Initialization ─────────────────────────────────────────────
  Future<void> _initializePlayer() async {
    if (!mounted) return;
    setState(() {
      _isInitializing = true;
      _isYouTube = false;
      _errorMessage = null;
      _statusMessage = "Loading high-speed video player...";
    });

    final originalUrl = _currentLink.originalUrl;
    final startPosition = _lastKnownPosition;

    // 1. YouTube Direct Fast-Path
    if (isYouTubeUrl(originalUrl)) {
      final videoId = extractYouTubeId(originalUrl);
      if (videoId != null && videoId.isNotEmpty) {
        if (!mounted) return;
        setState(() => _statusMessage = "Connecting to YouTube stream...");
        _initYouTubePlayer(videoId);
        return;
      }
    }

    // 2. Direct Media Fast-Path (.mp4, .m3u8, Bunny CDN, Cloudflare R2, S3 signed, etc.)
    // If originalUrl is ALREADY a direct media stream, play INSTANTLY in milliseconds!
    if (isDirectMediaUrl(originalUrl)) {
      if (!mounted) return;
      setState(() => _statusMessage = "Buffering direct stream...");
      final ok = await _tryPlay(originalUrl, startAtPosition: startPosition);
      if (!mounted) return;
      if (ok) return;
    }

    // 2b. If cached extractedMp4Url is available and valid direct stream, play directly!
    if (_currentLink.extractedMp4Url != null &&
        _currentLink.extractedMp4Url!.isNotEmpty &&
        !_currentLink.extractedMp4Url!.contains('/embed/') &&
        isDirectMediaUrl(_currentLink.extractedMp4Url!)) {
      final ok = await _tryPlay(_currentLink.extractedMp4Url!, startAtPosition: startPosition);
      if (ok) return;
    }

    // 3. Web Player Fast-Path if explicit player URL
    if (_isWebPlayerUrl(originalUrl)) {
      _initWebPlayer(originalUrl);
      return;
    }

    // 4. ON-THE-FLY DIRECT CLIENT EXTRACTION (No Cached Stream Delays)
    // Extract fresh live video stream on-the-fly directly from originalUrl on device!
    if (!mounted) return;
    setState(() {
      _isExtractingInBackground = true;
      _statusMessage = "Extracting high-speed video stream...";
    });

    final result = await UrlExtractorService.extractMediaUrl(originalUrl);

    if (!mounted) return;
    setState(() => _isExtractingInBackground = false);

    if (result.extractedMp4Url != null && isYouTubeUrl(result.extractedMp4Url!)) {
      final videoId = extractYouTubeId(result.extractedMp4Url!);
      if (videoId != null && videoId.isNotEmpty) {
        _initYouTubePlayer(videoId);
        return;
      }
    }

    if (result.qualities != null && result.qualities!.isNotEmpty) {
      _parsedQualities.addAll(result.qualities!);
    }

    if ((result.extractedMp4Url != null && result.extractedMp4Url!.isNotEmpty) ||
        (result.title != null && result.title!.isNotEmpty) ||
        (result.thumbnailUrl != null && result.thumbnailUrl!.isNotEmpty)) {
      final shouldUpdateTitle = !_currentLink.hasCustomTitle &&
          (result.title != null && result.title!.isNotEmpty);
      final shouldUpdateThumb = !_currentLink.hasCustomThumbnail &&
          (result.thumbnailUrl != null && result.thumbnailUrl!.isNotEmpty);

      final updatedLink = _currentLink.copyWith(
        extractedMp4Url: (result.extractedMp4Url != null && result.extractedMp4Url!.isNotEmpty)
            ? result.extractedMp4Url
            : _currentLink.extractedMp4Url,
        title: shouldUpdateTitle ? result.title! : _currentLink.title,
        thumbnailUrl: shouldUpdateThumb ? result.thumbnailUrl! : _currentLink.thumbnailUrl,
        extractedAt: DateTime.now(),
        duration: (result.duration != null && result.duration!.isNotEmpty)
            ? result.duration
            : _currentLink.duration,
        videoUploadDate: (result.videoUploadDate != null && result.videoUploadDate!.isNotEmpty)
            ? result.videoUploadDate
            : _currentLink.videoUploadDate,
      );
      if (!mounted) return;
      setState(() => _currentLink = updatedLink);
      if (mounted) {
        context.read<LinkProvider>().updateLink(updatedLink);
        context.read<AlbumProvider>().updateCachedLinkInAlbums(updatedLink);
      }
    }

    if (result.extractedMp4Url != null && result.extractedMp4Url!.isNotEmpty) {
      if (_isWebPlayerUrl(result.extractedMp4Url!)) {
        _initWebPlayer(result.extractedMp4Url!);
        return;
      }

      if (!mounted) return;
      setState(() => _statusMessage = "Buffering direct MP4...");
      final ok = await _tryPlay(result.extractedMp4Url!, startAtPosition: startPosition);
      if (!mounted) return;
      if (ok) return;

      // Retry with Cloudflare Worker proxy if direct stream playback failed
      if (AppConstants.cloudflareWorkerUrl.isNotEmpty &&
          !result.extractedMp4Url!.contains('workers.dev')) {
        setState(() => _statusMessage = "Bypassing network restrictions via proxy...");
        final workerProxyUrl = '${AppConstants.cloudflareWorkerUrl}/proxy?url=${Uri.encodeComponent(result.extractedMp4Url!)}';
        final proxyOk = await _tryPlay(workerProxyUrl, startAtPosition: startPosition);
        if (!mounted) return;
        if (proxyOk) return;
      }
    }

    if (_isWebPlayerUrl(originalUrl)) {
      _initWebPlayer(originalUrl);
      return;
    }

    if (isDirectMediaUrl(originalUrl)) {
      if (!mounted) return;
      setState(() => _statusMessage = "Buffering original web stream...");
      final fallbackOk = await _tryPlay(originalUrl, startAtPosition: startPosition);
      if (!mounted) return;
      if (fallbackOk) return;
    }

    if (!originalUrl.toLowerCase().endsWith('.mp4') &&
        !originalUrl.toLowerCase().endsWith('.m3u8') &&
        !originalUrl.toLowerCase().endsWith('.mkv') &&
        originalUrl.startsWith('http')) {
      if (mounted) {
        setState(() => _statusMessage = "Loading web stream player...");
      }
      _initWebPlayer(originalUrl);
      return;
    }

    if (mounted) {
      setState(() {
        _isInitializing = false;
        _errorMessage =
            "Could not load native stream. Network restricted or stream link expired. Try refreshing or open Web Player.";
      });
    }
  }

  Map<String, String> _getDownloadHeaders() {
    final Map<String, String> headers = {
      'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36',
      'Accept': '*/*',
      'Connection': 'keep-alive',
    };
    final origUrl = _currentLink.originalUrl;
    final streamUrl = _currentLink.extractedMp4Url ?? '';
    if (streamUrl.contains('ok.ru') || streamUrl.contains('okcdn.ru') || origUrl.contains('mkvfun')) {
      headers['Referer'] = 'https://ok.ru/';
      headers['Origin'] = 'https://ok.ru';
    } else if (origUrl.isNotEmpty) {
      headers['Referer'] = origUrl;
      try {
        final uri = Uri.parse(origUrl);
        headers['Origin'] = '${uri.scheme}://${uri.host}';
      } catch (_) {}
    }
    return headers;
  }

  // ── Video Downloading Handler (Direct Gallery Save) ─────────────────────
  Future<void> _downloadVideo() async {
    if (_isDownloading) return;

    String? downloadUrl;
    if (_selectedQuality != "Auto (Adaptive)" &&
        _parsedQualities.containsKey(_selectedQuality)) {
      downloadUrl = _parsedQualities[_selectedQuality];
    }
    downloadUrl ??= _currentLink.extractedMp4Url;

    // ── Check if YouTube URL ─────────────────────────────────────────────
    if (isYouTubeUrl(_currentLink.originalUrl) ||
        (downloadUrl != null && isYouTubeUrl(downloadUrl))) {
      final ytUrl = isYouTubeUrl(_currentLink.originalUrl)
          ? _currentLink.originalUrl
          : downloadUrl!;
      await _startYouTubeDownload(ytUrl);
      return;
    }

    // ── In-App Stream URL Extractor ──────────────────────────────────────
    if (downloadUrl == null ||
        downloadUrl.isEmpty ||
        (!downloadUrl.toLowerCase().contains('.mp4') &&
            !downloadUrl.toLowerCase().contains('.m3u8'))) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white),
              ),
              SizedBox(width: 10),
              Text("Extracting direct video stream..."),
            ],
          ),
          duration: Duration(seconds: 3),
          backgroundColor: AppColors.primary,
        ),
      );

      final result = await UrlExtractorService.extractMediaUrl(
          _currentLink.originalUrl);
      if (!mounted) return;
      if (result.success &&
          result.extractedMp4Url != null &&
          result.extractedMp4Url!.isNotEmpty) {
        downloadUrl = result.extractedMp4Url;
      } else {
        downloadUrl = _currentLink.originalUrl;
      }
    }

    if (downloadUrl == null || downloadUrl.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("❌ No direct downloadable video stream found."),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    _cancelToken = DownloadCancellationToken();
    DownloadNotificationService.setCancelCallback(_cancelDownload);
    setState(() {
      _isDownloading = true;
      _downloadProgress = 0.0;
      _downloadStatusText = "Starting download...";
    });

    String fileName = "video_${DateTime.now().millisecondsSinceEpoch}.mp4";
    if (_currentLink.title.isNotEmpty) {
      final cleanTitle = _currentLink.title
          .replaceAll(RegExp(r'[^\w\s\.-]'), '')
          .replaceAll(' ', '_');
      if (cleanTitle.isNotEmpty) {
        fileName =
            "${cleanTitle.length > 25 ? cleanTitle.substring(0, 25) : cleanTitle}.mp4";
      }
    }

    // ── Check if URL is an .m3u8 HLS Stream (With Quality Selector) ──────
    if (downloadUrl.toLowerCase().contains('.m3u8')) {
      await _startHlsDownload(downloadUrl, fileName);
      return;
    }

    // ── Standard Direct MP4 Download ──────────────────────────────────────
    try {
      final uri = Uri.parse(downloadUrl);
      final request = http.Request('GET', uri);
      request.headers.addAll(_getDownloadHeaders());

      final client = http.Client();
      final response = await client.send(request);

      if (response.statusCode == 200) {
        final contentLength = response.contentLength ?? 0;
        final List<int> bytes = [];
        int downloaded = 0;

        await response.stream.listen(
          (chunk) {
            if (_cancelToken?.isCancelled == true) return;
            bytes.addAll(chunk);
            downloaded += chunk.length;
            if (mounted) {
              final progress = contentLength > 0 ? (downloaded / contentLength) : 0.5;
              final percent = (progress * 100).toInt();
              final mb = (downloaded / (1024 * 1024)).toStringAsFixed(1);
              final statusMsg = contentLength > 0
                  ? "Downloading MP4: $percent% ($mb MB)"
                  : "Downloading MP4: $mb MB";
              setState(() {
                _downloadProgress = progress;
                _downloadStatusText = statusMsg;
              });
              DownloadNotificationService.showProgressNotification(
                progressPercent: percent,
                statusText: statusMsg,
                title: _currentLink.title,
              );
            }
          },
          cancelOnError: true,
        ).asFuture();

        if (_cancelToken?.isCancelled == true) {
          if (mounted) setState(() => _isDownloading = false);
          return;
        }

        final String savedPath = await _saveFileToGallery(bytes, fileName);

        if (mounted) {
          setState(() {
            _isDownloading = false;
            _downloadProgress = 1.0;
          });
          DownloadNotificationService.showCompletedNotification(
            title: _currentLink.title,
            savedPath: savedPath,
          );
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("✅ Video saved to Gallery / Downloads!\nPath: $savedPath"),
              backgroundColor: AppColors.success,
              duration: const Duration(seconds: 5),
            ),
          );
        }
      } else {
        DownloadNotificationService.dismissProgress();
        if (mounted) {
          setState(() => _isDownloading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("❌ Video stream download failed (Server response error)."),
              backgroundColor: AppColors.danger,
            ),
          );
        }
      }
    } catch (_) {
      DownloadNotificationService.dismissProgress();
      if (mounted) {
        setState(() => _isDownloading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("❌ Direct video download failed. Please check connection."),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  Future<void> _startHlsDownload(String m3u8Url, String fileName) async {
    setState(() => _isFetchingQualities = true);

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            ),
            SizedBox(width: 10),
            Expanded(child: Text("Fetching fresh video stream URL...")),
          ],
        ),
        duration: Duration(days: 1),
        backgroundColor: AppColors.primary,
      ),
    );

    // ── Step 1: Always fetch a fresh stream URL — m3u8 URLs expire quickly ──
    String freshUrl = m3u8Url;
    try {
      final result = await UrlExtractorService.extractMediaUrl(_currentLink.originalUrl);
      if (result.success &&
          result.extractedMp4Url != null &&
          result.extractedMp4Url!.isNotEmpty) {
        freshUrl = result.extractedMp4Url!;
        debugPrint('HLS download: Fresh URL obtained: $freshUrl');
      }
    } catch (e) {
      debugPrint('HLS download: Failed to refresh URL, using cached: $e');
    }

    if (!mounted) return;

    // ── If fresh URL is a plain MP4, skip HLS segment logic — do direct download ──
    final freshLower = freshUrl.toLowerCase();
    if (!freshLower.contains('.m3u8') && freshLower.contains('.mp4')) {
      setState(() => _isFetchingQualities = false);
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      debugPrint('HLS download: extracted URL is MP4, switching to direct download');
      _cancelToken = DownloadCancellationToken();
      DownloadNotificationService.setCancelCallback(_cancelDownload);
      setState(() {
        _isDownloading = true;
        _downloadProgress = 0.0;
        _downloadStatusText = "Starting MP4 download...";
      });
      await _runDirectMp4Download(freshUrl, fileName);
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            ),
            SizedBox(width: 10),
            Expanded(child: Text("Fetching available HLS download qualities...")),
          ],
        ),
        duration: Duration(days: 1),
        backgroundColor: AppColors.primary,
      ),
    );

    // ── Step 2: Parse qualities from the fresh URL ──
    final dlHeaders = _getDownloadHeaders();
    final options = await HlsDownloaderService.parseHlsQualities(freshUrl, headers: dlHeaders);
    if (!mounted) return;

    setState(() => _isFetchingQualities = false);
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    String targetM3u8Url = freshUrl;

    if (options.length > 1) {
      final HlsQualityOption? selectedOption =
          await showModalBottomSheet<HlsQualityOption>(
        context: context,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (ctx) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.glassBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Icon(Icons.stream_rounded, color: AppColors.primaryLight, size: 22),
                    SizedBox(width: 8),
                    Text(
                      "Select HLS Video Download Quality",
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ...options.map((opt) {
                  final is4K = opt.label.contains('4K');
                  final is2K = opt.label.contains('2K');
                  final is1080 = opt.label.contains('Full HD') || opt.label.contains('1080');

                  return ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    leading: Icon(
                      is4K || is2K
                          ? Icons.workspace_premium_rounded
                          : is1080
                              ? Icons.hd_rounded
                              : Icons.sd_rounded,
                      color: is4K
                          ? Colors.amber
                          : is2K
                              ? Colors.purpleAccent
                              : is1080
                                  ? AppColors.primaryLight
                                  : AppColors.textSecondary,
                    ),
                    title: Text(
                      opt.label,
                      style: TextStyle(
                        color: is4K ? Colors.amber : AppColors.textPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    trailing: Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: is4K
                            ? Colors.amber.withValues(alpha: 0.15)
                            : AppColors.primary.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: is4K ? Colors.amber : AppColors.primaryLight,
                        ),
                      ),
                      child: Text(
                        is4K
                            ? "4K ULTRA"
                            : is2K
                                ? "2K QHD"
                                : is1080
                                    ? "1080p"
                                    : "HLS",
                        style: TextStyle(
                          color: is4K ? Colors.amber : AppColors.primaryLight,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    onTap: () => Navigator.pop(ctx, opt),
                  );
                }),
              ],
            ),
          ),
        ),
      );

      if (selectedOption == null || !mounted) return;
      targetM3u8Url = selectedOption.streamUrl;
    }

    _cancelToken = DownloadCancellationToken();
    DownloadNotificationService.setCancelCallback(_cancelDownload);
    setState(() {
      _isDownloading = true;
      _downloadProgress = 0.0;
      _downloadStatusText = "Starting download...";
    });

    // ── Step 3: First download attempt ──
    String? savedPath = await HlsDownloaderService.downloadHlsStream(
      m3u8Url: targetM3u8Url,
      fileName: fileName,
      cancelToken: _cancelToken,
      headers: dlHeaders,
      onProgress: (progress, statusText) {
        if (mounted && _cancelToken?.isCancelled != true) {
          setState(() {
            _downloadProgress = progress;
            _downloadStatusText = statusText;
          });
          DownloadNotificationService.showProgressNotification(
            progressPercent: (progress * 100).toInt(),
            statusText: statusText,
            title: _currentLink.title,
          );
        }
      },
    );

    // ── Auto-retry: download returned null → URL expired mid-stream ──
    // Re-extract a completely fresh URL from the original page and try once more.
    if (savedPath == null && mounted && _cancelToken?.isCancelled != true) {
      setState(() {
        _downloadProgress = 0.0;
        _downloadStatusText = "Stream URL expired — fetching fresh URL...";
      });
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                ),
                SizedBox(width: 10),
                Expanded(child: Text("URL expired — fetching fresh stream & retrying...")),
              ],
            ),
            duration: Duration(days: 1),
            backgroundColor: AppColors.warning,
          ),
        );
      }

      String retryUrl = targetM3u8Url;
      try {
        final retryResult =
            await UrlExtractorService.extractMediaUrl(_currentLink.originalUrl);
        if (retryResult.success &&
            retryResult.extractedMp4Url != null &&
            retryResult.extractedMp4Url!.isNotEmpty) {
          retryUrl = retryResult.extractedMp4Url!;
          debugPrint('HLS download retry: New URL = $retryUrl');
        }
      } catch (e) {
        debugPrint('HLS download retry: URL fetch error: $e');
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();

      // If retry URL is an MP4, switch to direct download
      final retryLower = retryUrl.toLowerCase();
      if (!retryLower.contains('.m3u8') && retryLower.contains('.mp4')) {
        debugPrint('HLS retry: got MP4, switching to direct download');
        setState(() {
          _downloadProgress = 0.0;
          _downloadStatusText = "Downloading MP4 directly...";
        });
        await _runDirectMp4Download(retryUrl, fileName);
        return;
      }

      setState(() {
        _downloadProgress = 0.0;
        _downloadStatusText = "Retrying with fresh HLS URL...";
      });

      savedPath = await HlsDownloaderService.downloadHlsStream(
        m3u8Url: retryUrl,
        fileName: fileName,
        cancelToken: _cancelToken,
        headers: dlHeaders,
        onProgress: (progress, statusText) {
          if (mounted && _cancelToken?.isCancelled != true) {
            setState(() {
              _downloadProgress = progress;
              _downloadStatusText = statusText;
            });
            DownloadNotificationService.showProgressNotification(
              progressPercent: (progress * 100).toInt(),
              statusText: statusText,
              title: _currentLink.title,
            );
          }
        },
      );
    }

    if (mounted) {
      setState(() => _isDownloading = false);
      if (_cancelToken?.isCancelled == true) {
        return;
      }
      if (savedPath != null && savedPath.isNotEmpty) {
        DownloadNotificationService.showCompletedNotification(
          title: _currentLink.title,
          savedPath: savedPath,
        );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("✅ Video saved to Gallery!\nPath: $savedPath"),
            backgroundColor: AppColors.success,
            duration: const Duration(seconds: 5),
          ),
        );
      } else {
        DownloadNotificationService.dismissProgress();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("❌ HLS Video download failed. Stream URL could not be refreshed."),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  /// Direct HTTP byte-stream download for a plain MP4 URL → saved to Gallery.
  /// Called when the extracted URL turns out to be MP4 instead of HLS.
  Future<void> _runDirectMp4Download(String mp4Url, String fileName) async {
    try {
      final uri = Uri.parse(mp4Url);
      final request = http.Request('GET', uri);
      request.headers.addAll(_getDownloadHeaders());

      final client = http.Client();
      final response = await client.send(request);

      if (response.statusCode == 200) {
        final contentLength = response.contentLength ?? 0;
        final List<int> bytes = [];
        int downloaded = 0;

        await response.stream.listen(
          (chunk) {
            if (_cancelToken?.isCancelled == true) return;
            bytes.addAll(chunk);
            downloaded += chunk.length;
            if (mounted) {
              final progress = contentLength > 0 ? (downloaded / contentLength) : 0.5;
              final percent = (progress * 100).toInt();
              final mb = (downloaded / (1024 * 1024)).toStringAsFixed(1);
              final statusMsg = contentLength > 0
                  ? "Downloading MP4: $percent% ($mb MB)"
                  : "Downloading MP4: $mb MB";
              setState(() {
                _downloadProgress = progress;
                _downloadStatusText = statusMsg;
              });
              DownloadNotificationService.showProgressNotification(
                progressPercent: percent,
                statusText: statusMsg,
                title: _currentLink.title,
              );
            }
          },
          cancelOnError: true,
        ).asFuture();

        if (_cancelToken?.isCancelled == true) {
          if (mounted) setState(() => _isDownloading = false);
          return;
        }

        final String savedPath = await _saveFileToGallery(bytes, fileName);

        if (mounted) {
          setState(() {
            _isDownloading = false;
            _downloadProgress = 1.0;
          });
          DownloadNotificationService.showCompletedNotification(
            title: _currentLink.title,
            savedPath: savedPath,
          );
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("✅ Video saved to Gallery!\nPath: $savedPath"),
              backgroundColor: AppColors.success,
              duration: const Duration(seconds: 5),
            ),
          );
        }
      } else {
        if (mounted) {
          setState(() => _isDownloading = false);
          DownloadNotificationService.dismissProgress();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("❌ MP4 download failed (${response.statusCode})."),
              backgroundColor: AppColors.danger,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isDownloading = false);
        DownloadNotificationService.dismissProgress();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("❌ MP4 download failed. Check your connection."),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  Future<void> _startYouTubeDownload(String ytUrl) async {
    try {
      await const MethodChannel('video.play.in.link_saver/media_scanner')
          .invokeMethod('requestStoragePermission');
    } catch (_) {}

    if (!mounted) return;

    setState(() => _isFetchingQualities = true);

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            ),
            SizedBox(width: 10),
            Expanded(child: Text("Fetching available YouTube download qualities...")),
          ],
        ),
        duration: Duration(days: 1),
        backgroundColor: AppColors.primary,
      ),
    );

    final options = await YoutubeDownloaderService.getAvailableQualities(ytUrl);
    if (!mounted) return;

    setState(() => _isFetchingQualities = false);
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    if (options.isEmpty) {
      _showYouTubeDownloadNotice();
      return;
    }

    final YoutubeQualityOption? selectedOption = await showModalBottomSheet<YoutubeQualityOption>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.glassBorder,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(Icons.video_call_rounded, color: AppColors.primaryLight, size: 22),
                  SizedBox(width: 8),
                  Text(
                    "Select YouTube Download Quality",
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ...options.map((opt) {
                final isAudio = opt.isAudioOnly;
                final isMuxed = opt.isMuxed;
                final is4K = opt.label.contains('2160') || opt.badgeText.contains('4K');
                final is2K = opt.label.contains('1440') || opt.badgeText.contains('2K');
                final is1080 = opt.label.contains('1080') || opt.badgeText.contains('1080');
                final is720 = opt.label.contains('720') || opt.badgeText.contains('720');

                final badgeColor = isAudio
                    ? Colors.purpleAccent
                    : is4K
                        ? Colors.amber
                        : is2K
                            ? Colors.orangeAccent
                            : is1080
                                ? AppColors.primaryLight
                                : is720
                                    ? Colors.cyanAccent
                                    : isMuxed
                                        ? Colors.lightGreenAccent
                                        : Colors.blueAccent;

                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  leading: Icon(
                    isAudio
                        ? Icons.music_note_rounded
                        : is4K || is2K
                            ? Icons.workspace_premium_rounded
                            : is1080 || is720
                                ? Icons.hd_rounded
                                : isMuxed
                                    ? Icons.flash_on_rounded
                                    : Icons.movie_rounded,
                    color: badgeColor,
                  ),
                  title: Text(
                    opt.label,
                    style: TextStyle(
                      color: is4K
                          ? Colors.amber
                          : is2K
                              ? Colors.orangeAccent
                              : isAudio
                                  ? Colors.purpleAccent
                                  : AppColors.textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: badgeColor,
                      ),
                    ),
                    child: Text(
                      opt.badgeText,
                      style: TextStyle(
                        color: badgeColor,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  onTap: () => Navigator.pop(ctx, opt),
                );
              }),
            ],
          ),
        ),
      ),
    );

    if (selectedOption == null || !mounted) return;

    _cancelToken = DownloadCancellationToken();
    DownloadNotificationService.setCancelCallback(_cancelDownload);
    setState(() {
      _isDownloading = true;
      _downloadProgress = 0.0;
      _downloadStatusText = "Starting download...";
    });

    final savedPath = await YoutubeDownloaderService.downloadYouTubeVideoWithOption(
      youtubeUrl: ytUrl,
      title: _currentLink.title,
      option: selectedOption,
      cancelToken: _cancelToken,
      onProgress: (progress, statusText) {
        if (mounted && _cancelToken?.isCancelled != true) {
          setState(() {
            _downloadProgress = progress;
            _downloadStatusText = statusText;
          });
          DownloadNotificationService.showProgressNotification(
            progressPercent: (progress * 100).toInt(),
            statusText: statusText,
            title: _currentLink.title,
          );
        }
      },
    );

    if (mounted) {
      setState(() => _isDownloading = false);
      if (_cancelToken?.isCancelled == true) {
        return;
      }
      if (savedPath != null && savedPath.isNotEmpty) {
        DownloadNotificationService.showCompletedNotification(
          title: _currentLink.title,
          savedPath: savedPath,
        );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("✅ YouTube Video (${selectedOption.label}) saved to Gallery!\nPath: $savedPath"),
            backgroundColor: AppColors.success,
            duration: const Duration(seconds: 5),
          ),
        );
      } else {
        DownloadNotificationService.dismissProgress();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("❌ Could not download YouTube video. Please check connection and storage permissions."),
            backgroundColor: AppColors.danger,
            duration: Duration(seconds: 4),
          ),
        );
      }
    }
  }

  Future<String> _saveFileToGallery(List<int> bytes, String fileName) async {
    String finalSavedPath = '';

    // Candidate directories so video shows up under DCIM & Movies in Gallery
    final candidateDirs = [
      "/storage/emulated/0/DCIM/Camera",
      "/storage/emulated/0/DCIM/LinkSaver",
      "/storage/emulated/0/Movies/LinkSaver",
      "/storage/emulated/0/Download",
    ];

    for (final dirPath in candidateDirs) {
      try {
        final dir = Directory(dirPath);
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }
        final filePath = "$dirPath/$fileName";
        final file = File(filePath);
        await file.writeAsBytes(bytes);
        finalSavedPath = filePath;

        // Trigger Android MediaScanner so file appears instantly in Phone Gallery
        _scanFileForGallery(filePath);

        // Save ONLY 1 single copy in Gallery
        break;
      } catch (_) {}
    }

    if (finalSavedPath.isNotEmpty) {
      return finalSavedPath;
    }

    // Last resort: save to app's private cache (always writable, no permission needed)
    final cacheDir = await getTemporaryDirectory();
    final fallbackFile = File('${cacheDir.path}/$fileName');
    await fallbackFile.writeAsBytes(bytes);
    _scanFileForGallery(fallbackFile.path);
    return fallbackFile.path;
  }

  void _scanFileForGallery(String path) {
    try {
      const MethodChannel('video.play.in.link_saver/media_scanner')
          .invokeMethod('scanFile', {'path': path});
    } catch (_) {}
  }

  void _showYouTubeDownloadNotice() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.file_download_outlined, color: AppColors.primaryLight),
            SizedBox(width: 8),
            Text("Download YouTube Video",
                style: TextStyle(color: AppColors.textPrimary, fontSize: 16)),
          ],
        ),
        content: Text(
          "YouTube videos require direct external download via web browser.",
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text("Cancel", style: TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              _openInBrowser();
            },
            icon: const Icon(Icons.open_in_browser, size: 16),
            label: const Text("Download in Browser"),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  void _copyOriginalUrl() {
    Clipboard.setData(ClipboardData(text: _currentLink.originalUrl));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("Original URL copied to clipboard!"),
        backgroundColor: AppColors.primary,
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _openInBrowser() async {
    final urlString = _currentLink.originalUrl;
    final Uri? uri = Uri.tryParse(urlString);
    if (uri != null) {
      try {
        final bool launched = await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
        if (!launched && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Could not open browser for this URL"),
              backgroundColor: AppColors.danger,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("Error opening browser: $e"),
              backgroundColor: AppColors.danger,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    }
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    Color? color,
    required VoidCallback onTap,
  }) {
    final themeColor = color ?? AppColors.primaryLight;
    return Expanded(
      child: Tooltip(
        message: label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            splashColor: themeColor.withValues(alpha: 0.2),
            highlightColor: themeColor.withValues(alpha: 0.1),
            child: Container(
              height: 40,
              decoration: BoxDecoration(
                color: themeColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: themeColor.withValues(alpha: 0.3),
                  width: 1,
                ),
              ),
              child: Center(
                child: Icon(icon, color: themeColor, size: 19),
              ),
            ),
          ),
        ),
      ),
    );
  }




  // Show Quality Selection Bottom Sheet
  void _showQualitySelector(BuildContext context) async {
    final localCtx = context;
    if (_isYouTube && _parsedQualities.length <= 1 && !_isFetchingQualities) {
      _isFetchingQualities = true;
      final videoId = extractYouTubeId(_currentLink.originalUrl);
      if (videoId != null && videoId.isNotEmpty) {
        final fullYtUrl = "https://www.youtube.com/watch?v=$videoId";
        final options = await YoutubeDownloaderService.getAvailableQualities(fullYtUrl);
        if (mounted) {
          setState(() {
            for (final opt in options) {
              if (!opt.isAudioOnly) {
                String resLabel = opt.videoStream.qualityLabel;
                if (resLabel.isEmpty) resLabel = opt.badgeText;
                if (resLabel.isNotEmpty) {
                  _parsedQualities[resLabel] = opt.videoStream.url.toString();
                }
              }
            }
          });
        }
      }
      _isFetchingQualities = false;
    }

    if (!mounted) return;

    showModalBottomSheet(
      context: localCtx, // ignore: use_build_context_synchronously
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final hasQualities = _parsedQualities.length > 1;
        final screenHeight = MediaQuery.of(ctx).size.height;

        return Center(
          child: Container(
            constraints: BoxConstraints(
              maxHeight: screenHeight * 0.65,
              maxWidth: 450,
            ),
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            decoration: BoxDecoration(
              color: const Color(0xFF14141E).withValues(alpha: 0.96),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white24, width: 1.0),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.6),
                  blurRadius: 20,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 6),
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white30,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Row(
                    children: [
                      const Icon(Icons.high_quality_rounded, color: Colors.white, size: 20),
                      const SizedBox(width: 8),
                      const Text(
                        "Video Playback Quality",
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 18),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                ),
                const Divider(color: Colors.white12, height: 1),
                if (!hasQualities)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: const [
                        Icon(Icons.radio_button_checked_rounded, color: Colors.white, size: 18),
                        SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Auto (Original)",
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5),
                              ),
                              SizedBox(height: 2),
                              Text(
                                "This direct media link does not contain multiple quality streams.",
                                style: TextStyle(color: Colors.white60, fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      itemCount: _parsedQualities.length,
                      itemBuilder: (context, index) {
                        final label = _parsedQualities.keys.elementAt(index);
                        final url = _parsedQualities[label]!;
                        final isSelected = _selectedQuality == label;

                        String detail = "Custom Resolution Stream";
                        if (label.contains("Auto")) {
                          detail = "Adaptive bandwidth master playlist";
                        } else if (label.contains("1080p")) {
                          detail = "Full HD stream • Crystal Clear";
                        } else if (label.contains("720p")) {
                          detail = "HD stream • High definition";
                        } else if (label.contains("480p")) {
                          detail = "SD stream • Standard definition";
                        } else if (label.contains("360p")) {
                          detail = "Medium quality • Data saver";
                        } else if (label.contains("240p")) {
                          detail = "Low quality • Minimal data usage";
                        }

                        return InkWell(
                          onTap: () {
                            Navigator.pop(ctx);
                            _changeQuality(label, url);
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 2.5),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: isSelected ? Colors.white.withValues(alpha: 0.14) : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                              border: isSelected
                                  ? Border.all(color: Colors.white38, width: 1.0)
                                  : Border.all(color: Colors.transparent, width: 1.0),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  isSelected
                                      ? Icons.check_circle_rounded
                                      : Icons.radio_button_unchecked_rounded,
                                  color: isSelected ? Colors.white : Colors.white38,
                                  size: 18,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        label,
                                        style: TextStyle(
                                          color: isSelected ? Colors.white : Colors.white70,
                                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      Text(
                                        detail,
                                        style: TextStyle(
                                          color: isSelected ? Colors.white70 : Colors.white38,
                                          fontSize: 10.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (isSelected)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Text(
                                      "Active",
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                const SizedBox(height: 6),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showAudioLanguageSelector(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final hasTracks = _parsedAudioTracks.isNotEmpty;
        return Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(top: BorderSide(color: AppColors.glassBorder, width: 1.5)),
          ),
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 14,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.textMuted.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Icon(Icons.translate_rounded, color: Colors.purpleAccent, size: 20),
                  SizedBox(width: 8),
                  Text(
                    "Select Audio Language / Track",
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (!hasTracks) ...[
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  dense: true,
                  leading: const Icon(Icons.radio_button_checked_rounded, color: Colors.purpleAccent, size: 18),
                  title: Text(
                    "Auto / Original Stream Audio",
                    style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 13.5),
                  ),
                  subtitle: Text(
                    "Main audio track (Hindi / English / Dual Audio)",
                    style: TextStyle(color: AppColors.textMuted, fontSize: 11),
                  ),
                ),
              ] else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _parsedAudioTracks.length,
                  separatorBuilder: (_, ix) => Divider(color: AppColors.glassBorder, height: 1),
                  itemBuilder: (context, index) {
                    final track = _parsedAudioTracks[index];
                    final isSelected = _selectedAudioTrack == track.displayName || _selectedAudioTrack == track.rawName;
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
                      dense: true,
                      leading: Icon(
                        isSelected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                        color: isSelected ? Colors.purpleAccent : AppColors.textMuted,
                        size: 18,
                      ),
                      title: Text(
                        track.displayName,
                        style: TextStyle(
                          color: isSelected ? Colors.purpleAccent : AppColors.textPrimary,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                          fontSize: 13.5,
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        _changeAudioTrack(track);
                      },
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  // ── HLS Audio Track Fetching & Parsing ────────────────────────────────────
  static String _formatLanguageName(String rawName, String langCode) {
    final lang = langCode.toLowerCase().trim();
    final nameLower = rawName.toLowerCase();

    if (lang == 'hi' || nameLower.contains('hindi') || rawName.contains('à¤')) return 'Hindi';
    if (lang == 'en' || nameLower.contains('english')) return 'English';
    if (lang == 'te' || nameLower.contains('telugu') || rawName.contains('à°')) return 'Telugu';
    if (lang == 'ta' || nameLower.contains('tamil') || rawName.contains('à®')) return 'Tamil';
    if (lang == 'kn' || nameLower.contains('kannada') || rawName.contains('à²')) return 'Kannada';
    if (lang == 'ml' || nameLower.contains('malayalam') || rawName.contains('à´')) return 'Malayalam';
    if (lang == 'bn' || nameLower.contains('bengali') || nameLower.contains('bangla') || rawName.contains('à¬')) return 'Bengali';
    if (lang == 'mr' || nameLower.contains('marathi')) return 'Marathi';
    if (lang == 'gu' || nameLower.contains('gujarati') || rawName.contains('àª')) return 'Gujarati';
    if (lang == 'pa' || nameLower.contains('punjabi') || rawName.contains('à¨')) return 'Punjabi';
    if (lang == 'ur' || nameLower.contains('urdu')) return 'Urdu';

    if (rawName.trim().isNotEmpty && !rawName.contains('à')) {
      return rawName.trim();
    }

    if (lang.isNotEmpty) {
      return lang.toUpperCase();
    }
    return 'Audio Track';
  }

  Future<void> _fetchAndParseHlsAudioTracks(String m3u8Url) async {
    if (!m3u8Url.toLowerCase().contains('.m3u8')) return;
    try {
      final res = await http.get(
        Uri.parse(m3u8Url),
        headers: _getDownloadHeaders(),
      ).timeout(const Duration(seconds: 6));

      if (res.statusCode == 200) {
        String bodyText;
        try {
          bodyText = utf8.decode(res.bodyBytes, allowMalformed: true);
        } catch (_) {
          bodyText = res.body;
        }

        _rawMasterM3u8Content = bodyText;
        _rawMasterM3u8Url = m3u8Url;
        _parsedAudioTracks.clear();

        final lines = bodyText.split('\n');
        for (final line in lines) {
          if (line.contains('#EXT-X-MEDIA') && line.contains('TYPE=AUDIO')) {
            final nameMatch = RegExp(r'NAME="([^"]+)"', caseSensitive: false).firstMatch(line);
            final langMatch = RegExp(r'LANGUAGE="([^"]+)"', caseSensitive: false).firstMatch(line);
            final uriMatch = RegExp(r'URI="([^"]+)"', caseSensitive: false).firstMatch(line);
            final isDef = line.contains('DEFAULT=YES');

            if (uriMatch != null) {
              String trackUri = uriMatch.group(1)!;
              if (!trackUri.startsWith('http://') && !trackUri.startsWith('https://')) {
                final masterUri = Uri.parse(m3u8Url);
                final pathSegments = List<String>.from(masterUri.pathSegments);
                if (pathSegments.isNotEmpty) pathSegments.removeLast();
                pathSegments.add(trackUri);
                trackUri = masterUri.replace(pathSegments: pathSegments).toString();
              }
              final rawName = nameMatch?.group(1) ?? '';
              final lang = langMatch?.group(1) ?? '';
              final displayName = _formatLanguageName(rawName, lang);

              _parsedAudioTracks.add(HlsAudioTrack(
                rawName: rawName,
                displayName: displayName,
                language: lang,
                uri: trackUri,
                isDefault: isDef,
              ));
            }
          }
        }

        if (mounted && _parsedAudioTracks.isNotEmpty) {
          setState(() {});

          // Auto-apply Default Audio Language setting if matching track exists
          await PlaybackSettingsService.loadSettings();
          final prefLang = PlaybackSettingsService.defaultAudioLanguage.toLowerCase();
          if (prefLang != "default / auto") {
            for (final track in _parsedAudioTracks) {
              if (track.displayName.toLowerCase().contains(prefLang) ||
                  track.language.toLowerCase() == prefLang ||
                  (prefLang.contains("hindi") && (track.displayName == "Hindi" || track.language == "hi")) ||
                  (prefLang.contains("telugu") && (track.displayName == "Telugu" || track.language == "te")) ||
                  (prefLang.contains("tamil") && (track.displayName == "Tamil" || track.language == "ta")) ||
                  (prefLang.contains("english") && (track.displayName == "English" || track.language == "en"))) {
                _changeAudioTrack(track);
                break;
              }
            }
          }
        }
      }
    } catch (_) {}
  }

  static String _makeM3u8UrlsAbsolute(String m3u8Content, String masterUrl) {
    final masterUri = Uri.parse(masterUrl);
    final lines = m3u8Content.split('\n');
    final newLines = <String>[];

    for (var line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) {
        newLines.add(line);
        continue;
      }

      if (trimmed.startsWith('#')) {
        var modifiedLine = trimmed;
        if (trimmed.contains('URI="')) {
          modifiedLine = trimmed.replaceAllMapped(
            RegExp(r'URI="([^"]+)"', caseSensitive: false),
            (match) {
              final uriStr = match.group(1)!;
              if (uriStr.startsWith('http://') || uriStr.startsWith('https://')) {
                return match.group(0)!;
              }
              final resolved = masterUri.resolve(uriStr).toString();
              return 'URI="$resolved"';
            },
          );
        }
        newLines.add(modifiedLine);
      } else {
        if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
          newLines.add(line);
        } else {
          final resolved = masterUri.resolve(trimmed).toString();
          newLines.add(resolved);
        }
      }
    }
    return newLines.join('\n');
  }

  Future<void> _changeAudioTrack(HlsAudioTrack selectedTrack) async {
    if (_selectedAudioTrack == selectedTrack.displayName) return;
    if (_rawMasterM3u8Content == null || _rawMasterM3u8Url == null) return;

    final currentPosition = _videoPlayerController?.value.position ?? Duration.zero;

    setState(() {
      _selectedAudioTrack = selectedTrack.displayName;
      _isInitializing = true;
      _statusMessage = "Switching audio track to ${selectedTrack.displayName}...";
    });

    try {
      String modifiedM3u8;
      if (selectedTrack.displayName == "Auto / Default") {
        modifiedM3u8 = _rawMasterM3u8Content!;
      } else {
        final lines = _rawMasterM3u8Content!.split('\n');
        final newLines = <String>[];
        for (var line in lines) {
          if (line.contains('#EXT-X-MEDIA') && line.contains('TYPE=AUDIO')) {
            bool isTarget = false;
            if (selectedTrack.rawName.isNotEmpty && line.contains('NAME="${selectedTrack.rawName}"')) {
              isTarget = true;
            } else if (selectedTrack.language.isNotEmpty && line.contains('LANGUAGE="${selectedTrack.language}"')) {
              isTarget = true;
            } else if (selectedTrack.uri.isNotEmpty) {
              final uriMatch = RegExp(r'URI="([^"]+)"', caseSensitive: false).firstMatch(line);
              if (uriMatch != null && selectedTrack.uri.contains(uriMatch.group(1)!)) {
                isTarget = true;
              }
            }

            if (isTarget) {
              line = line.replaceAll('DEFAULT=NO', 'DEFAULT=YES').replaceAll('AUTOSELECT=NO', 'AUTOSELECT=YES');
            } else {
              line = line.replaceAll('DEFAULT=YES', 'DEFAULT=NO').replaceAll('AUTOSELECT=YES', 'AUTOSELECT=NO');
            }
          }
          newLines.add(line);
        }
        modifiedM3u8 = newLines.join('\n');
      }

      final absoluteM3u8 = _makeM3u8UrlsAbsolute(modifiedM3u8, _rawMasterM3u8Url!);
      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/audio_${DateTime.now().millisecondsSinceEpoch}.m3u8');
      await file.writeAsString(absoluteM3u8);

      _disposeControllers();
      final controller = VideoPlayerController.file(
        file,
        httpHeaders: _getDownloadHeaders(),
      );
      controller.addListener(_onVideoUpdate);
      await controller.initialize();

      final chewie = ChewieController(
        videoPlayerController: controller,
        aspectRatio: controller.value.aspectRatio > 0 ? controller.value.aspectRatio : 16 / 9,
        autoPlay: true,
        startAt: currentPosition,
        looping: false,
        allowFullScreen: true,
        allowedScreenSleep: false,
        allowPlaybackSpeedChanging: true,
        routePageBuilder: (context, animation, secondaryAnimation, controllerProvider) {
          return _buildFullScreenRoute(context, controller);
        },
        materialProgressColors: ChewieProgressColors(
          playedColor: AppColors.primary,
          handleColor: AppColors.primaryLight,
          backgroundColor: Colors.white24,
          bufferedColor: AppColors.primaryLight.withValues(alpha: 0.4),
        ),
      );

      if (mounted) {
        setState(() {
          _isYouTube = false;
          _videoPlayerController = controller;
          _chewieController = chewie;
          _isInitializing = false;
        });
        _showInPlayerToast("🔊 Audio track set to: ${selectedTrack.displayName}");
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isInitializing = false;
          _errorMessage = "Failed to switch audio track to ${selectedTrack.displayName}.";
        });
      }
    }
  }



  Widget _buildPlayerViewport() {
    if (_isWebPlayer && _webViewController != null) {
      final isInstagram = _currentLink.originalUrl.contains('instagram.com') ||
          _currentLink.originalUrl.contains('instagr.am');
      if (isInstagram) {
        return Container(
          color: Colors.black,
          height: 380,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: WebViewWidget(controller: _webViewController!),
          ),
        );
      }

      return Container(
        color: Colors.black,
        height: 230,
        child: Stack(
          children: [
            // Offscreen WebView Widget executing JavaScript in background
            Positioned(
              left: -9999,
              top: -9999,
              width: 1,
              height: 1,
              child: SizedBox(
                width: 1,
                height: 1,
                child: WebViewWidget(controller: _webViewController!),
              ),
            ),
            // Visible sleek dark overlay - User NEVER sees the raw website UI
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(
                    color: AppColors.primary,
                  ),
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      _statusMessage.isNotEmpty
                          ? _statusMessage
                          : "🔍 Extracting direct HD video stream...",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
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

    if (_isYouTube && _youtubeController != null) {
      return YoutubePlayer(
        controller: _youtubeController!,
        showVideoProgressIndicator: true,
        progressIndicatorColor: AppColors.primary,
        progressColors: ProgressBarColors(
          playedColor: AppColors.primary,
          handleColor: AppColors.primaryLight,
          bufferedColor: Colors.white38,
          backgroundColor: Colors.white12,
        ),
        onReady: () => _youtubeController!.play(),
      );
    }

    if (_isInitializing) {
      return Container(
        color: Colors.black,
        height: 230,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(
                color: _isExtractingInBackground
                    ? AppColors.warning
                    : AppColors.primary,
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  _statusMessage,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: AppColors.textSecondary, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_errorMessage != null) {
      return Container(
        color: Colors.black,
        height: 230,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.broken_image_outlined,
                  color: AppColors.danger, size: 36),
              const SizedBox(height: 8),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: AppColors.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  ElevatedButton.icon(
                    onPressed: _initializePlayer,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text("Retry Playback"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      if (_currentLink.originalUrl.isNotEmpty) {
                        launchUrl(
                          Uri.parse(_currentLink.originalUrl),
                          mode: LaunchMode.externalApplication,
                        );
                      }
                    },
                    icon: Icon(Icons.open_in_browser_rounded, size: 16, color: AppColors.primaryLight),
                    label: Text("Open in External Browser", style: TextStyle(color: AppColors.primaryLight, fontWeight: FontWeight.w600)),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: AppColors.primaryLight),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    if (_chewieController == null) {
      return Container(
        color: Colors.black,
        height: 230,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: AppColors.primary),
              const SizedBox(height: 12),
              Text(
                _statusMessage.isNotEmpty ? _statusMessage : "Initializing video player...",
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    final screenSize = MediaQuery.of(context).size;
    final playerWidget = GestureDetector(
      onLongPressStart: _onLongPressStart,
      onLongPressEnd: _onLongPressEnd,
      onDoubleTapDown: (details) => _onDoubleTapDown(details, screenSize.width),
      onHorizontalDragStart: _onHorizontalDragStart,
      onHorizontalDragUpdate: _onHorizontalDragUpdate,
      onHorizontalDragEnd: _onHorizontalDragEnd,
      onVerticalDragStart: (details) => _onVerticalDragStart(details, screenSize.width),
      onVerticalDragUpdate: (details) => _onVerticalDragUpdate(details, screenSize.height),
      onVerticalDragEnd: _onVerticalDragEnd,
      child: Container(
        color: Colors.black,
        height: 230,
        child: Chewie(controller: _chewieController!),
      ),
    );

    final playerWithToast = Stack(
      alignment: Alignment.center,
      children: [
        playerWidget,
        if (_isLongPressBoosting)
          Positioned(
            top: 14,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.amberAccent, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.amberAccent.withValues(alpha: 0.4),
                      blurRadius: 14,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(Icons.fast_forward_rounded, color: Colors.amberAccent, size: 16),
                    SizedBox(width: 6),
                    Text(
                      "2X SPEED BOOST ⏩",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 11.5,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (_showDoubleTapLeft)
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: screenSize.width * 0.4,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _showDoubleTapLeft ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 150),
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.transparent,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: const [
                      Icon(
                        Icons.fast_rewind_rounded,
                        color: Colors.white,
                        size: 38,
                        shadows: [Shadow(color: Colors.black54, blurRadius: 10)],
                      ),
                      SizedBox(height: 4),
                      Text(
                        "-10s",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          shadows: [Shadow(color: Colors.black87, blurRadius: 8)],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (_showDoubleTapRight)
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: screenSize.width * 0.4,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _showDoubleTapRight ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 150),
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.transparent,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: const [
                      Icon(
                        Icons.fast_forward_rounded,
                        color: Colors.white,
                        size: 38,
                        shadows: [Shadow(color: Colors.black54, blurRadius: 10)],
                      ),
                      SizedBox(height: 4),
                      Text(
                        "+10s",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          shadows: [Shadow(color: Colors.black87, blurRadius: 8)],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (_showBrightnessHUD)
          Positioned(
            left: 20,
            top: 20,
            bottom: 20,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _showBrightnessHUD ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 180),
                child: Container(
                  width: 46,
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.amberAccent.withValues(alpha: 0.5), width: 1.2),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Icon(
                        _brightness > 0.6
                            ? Icons.brightness_7_rounded
                            : (_brightness > 0.3 ? Icons.brightness_6_rounded : Icons.brightness_4_rounded),
                        color: Colors.amberAccent,
                        size: 20,
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Stack(
                            alignment: Alignment.bottomCenter,
                            children: [
                              Container(
                                width: 6,
                                decoration: BoxDecoration(
                                  color: Colors.white24,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                              FractionallySizedBox(
                                heightFactor: _brightness,
                                child: Container(
                                  width: 6,
                                  decoration: BoxDecoration(
                                    color: Colors.amberAccent,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Text(
                        "${(_brightness * 100).toInt()}%",
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (_showVolumeHUD)
          Positioned(
            right: 20,
            top: 20,
            bottom: 20,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _showVolumeHUD ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 180),
                child: Container(
                  width: 46,
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.amberAccent.withValues(alpha: 0.5), width: 1.2),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Icon(
                        _volume == 0
                            ? Icons.volume_off_rounded
                            : (_volume < 0.5 ? Icons.volume_down_rounded : Icons.volume_up_rounded),
                        color: Colors.amberAccent,
                        size: 20,
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Stack(
                            alignment: Alignment.bottomCenter,
                            children: [
                              Container(
                                width: 6,
                                decoration: BoxDecoration(
                                  color: Colors.white24,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                              FractionallySizedBox(
                                heightFactor: _volume,
                                child: Container(
                                  width: 6,
                                  decoration: BoxDecoration(
                                    color: Colors.amberAccent,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Text(
                        "${(_volume * 100).toInt()}%",
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (_showSwipeHUD)
          IgnorePointer(
            child: AnimatedOpacity(
              opacity: _showSwipeHUD ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 180),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.82),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: Colors.amberAccent.withValues(alpha: 0.6), width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.5),
                      blurRadius: 10,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(_swipeHUDIcon, color: Colors.amberAccent, size: 24),
                        const SizedBox(width: 6),
                        Text(
                          _swipeHUDText,
                          style: const TextStyle(
                            color: Colors.amberAccent,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                    if (_swipeHUDSubtext.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        _swipeHUDSubtext,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        if (_playerToastMessage != null)
          Positioned(
            top: 10,
            right: 10,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _showPlayerToast ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 280),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.82),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.amberAccent.withValues(alpha: 0.85),
                      width: 1.0,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black45,
                        blurRadius: 6,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.hd_rounded, color: Colors.amberAccent, size: 15),
                      const SizedBox(width: 5),
                      Text(
                        _playerToastMessage!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 10.5,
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

    return ClipRect(
      child: InteractiveViewer(
        clipBehavior: Clip.hardEdge,
        minScale: 1.0,
        maxScale: 5.0,
        panEnabled: true,
        scaleEnabled: true,
        child: playerWithToast,
      ),
    );
  }

  void _onBackButtonPressed() {
    final bool enableMiniPlayer = PlaybackSettingsService.showMiniPlayer;
    final miniPlayer = context.read<InAppMiniPlayerProvider>();

    if (enableMiniPlayer) {
      // 1. Unhook VideoPlayerScreen's internal listeners before handoff
      _videoPlayerController?.removeListener(_onVideoUpdate);
      _youtubeController?.removeListener(_onYouTubeUpdate);

      // 2. Activate mini player with active video controllers
      miniPlayer.activateMiniPlayer(
        link: _currentLink,
        playlist: _playlist,
        playlistIndex: _playlistIndex,
        isTempPlayback: widget.isTempPlayback,
        videoPlayerController: _videoPlayerController,
        chewieController: _chewieController,
        youtubeController: _youtubeController,
        isYouTube: _isYouTube,
      );

      // 3. Detach local references so dispose() won't pause or kill them
      _videoPlayerController = null;
      _chewieController = null;
      _youtubeController = null;
    } else {
      miniPlayer.dismissMiniPlayer();
      _stopAndDisposeImmediately();
    }

    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    if (_isInSystemPipMode) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: (_isYouTube && _youtubeController != null)
              ? YoutubePlayer(
                  controller: _youtubeController!,
                  showVideoProgressIndicator: false,
                )
              : _buildPlayerViewport(),
        ),
      );
    }

    final authUser = context.watch<AuthProvider>().userModel;
    final currentUid = authUser.uid;
    final linkProvider = context.watch<LinkProvider>();
    final isSaved = _currentLink.isSavedBy(currentUid);

    final playerContent = (_isYouTube && _youtubeController != null)
        ? YoutubePlayerBuilder(
            player: YoutubePlayer(
              controller: _youtubeController!,
              showVideoProgressIndicator: true,
              progressIndicatorColor: AppColors.primary,
              progressColors: ProgressBarColors(
                playedColor: AppColors.primary,
                handleColor: AppColors.primaryLight,
                bufferedColor: Colors.white38,
                backgroundColor: Colors.white12,
              ),
            ),
            builder: (context, player) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  player,
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildMetaSection(context, authUser.uid, linkProvider, isSaved),
                          _buildPlaylistSection(),
                          const SizedBox(height: 30),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildPlayerViewport(),
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildMetaSection(context, authUser.uid, linkProvider, isSaved),
                      _buildPlaylistSection(),
                      const SizedBox(height: 30),
                    ],
                  ),
                ),
              ),
            ],
          );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _onBackButtonPressed();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
            onPressed: _onBackButtonPressed,
          ),
          title: Text(
            _currentLink.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 16),
          ),
        actions: [
          // 1. Audio Track Selector Option
          if (_parsedAudioTracks.isNotEmpty)
            Container(
              margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
              decoration: BoxDecoration(
                color: Colors.purple.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.purpleAccent.withValues(alpha: 0.4)),
              ),
              child: InkWell(
                onTap: () => _showAudioLanguageSelector(context),
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.translate_rounded, color: Colors.purpleAccent, size: 16),
                      const SizedBox(width: 4),
                      Text(
                        _selectedAudioTrack.length > 8
                            ? "${_selectedAudioTrack.substring(0, 7)}.."
                            : _selectedAudioTrack,
                        style: const TextStyle(
                          color: Colors.purpleAccent,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          const SizedBox(width: 4),

          // 2. HD Quality Selection Option
          Container(
            margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.primaryLight.withValues(alpha: 0.3)),
            ),
            child: InkWell(
              onTap: () => _showQualitySelector(context),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                child: Row(
                  children: [
                    Icon(Icons.hd_rounded, color: AppColors.primaryLight, size: 18),
                    const SizedBox(width: 4),
                    Text(
                      _selectedQuality.contains("Auto")
                          ? "Auto"
                          : (_selectedQuality.contains("1080")
                              ? "1080p"
                              : (_selectedQuality.contains("720")
                                  ? "720p"
                                  : (_selectedQuality.contains("480")
                                      ? "480p"
                                      : (_selectedQuality.contains("360")
                                          ? "360p"
                                          : _selectedQuality)))),
                      style: TextStyle(
                        color: AppColors.primaryLight,
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(width: 4),

          // 3. Download Option (Direct to Gallery)
          (_isDownloading || _isFetchingQualities)
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12.0),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      value: (_isDownloading && _downloadProgress > 0)
                          ? _downloadProgress
                          : null,
                      strokeWidth: 2.5,
                      color: AppColors.success,
                    ),
                  ),
                )
              : IconButton(
                  icon: Icon(Icons.file_download_rounded,
                      color: AppColors.success, size: 24),
                  tooltip: "Download Video to Gallery",
                  onPressed: _downloadVideo,
                ),

          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        child: Stack(
          children: [
            GestureDetector(
              onVerticalDragEnd: (details) {
                if (details.primaryVelocity != null && details.primaryVelocity! > 350) {
                  _onBackButtonPressed();
                }
              },
              child: playerContent,
            ),

            // ── Floating Live Download Progress & Cancel Notification Banner ────────────
            if (_isDownloading)
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: Material(
                  elevation: 10,
                  borderRadius: BorderRadius.circular(16),
                  color: AppColors.surface,
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.primaryLight, width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.45),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.2),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(Icons.file_download_rounded,
                                  color: AppColors.primaryLight, size: 18),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _downloadStatusText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Cancel Download Button
                            InkWell(
                              onTap: _cancelDownload,
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: AppColors.danger.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                      color: AppColors.danger.withValues(alpha: 0.4)),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.close_rounded,
                                        color: AppColors.danger, size: 14),
                                    SizedBox(width: 4),
                                    Text(
                                      "Cancel",
                                      style: TextStyle(
                                        color: AppColors.danger,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: _downloadProgress > 0 ? _downloadProgress : null,
                            backgroundColor: AppColors.glassBorder,
                            color: AppColors.primaryLight,
                            minHeight: 6,
                          ),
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
  );
}

  Future<void> _saveCurrentLinkToPrivateLibrary() async {
    final user = context.read<AuthProvider>().userModel;
    final linkProvider = context.read<LinkProvider>();

    try {
      final savedLink = LinkModel(
        id: 'saved_play_${DateTime.now().millisecondsSinceEpoch}',
        userId: user.uid,
        userName: user.displayName,
        userAvatar: user.photoUrl,
        title: _currentLink.title.isNotEmpty
            ? _currentLink.title
            : UrlExtractorService.cleanUrl(_currentLink.originalUrl),
        originalUrl: _currentLink.originalUrl,
        extractedMp4Url: _currentLink.extractedMp4Url,
        thumbnailUrl: _currentLink.thumbnailUrl,
        category: _currentLink.category.isNotEmpty ? _currentLink.category : "Movies",
        isPublic: false, // Default: ALWAYS Private
        createdAt: DateTime.now(),
      );

      final success = await linkProvider.addLink(savedLink);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              success
                  ? "🔒 Saved to your Private Library!"
                  : "❌ Failed to save link to library.",
            ),
            backgroundColor: success ? AppColors.success : AppColors.danger,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
        setState(() {});
      }
    } catch (_) {}
  }

  void _showFullTitleAndDescriptionModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.75,
          ),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(top: BorderSide(color: AppColors.glassBorder, width: 1.5)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Top Handle
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.textMuted.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  "FULL TITLE & DESCRIPTION",
                  style: TextStyle(
                    color: AppColors.primaryLight,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 10),
                SelectableText(
                  _currentLink.title,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 16),
                Divider(color: AppColors.glassBorder, height: 1),
                const SizedBox(height: 16),
                Text(
                  "Description / Details",
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                SelectableText(
                  _currentLink.description.trim().isNotEmpty
                      ? _currentLink.description
                      : "No additional description provided for this video.",
                  style: TextStyle(
                    color: _currentLink.description.trim().isNotEmpty
                        ? AppColors.textPrimary
                        : AppColors.textMuted,
                    fontSize: 13.5,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 20),
                // Metadata Badges Row
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _currentLink.category,
                        style: TextStyle(
                          color: AppColors.primaryLight,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      "Uploaded by ${_currentLink.userName}",
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMetaSection(
    BuildContext context,
    String userId,
    LinkProvider linkProvider,
    bool isSaved,
  ) {
    final formattedDate = DateFormat('MMM dd, yyyy').format(_currentLink.createdAt);
    // Show "Save Private" ONLY when playing via Instant Play (not from saved library)
    final bool showSavePrivateOption = widget.isTempPlayback;

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Tags Bar (Stream Type, Quality Chip, Category, Privacy)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                // Stream Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: _isYouTube
                        ? Colors.red.withValues(alpha: 0.15)
                        : _currentLink.isExtracted
                            ? AppColors.success.withValues(alpha: 0.15)
                            : AppColors.surfaceLight,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _isYouTube
                          ? Colors.red
                          : _currentLink.isExtracted
                              ? AppColors.success
                              : AppColors.glassBorder,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _isYouTube
                            ? Icons.play_circle_filled
                            : _currentLink.isExtracted
                                ? Icons.flash_on_rounded
                                : Icons.stream_rounded,
                        size: 13,
                        color: _isYouTube
                            ? Colors.red
                            : _currentLink.isExtracted
                                ? AppColors.success
                                : AppColors.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _isYouTube
                            ? "YouTube Player"
                            : _currentLink.isExtracted
                                ? "Ultra Stream"
                                : "Web Stream Playback",
                        style: TextStyle(
                          color: _isYouTube
                              ? Colors.red
                              : _currentLink.isExtracted
                                  ? AppColors.success
                                  : AppColors.textSecondary,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // Video Quality Chip Button
                GestureDetector(
                  onTap: () => _showQualitySelector(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.primaryLight.withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.high_quality_rounded,
                            size: 13, color: AppColors.primaryLight),
                        const SizedBox(width: 4),
                        Text(
                          _selectedQuality,
                          style: TextStyle(
                            color: AppColors.primaryLight,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // Audio Track Chip Button
                GestureDetector(
                  onTap: () => _showAudioLanguageSelector(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.primaryLight.withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.volume_up_rounded,
                            size: 13, color: AppColors.primaryLight),
                        const SizedBox(width: 4),
                        Text(
                          "Audio: $_selectedAudioTrack",
                          style: TextStyle(
                            color: AppColors.primaryLight,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // Category Chip
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: _currentLink.category == "18+ / Adult"
                        ? AppColors.danger.withValues(alpha: 0.15)
                        : AppColors.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _currentLink.category == "18+ / Adult"
                          ? AppColors.danger
                          : AppColors.primaryLight.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Text(
                    _currentLink.category,
                    style: TextStyle(
                      color: _currentLink.category == "18+ / Adult"
                          ? AppColors.danger
                          : AppColors.primaryLight,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // Privacy Chip
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.glassBorder),
                  ),
                  child: Text(
                    _currentLink.isPublic ? "Public" : "Private",
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 2. Title & Channel Info (Limited to max 2 lines; click to open full description modal)
          GestureDetector(
            onTap: () => _showFullTitleAndDescriptionModal(context),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    _currentLink.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      height: 1.3,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.more_horiz_rounded,
                    color: AppColors.primaryLight.withValues(alpha: 0.8),
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          Row(
            children: [
              CircleAvatar(
                radius: 14,
                backgroundColor: AppColors.primaryLight.withValues(alpha: 0.2),
                backgroundImage: _currentLink.userAvatar.isNotEmpty
                    ? NetworkImage(_currentLink.userAvatar)
                    : null,
                child: _currentLink.userAvatar.isEmpty
                    ? Text(
                        _currentLink.userName.isNotEmpty
                            ? _currentLink.userName[0].toUpperCase()
                            : "U",
                        style: TextStyle(
                          color: AppColors.primaryLight,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 8),
              Text(
                _currentLink.userName,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              const Spacer(),
              Icon(Icons.calendar_today_rounded, size: 13, color: AppColors.primaryLight),
              const SizedBox(width: 4),
              Text(
                (_currentLink.videoUploadDate != null && _currentLink.videoUploadDate!.isNotEmpty)
                    ? _currentLink.videoUploadDate!
                    : formattedDate,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // 3. Structured Quick Action Bar Grid (Download, Audio Lang, HD Quality, Edit, Save Private)
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.glassBorder, width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                // 1. Direct Video Download Action
                _buildActionButton(
                  icon: Icons.file_download_rounded,
                  label: "Download Video",
                  color: AppColors.primaryLight,
                  onTap: _downloadVideo,
                ),
                const SizedBox(width: 8),

                // 2. Audio Language Selector Action
                _buildActionButton(
                  icon: Icons.translate_rounded,
                  label: "Audio Language",
                  color: AppColors.primaryLight,
                  onTap: () => _showAudioLanguageSelector(context),
                ),
                const SizedBox(width: 8),

                // 3. Quality Selector Action
                _buildActionButton(
                  icon: Icons.hd_rounded,
                  label: "HD Quality",
                  color: AppColors.primaryLight,
                  onTap: () => _showQualitySelector(context),
                ),
                const SizedBox(width: 8),

                // 4. Edit Link Action (For Owner) or Save Private
                if (_currentLink.userId == userId)
                  _buildActionButton(
                    icon: Icons.edit_note_rounded,
                    label: "Edit Link",
                    color: AppColors.primaryLight,
                    onTap: () => showEditLinkDialog(context, _currentLink),
                  )
                else if (showSavePrivateOption)
                  _buildActionButton(
                    icon: Icons.lock_outline_rounded,
                    label: "Save Private",
                    color: AppColors.primaryLight,
                    onTap: _saveCurrentLinkToPrivateLibrary,
                  ),
              ],
            ),
          ),


          const SizedBox(height: 16),

          // 4. Structured Original URL Card with Copy Action
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.glassBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.15),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(Icons.link_rounded, color: AppColors.primaryLight, size: 16),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          "Original Link",
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: _copyOriginalUrl,
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: AppColors.primaryLight.withValues(alpha: 0.4)),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.content_copy_rounded, color: AppColors.primaryLight, size: 12),
                              SizedBox(width: 4),
                              Text(
                                "Copy",
                                style: TextStyle(
                                  color: AppColors.primaryLight,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.glassBorder.withValues(alpha: 0.5)),
                  ),
                  child: SelectableText(
                    _currentLink.originalUrl,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: _openInBrowser,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.primaryLight.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.open_in_browser_rounded,
                            color: AppColors.primaryLight, size: 16),
                        SizedBox(width: 6),
                        Text(
                          "Open in Browser",
                          style: TextStyle(
                            color: AppColors.primaryLight,
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 5. HIDDEN DIRECT MP4 STREAM CARD
          if (_currentLink.isExtracted) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.security_rounded, color: AppColors.success, size: 16),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Direct MP4 Stream Active",
                          style: TextStyle(
                            color: AppColors.success,
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          "Stream URL is encrypted & active for high-speed playback.",
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          // 6. Description Note Section
          if (_currentLink.description.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Description / Notes",
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _currentLink.description,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Playlist Section ─────────────────────────────────────────────────────────
  Widget _buildPlaylistSection() {
    if (_playlist.length <= 1) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Row(
            children: [
              Icon(Icons.playlist_play_rounded,
                  color: AppColors.primaryLight, size: 22),
              const SizedBox(width: 8),
              Text(
                'Up Next  (${_playlistIndex + 1} / ${_playlist.length})',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        ListView.separated(
          physics: const NeverScrollableScrollPhysics(),
          shrinkWrap: true,
          itemCount: _playlist.length,
          separatorBuilder: (_, ix) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final item = _playlist[index];
            final isCurrent = index == _playlistIndex;

            return GestureDetector(
              onTap: isCurrent ? null : () => _playAtIndex(index),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                decoration: BoxDecoration(
                  color: isCurrent
                      ? AppColors.primaryLight.withValues(alpha: 0.12)
                      : AppColors.cardBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isCurrent
                        ? AppColors.primaryLight.withValues(alpha: 0.6)
                        : AppColors.glassBorder,
                    width: isCurrent ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    // Thumbnail
                    ClipRRect(
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(11),
                        bottomLeft: Radius.circular(11),
                      ),
                      child: SizedBox(
                        width: 90,
                        height: 65,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            item.thumbnailUrl.isNotEmpty
                                ? Image.network(
                                    item.thumbnailUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stack) =>
                                        Container(color: AppColors.surfaceLight),
                                  )
                                : Container(color: AppColors.surfaceLight),
                            if (isCurrent)
                              Container(
                                color: Colors.black45,
                                child: Center(
                                  child: Icon(Icons.play_circle_fill_rounded,
                                      color: AppColors.primaryLight, size: 28),
                                ),
                              )
                            else
                              const Center(
                                child: Icon(Icons.play_arrow_rounded,
                                    color: Colors.white70, size: 24),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Info
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (isCurrent)
                              Container(
                                margin: const EdgeInsets.only(bottom: 4),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'NOW PLAYING',
                                  style: TextStyle(
                                    color: AppColors.primaryLight,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                              ),
                            Text(
                              item.title.isNotEmpty ? item.title : 'Video ${index + 1}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isCurrent
                                    ? AppColors.textPrimary
                                    : AppColors.textSecondary,
                                fontSize: 12.5,
                                fontWeight: isCurrent
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                height: 1.3,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '#${index + 1}',
                              style: TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (!isCurrent)
                      Padding(
                        padding: EdgeInsets.only(right: 10),
                        child: Icon(Icons.chevron_right_rounded,
                            color: AppColors.textMuted, size: 20),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
      ),
    );
  }
}

class HlsAudioTrack {
  final String rawName;
  final String displayName;
  final String language;
  final String uri;
  final bool isDefault;

  HlsAudioTrack({
    required this.rawName,
    required this.displayName,
    required this.language,
    required this.uri,
    this.isDefault = false,
  });
}