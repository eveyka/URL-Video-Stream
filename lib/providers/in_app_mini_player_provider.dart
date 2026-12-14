import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import '../models/link_model.dart';
import '../views/player/video_player_screen.dart';
import 'link_provider.dart';
import '../main.dart';

import '../services/url_extractor_service.dart';
import '../services/pip_service.dart';
import '../services/playback_settings_service.dart';
import '../utils/constants.dart';

class InAppMiniPlayerProvider extends ChangeNotifier {
  LinkModel? _currentLink;
  List<LinkModel>? _playlist;
  int _playlistIndex = 0;
  bool _isTempPlayback = false;

  VideoPlayerController? _videoPlayerController;
  ChewieController? _chewieController;
  YoutubePlayerController? _youtubeController;

  bool _isYouTube = false;
  bool _isPlaying = false;
  bool _isBuffering = false;
  bool _isVisible = false;
  bool _isExtractingInBackground = false;
  String? _lastSyncedDuration;
  bool? _lastPipEnabled;
  bool? _lastPipPlaying;
  double? _lastPipAspect;

  LinkModel? get currentLink => _currentLink;
  List<LinkModel>? get playlist => _playlist;
  int get playlistIndex => _playlistIndex;
  bool get isTempPlayback => _isTempPlayback;

  VideoPlayerController? get videoPlayerController => _videoPlayerController;
  ChewieController? get chewieController => _chewieController;
  YoutubePlayerController? get youtubeController => _youtubeController;

  bool get isYouTube => _isYouTube;
  bool get isPlaying => _isPlaying;
  bool get isVisible => _isVisible;
  bool get isExtractingInBackground => _isExtractingInBackground;

  bool get isBuffering {
    if (_isYouTube && _youtubeController != null) {
      return _youtubeController!.value.playerState == PlayerState.buffering;
    } else if (_videoPlayerController != null) {
      return _videoPlayerController!.value.isBuffering;
    }
    return false;
  }

  void _disposeExistingControllersIfDifferent({
    VideoPlayerController? nextVideo,
    ChewieController? nextChewie,
    YoutubePlayerController? nextYoutube,
  }) {
    final oldVideo = _videoPlayerController;
    final oldChewie = _chewieController;
    final oldYoutube = _youtubeController;

    if (oldVideo != null && oldVideo != nextVideo) {
      oldVideo.removeListener(_onControllerStateChange);
      try {
        oldVideo.pause();
        oldVideo.dispose();
      } catch (_) {}
      _videoPlayerController = null;
    } else {
      oldVideo?.removeListener(_onControllerStateChange);
    }

    if (oldChewie != null && oldChewie != nextChewie) {
      try {
        oldChewie.pause();
        oldChewie.dispose();
      } catch (_) {}
      _chewieController = null;
    }

    if (oldYoutube != null && oldYoutube != nextYoutube) {
      oldYoutube.removeListener(_onControllerStateChange);
      try {
        oldYoutube.pause();
        oldYoutube.dispose();
      } catch (_) {}
      _youtubeController = null;
    } else {
      oldYoutube?.removeListener(_onControllerStateChange);
    }
  }

  /// Activates in-app mini player with active controllers from VideoPlayerScreen
  void activateMiniPlayer({
    required LinkModel link,
    List<LinkModel>? playlist,
    int playlistIndex = 0,
    bool isTempPlayback = false,
    required VideoPlayerController? videoPlayerController,
    required ChewieController? chewieController,
    required YoutubePlayerController? youtubeController,
    required bool isYouTube,
  }) {
    // Prevent controller & listener leaks if a previous mini player session was active
    _disposeExistingControllersIfDifferent(
      nextVideo: videoPlayerController,
      nextChewie: chewieController,
      nextYoutube: youtubeController,
    );

    _currentLink = link;
    _playlist = playlist;
    _playlistIndex = playlistIndex;
    _isTempPlayback = isTempPlayback;
    _videoPlayerController = videoPlayerController;
    _chewieController = chewieController;
    _youtubeController = youtubeController;
    _isYouTube = isYouTube;
    _isVisible = true;
    _lastSyncedDuration = link.duration;

    _updatePlayingState();
    _isBuffering = isBuffering;
    _syncPip();

    _videoPlayerController?.addListener(_onControllerStateChange);
    _youtubeController?.addListener(_onControllerStateChange);

    // 🚀 If user pressed Back or swiped down while video was extracting:
    // Seamlessly complete extraction in background and auto-start playback in Mini Player!
    if (_videoPlayerController == null && _youtubeController == null) {
      _startBackgroundExtractionForMiniPlayer(link);
    }

    notifyListeners();
  }

  InAppMiniPlayerProvider() {
    PipService.listenPipAction((action) {
      if (_isVisible && action == 'play_pause') {
        togglePlayPause();
      }
    });
  }

  void _syncPip() {
    final enablePip = PlaybackSettingsService.showMiniPlayer && _isVisible && _isPlaying;
    double aspect = 16.0 / 9.0;
    if (!_isYouTube && _videoPlayerController != null && _videoPlayerController!.value.isInitialized) {
      final ratio = _videoPlayerController!.value.aspectRatio;
      if (ratio > 0.42 && ratio < 2.39) {
        aspect = ratio;
      }
    }
    if (_lastPipEnabled == enablePip &&
        _lastPipPlaying == _isPlaying &&
        _lastPipAspect == aspect) {
      return;
    }
    _lastPipEnabled = enablePip;
    _lastPipPlaying = _isPlaying;
    _lastPipAspect = aspect;
    PipService.setPipEnabled(enabled: enablePip, isPlaying: _isPlaying, aspectRatio: aspect);
  }

  Future<void> _startBackgroundExtractionForMiniPlayer(LinkModel link) async {
    if (_isExtractingInBackground) return;
    _isExtractingInBackground = true;
    notifyListeners();

    try {
      final originalUrl = link.originalUrl;

      // 1. YouTube check
      if (VideoPlayerScreen.isYouTubeUrl(originalUrl)) {
        final videoId = VideoPlayerScreen.extractYouTubeId(originalUrl);
        if (videoId != null && videoId.isNotEmpty) {
          _youtubeController = YoutubePlayerController(
            initialVideoId: videoId,
            flags: const YoutubePlayerFlags(autoPlay: true, mute: false),
          );
          _isYouTube = true;
          _youtubeController?.addListener(_onControllerStateChange);
          _updatePlayingState();
          _syncPip();
          _isExtractingInBackground = false;
          notifyListeners();
          return;
        }
      }

      // 2. Perform background extraction
      final result = await UrlExtractorService.extractMediaUrl(originalUrl);
      if (!_isVisible || _currentLink?.id != link.id) return; // User closed mini player during extraction

      final targetUrl = result.extractedMp4Url ?? originalUrl;
      if (targetUrl.isNotEmpty) {
        if (VideoPlayerScreen.isYouTubeUrl(targetUrl)) {
          final videoId = VideoPlayerScreen.extractYouTubeId(targetUrl);
          if (videoId != null && videoId.isNotEmpty) {
            _youtubeController = YoutubePlayerController(
              initialVideoId: videoId,
              flags: const YoutubePlayerFlags(autoPlay: true, mute: false),
            );
            _isYouTube = true;
            _youtubeController?.addListener(_onControllerStateChange);
            _updatePlayingState();
            _syncPip();
          }
        } else {
          Map<String, String>? playerHeaders;
          if (targetUrl.contains('indiansexstories')) {
            playerHeaders = {
              'User-Agent':
                  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
              'Referer': 'https://www.indiansexstories3.com/',
            };
          } else if (targetUrl.contains('pornhub')) {
            playerHeaders = AppConstants.imageHeaders;
          }
          final controller = VideoPlayerController.networkUrl(
            Uri.parse(UrlExtractorService.cleanUrl(targetUrl)),
            httpHeaders: playerHeaders ?? const {},
          );
          await controller.initialize();
          if (!_isVisible || _currentLink?.id != link.id) {
            controller.dispose();
            return;
          }
          controller.addListener(_onControllerStateChange);
          controller.play();
          _videoPlayerController = controller;
          _isYouTube = false;
          _updatePlayingState();
          _syncPip();
        }
      }
    } catch (e) {
      debugPrint("Mini player background extraction note: $e");
    } finally {
      _isExtractingInBackground = false;
      notifyListeners();
    }
  }

  void _onControllerStateChange() {
    final bool prevPlaying = _isPlaying;
    final bool prevBuffering = _isBuffering;

    _updatePlayingState();
    final bool currentBuffering = isBuffering;
    _isBuffering = currentBuffering;
    _syncPip();

    bool durationChanged = false;
    // ⏱️ Auto-monitor & sync real video duration only when duration changes
    if (_currentLink != null && _currentLink!.id.isNotEmpty) {
      Duration? d;
      if (!_isYouTube && _videoPlayerController != null && _videoPlayerController!.value.isInitialized) {
        d = _videoPlayerController!.value.duration;
      } else if (_isYouTube && _youtubeController != null) {
        d = _youtubeController!.metadata.duration;
      }
      if (d != null && d > Duration.zero) {
        final formatted = _formatDuration(d);
        if (formatted.isNotEmpty &&
            formatted != "00:00" &&
            formatted != "0:00" &&
            _lastSyncedDuration != formatted) {
          _lastSyncedDuration = formatted;
          durationChanged = true;
          _currentLink = _currentLink!.copyWith(duration: formatted);
          final navContext = appNavigatorKey.currentContext;
          if (navContext != null) {
            try {
              navContext.read<LinkProvider>().updateVideoDuration(_currentLink!.id, formatted);
            } catch (_) {}
          }
        }
      }
    }

    // 🚨 Prevent ghost audio:
    // If mini player is NOT visible on screen, audio/video MUST NOT play silently!
    if (!_isVisible && _isPlaying) {
      final navContext = appNavigatorKey.currentContext;
      final isVideoScreenActive = navContext != null && ModalRoute.of(navContext)?.settings.name == 'VideoPlayerScreen';
      if (!isVideoScreenActive) {
        forcePauseIfInvisible();
        return;
      }
    }

    if (prevPlaying != _isPlaying || prevBuffering != currentBuffering || durationChanged) {
      notifyListeners();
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

  void forcePauseIfInvisible() {
    try {
      _videoPlayerController?.pause();
      _chewieController?.pause();
      _youtubeController?.pause();
    } catch (_) {}
    _isPlaying = false;
    PipService.setPipEnabled(enabled: false, isPlaying: false);
    notifyListeners();
  }

  void _updatePlayingState() {
    if (_isYouTube && _youtubeController != null) {
      _isPlaying = _youtubeController!.value.isPlaying;
    } else if (_videoPlayerController != null) {
      _isPlaying = _videoPlayerController!.value.isPlaying;
    } else {
      _isPlaying = false;
    }
  }

  void togglePlayPause() {
    if (_isYouTube && _youtubeController != null) {
      if (_isPlaying) {
        _youtubeController!.pause();
      } else {
        _youtubeController!.play();
      }
    } else if (_videoPlayerController != null) {
      if (_isPlaying) {
        _videoPlayerController!.pause();
        _chewieController?.pause();
      } else {
        _videoPlayerController!.play();
      }
    }
    _updatePlayingState();
    _syncPip();
    notifyListeners();
  }

  void dismissMiniPlayer() {
    _videoPlayerController?.removeListener(_onControllerStateChange);
    _youtubeController?.removeListener(_onControllerStateChange);

    try {
      _videoPlayerController?.pause();
      _chewieController?.pause();
      _youtubeController?.pause();
    } catch (_) {}

    try {
      _videoPlayerController?.dispose();
      _chewieController?.dispose();
      _youtubeController?.dispose();
    } catch (_) {}

    _videoPlayerController = null;
    _chewieController = null;
    _youtubeController = null;

    _currentLink = null;
    _playlist = null;
    _isVisible = false;
    _isPlaying = false;
    _isExtractingInBackground = false;

    PipService.setPipEnabled(enabled: false, isPlaying: false);

    notifyListeners();
  }

  /// Restores full screen VideoPlayerScreen seamlessly reusing active controllers
  void restoreToFullScreen(BuildContext context) {
    if (_currentLink == null) return;

    final linkToRestore = _currentLink!;
    final playlistToRestore = _playlist;
    final indexToRestore = _playlistIndex;
    final isTempToRestore = _isTempPlayback;

    final existingVideo = _videoPlayerController;
    final existingChewie = _chewieController;
    final existingYoutube = _youtubeController;
    final existingIsYT = _isYouTube;

    detachControllersForFullScreen();

    final navState = Navigator.maybeOf(context, rootNavigator: true) ?? appNavigatorKey.currentState;
    if (navState != null) {
      navState.push(
        VideoPlayerScreen.route(
          link: linkToRestore,
          playlist: playlistToRestore,
          playlistIndex: indexToRestore,
          isTempPlayback: isTempToRestore,
          existingVideoPlayerController: existingVideo,
          existingChewieController: existingChewie,
          existingYoutubeController: existingYoutube,
          existingIsYouTube: existingIsYT,
        ),
      );
    }
  }

  /// Detaches controllers when VideoPlayerScreen takes back control
  void detachControllersForFullScreen() {
    _videoPlayerController?.removeListener(_onControllerStateChange);
    _youtubeController?.removeListener(_onControllerStateChange);
    _videoPlayerController = null;
    _chewieController = null;
    _youtubeController = null;
    _isVisible = false;
    PipService.setPipEnabled(enabled: false, isPlaying: false);
    notifyListeners();
  }
}
