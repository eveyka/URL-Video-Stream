import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

class FullScreenVideoPlayer extends StatefulWidget {
  final VideoPlayerController controller;
  final bool isPortrait;
  final String title;
  final Map<String, String> qualities;
  final String selectedQuality;
  final Function(String label, String url)? onQualityChanged;
  final List<String> audioTracks;
  final String selectedAudioTrack;
  final Function(String track)? onAudioTrackChanged;

  const FullScreenVideoPlayer({
    super.key,
    required this.controller,
    required this.isPortrait,
    this.title = '',
    this.qualities = const {},
    this.selectedQuality = 'Auto (Adaptive)',
    this.onQualityChanged,
    this.audioTracks = const [],
    this.selectedAudioTrack = 'Default',
    this.onAudioTrackChanged,
  });

  @override
  State<FullScreenVideoPlayer> createState() => _FullScreenVideoPlayerState();
}

class _FullScreenVideoPlayerState extends State<FullScreenVideoPlayer> {
  static const MethodChannel _platformChannel =
      MethodChannel('video.play.in.link_saver/media_scanner');

  late final TransformationController _transformationController;

  bool _showControls = true;
  double _zoomScale = 1.0;
  BoxFit _videoFit = BoxFit.contain;

  // Screen Lock State
  bool _isLocked = false;
  bool _showLockOverlay = false;
  Timer? _lockOverlayTimer;

  // Scrubbing & Seeking Tooltip
  bool _isScrubbing = false;
  double _scrubValue = 0.0;
  Duration _scrubTargetDuration = Duration.zero;

  // Horizontal Drag Seeking HUD
  double _dragAccumulator = 0.0;
  bool _showSwipeHUD = false;
  String _swipeHUDText = "";
  String _swipeHUDSubtext = "";
  IconData _swipeHUDIcon = Icons.fast_forward_rounded;
  Timer? _swipeHUDTimer;

  // Vertical Drag Brightness & Volume HUD
  double _brightness = 0.5;
  double _volume = 0.5;
  bool _isDraggingLeft = true;
  bool _showBrightnessHUD = false;
  bool _showVolumeHUD = false;
  Timer? _verticalHUDTimer;

  // Lock / Unlock Toast HUD
  bool _showToastHUD = false;
  String _toastHUDText = "";
  IconData _toastHUDIcon = Icons.lock_rounded;
  Timer? _toastHUDTimer;

  // YouTube Style Double Tap Seeking State
  bool _showDoubleTapLeft = false;
  bool _showDoubleTapRight = false;
  Timer? _doubleTapTimer;

  // 🚀 Playback Speed & 2X Long Press Boost System
  double _currentPlaybackSpeed = 1.0;
  bool _isLongPressBoosting = false;
  late String _activeQuality;
  late String _activeAudioTrack;

  void _onDoubleTapDown(TapDownDetails details, double screenWidth) {
    if (_isLocked) return;

    final dx = details.globalPosition.dx;
    final val = widget.controller.value;
    if (!val.isInitialized) return;

    _doubleTapTimer?.cancel();

    if (dx < (screenWidth * 0.42)) {
      final pos = val.position;
      final target = pos - const Duration(seconds: 10);
      widget.controller.seekTo(target < Duration.zero ? Duration.zero : target);

      setState(() {
        _showDoubleTapLeft = true;
        _showDoubleTapRight = false;
      });
    } else if (dx > (screenWidth * 0.58)) {
      final pos = val.position;
      final duration = val.duration;
      final target = pos + const Duration(seconds: 10);
      final clamped = duration > Duration.zero
          ? (target >= duration
              ? (duration > const Duration(seconds: 1)
                  ? duration - const Duration(milliseconds: 300)
                  : duration)
              : target)
          : target;
      widget.controller.seekTo(clamped);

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

  // ── Long Press 2X Speed Boost ──────────────────────────────────────────────
  void _onLongPressStart(LongPressStartDetails details) {
    if (_isLocked) return;
    if (!widget.controller.value.isInitialized) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _isLongPressBoosting = true;
    });
    widget.controller.setPlaybackSpeed(2.0);
  }

  void _onLongPressEnd(LongPressEndDetails details) {
    if (_isLocked) return;
    if (!_isLongPressBoosting) return;
    setState(() {
      _isLongPressBoosting = false;
    });
    widget.controller.setPlaybackSpeed(_currentPlaybackSpeed);
  }

  @override
  void initState() {
    super.initState();
    _activeQuality = widget.selectedQuality;
    _activeAudioTrack = widget.selectedAudioTrack;
    _transformationController = TransformationController();

    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
    ));

    final isPortraitVideo = widget.isPortrait ||
        (widget.controller.value.isInitialized &&
            widget.controller.value.size.height > widget.controller.value.size.width);

    if (isPortraitVideo) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]);
    } else {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    }

    _initSystemLevels();
  }

  Future<void> _initSystemLevels() async {
    try {
      final double? b = await _platformChannel.invokeMethod<double>('getBrightness');
      if (b != null && b > 0) {
        _brightness = b.clamp(0.01, 1.0);
      }
    } catch (_) {}

    try {
      final double? v = await _platformChannel.invokeMethod<double>('getVolume');
      if (v != null) {
        _volume = v.clamp(0.0, 1.0);
      } else {
        _volume = widget.controller.value.volume.clamp(0.0, 1.0);
      }
    } catch (_) {
      _volume = widget.controller.value.volume.clamp(0.0, 1.0);
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _transformationController.dispose();
    _swipeHUDTimer?.cancel();
    _verticalHUDTimer?.cancel();
    _lockOverlayTimer?.cancel();
    _toastHUDTimer?.cancel();
    _doubleTapTimer?.cancel();

    _platformChannel.invokeMethod('resetBrightness');

    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
    ]);
    super.dispose();
  }

  void _togglePlay() {
    if (_isLocked) return;
    setState(() {
      if (widget.controller.value.isPlaying) {
        widget.controller.pause();
      } else {
        widget.controller.play();
      }
    });
  }

  void _cycleFitMode() {
    if (_isLocked) return;
    _transformationController.value = Matrix4.identity();
    setState(() {
      _zoomScale = 1.0;
      if (_videoFit == BoxFit.contain) {
        _videoFit = BoxFit.fill;
      } else if (_videoFit == BoxFit.fill) {
        _videoFit = BoxFit.cover;
      } else {
        _videoFit = BoxFit.contain;
      }
    });
    final label = _videoFit == BoxFit.contain
        ? "Original Fit (Contain)"
        : _videoFit == BoxFit.fill
            ? "Stretch to Screen"
            : "Zoom (Cover Screen)";
    _showToast(label, Icons.aspect_ratio_rounded);
  }

  void _toggleLock() {
    setState(() {
      _isLocked = !_isLocked;
      if (_isLocked) {
        _showControls = false;
        _showLockOverlay = true;
        _startLockOverlayTimer();
        _showToast("Screen Locked", Icons.lock_rounded);
      } else {
        _showControls = true;
        _showLockOverlay = false;
        _lockOverlayTimer?.cancel();
        _showToast("Screen Unlocked", Icons.lock_open_rounded);
      }
    });
  }

  void _startLockOverlayTimer() {
    _lockOverlayTimer?.cancel();
    _lockOverlayTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && _isLocked) {
        setState(() {
          _showLockOverlay = false;
        });
      }
    });
  }

  void _onScreenTap() {
    if (_isLocked) {
      setState(() {
        _showLockOverlay = !_showLockOverlay;
      });
      if (_showLockOverlay) {
        _startLockOverlayTimer();
      } else {
        _lockOverlayTimer?.cancel();
      }
    } else {
      setState(() {
        _showControls = !_showControls;
      });
    }
  }

  void _showToast(String text, IconData icon) {
    _toastHUDTimer?.cancel();
    setState(() {
      _toastHUDText = text;
      _toastHUDIcon = icon;
      _showToastHUD = true;
    });
    _toastHUDTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) {
        setState(() {
          _showToastHUD = false;
        });
      }
    });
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

  // ── Horizontal Drag (Seek) ──────────────────────────────────────────────────
  void _onHorizontalDragStart(DragStartDetails details) {
    if (_isLocked) return;
    _dragAccumulator = 0.0;
    _swipeHUDTimer?.cancel();
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    if (_isLocked) return;
    _dragAccumulator += details.primaryDelta ?? 0;

    final val = widget.controller.value;
    if (!val.isInitialized) return;

    final duration = val.duration;
    if (duration <= Duration.zero) return;

    final secondsDelta = (_dragAccumulator / 70.0 * 10).round();
    if (secondsDelta == 0) return;

    final newPos = val.position + Duration(seconds: secondsDelta);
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
    if (_isLocked) return;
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

    final val = widget.controller.value;
    if (!val.isInitialized) return;

    final duration = val.duration;
    if (duration <= Duration.zero) return;

    final secondsDelta = (_dragAccumulator / 70.0 * 10).round();
    if (secondsDelta != 0) {
      final newPos = val.position + Duration(seconds: secondsDelta);
      final clampedPos = newPos < Duration.zero
          ? Duration.zero
          : (duration > Duration.zero && newPos >= duration
              ? (duration > const Duration(seconds: 1)
                  ? duration - const Duration(milliseconds: 300)
                  : duration)
              : newPos);

      widget.controller.seekTo(clampedPos);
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

  // ── Vertical Drag (Left = Brightness, Right = Volume) ───────────────────────
  void _onVerticalDragStart(DragStartDetails details, double screenWidth) {
    if (_isLocked) return;
    _verticalHUDTimer?.cancel();
    _isDraggingLeft = details.globalPosition.dx < (screenWidth / 2);
  }

  void _onVerticalDragUpdate(DragUpdateDetails details, double screenHeight) {
    if (_isLocked) return;
    final delta = -details.primaryDelta! / (screenHeight * 0.6);

    _verticalHUDTimer?.cancel();
    setState(() {
      if (_isDraggingLeft) {
        _brightness = (_brightness + delta).clamp(0.01, 1.0);
        _showBrightnessHUD = true;
        _showVolumeHUD = false;
        _platformChannel.invokeMethod('setBrightness', {'brightness': _brightness});
      } else {
        _volume = (_volume + delta).clamp(0.0, 1.0);
        _showVolumeHUD = true;
        _showBrightnessHUD = false;
        _platformChannel.invokeMethod('setVolume', {'volume': _volume});
        widget.controller.setVolume(_volume);
      }
    });
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    if (_isLocked) return;
    _verticalHUDTimer?.cancel();
    _verticalHUDTimer = Timer(const Duration(milliseconds: 1000), () {
      if (mounted) {
        setState(() {
          _showBrightnessHUD = false;
          _showVolumeHUD = false;
        });
      }
    });
  }

  // ── Modal Sheets for Controls (Speed, Quality, Language) ───────────────────
  void _showSpeedSelector(BuildContext context) {
    final speeds = [0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];
    final isLandscape = MediaQuery.of(context).orientation == Orientation.landscape;
    final screenHeight = MediaQuery.of(context).size.height;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Center(
          child: Container(
            constraints: BoxConstraints(
              maxHeight: isLandscape ? screenHeight * 0.75 : screenHeight * 0.55,
              maxWidth: 420,
            ),
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                      const Icon(Icons.speed_rounded, color: Colors.white, size: 20),
                      const SizedBox(width: 8),
                      const Text(
                        "Playback Speed",
                        style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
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
                Flexible(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: speeds.map((speed) {
                        final isSelected = (_currentPlaybackSpeed - speed).abs() < 0.01;
                        return ChoiceChip(
                          label: Text(
                            speed == 1.0 ? "1.0x (Normal)" : "${speed}x",
                            style: TextStyle(
                              color: isSelected ? Colors.black : Colors.white,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                              fontSize: 12.5,
                            ),
                          ),
                          selected: isSelected,
                          selectedColor: Colors.white,
                          backgroundColor: Colors.white.withValues(alpha: 0.1),
                          side: BorderSide(
                            color: isSelected ? Colors.white : Colors.white24,
                            width: 1.0,
                          ),
                          onSelected: (selected) {
                            if (selected) {
                              Navigator.pop(ctx);
                              setState(() {
                                _currentPlaybackSpeed = speed;
                              });
                              widget.controller.setPlaybackSpeed(speed);
                              _showToast("Speed: ${speed}x", Icons.speed_rounded);
                            }
                          },
                        );
                      }).toList(),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showQualitySelector(BuildContext context) {
    if (widget.qualities.isEmpty) {
      _showToast("Auto Quality Stream", Icons.hd_rounded);
      return;
    }

    final isLandscape = MediaQuery.of(context).orientation == Orientation.landscape;
    final screenHeight = MediaQuery.of(context).size.height;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Center(
          child: Container(
            constraints: BoxConstraints(
              maxHeight: isLandscape ? screenHeight * 0.75 : screenHeight * 0.55,
              maxWidth: 420,
            ),
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                      const Icon(Icons.hd_rounded, color: Colors.white, size: 20),
                      const SizedBox(width: 8),
                      const Text(
                        "Playback Quality",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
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
                Flexible(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: widget.qualities.entries.map((entry) {
                        final isSelected = _activeQuality == entry.key;
                        return InkWell(
                          onTap: () {
                            Navigator.pop(ctx);
                            setState(() => _activeQuality = entry.key);
                            widget.onQualityChanged?.call(entry.key, entry.value);
                            _showToast("Quality: ${entry.key}", Icons.hd_rounded);
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 2.5),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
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
                                  child: Text(
                                    entry.key,
                                    style: TextStyle(
                                      color: isSelected ? Colors.white : Colors.white70,
                                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                      fontSize: 13.5,
                                    ),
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
                      }).toList(),
                    ),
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

  void _showAudioTrackSelector(BuildContext context) {
    if (widget.audioTracks.isEmpty) {
      _showToast("Default Audio Track Active", Icons.translate_rounded);
      return;
    }

    final isLandscape = MediaQuery.of(context).orientation == Orientation.landscape;
    final screenHeight = MediaQuery.of(context).size.height;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Center(
          child: Container(
            constraints: BoxConstraints(
              maxHeight: isLandscape ? screenHeight * 0.75 : screenHeight * 0.55,
              maxWidth: 420,
            ),
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                      const Icon(Icons.translate_rounded, color: Colors.white, size: 20),
                      const SizedBox(width: 8),
                      const Text(
                        "Audio Language / Track",
                        style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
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
                Flexible(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: widget.audioTracks.map((track) {
                        final isSelected = _activeAudioTrack == track;
                        return InkWell(
                          onTap: () {
                            Navigator.pop(ctx);
                            setState(() => _activeAudioTrack = track);
                            widget.onAudioTrackChanged?.call(track);
                            _showToast("Audio: $track", Icons.translate_rounded);
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 2.5),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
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
                                  child: Text(
                                    track,
                                    style: TextStyle(
                                      color: isSelected ? Colors.white : Colors.white70,
                                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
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

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;

    return Theme(
      data: ThemeData.dark(useMaterial3: true).copyWith(
        scaffoldBackgroundColor: Colors.black,
        canvasColor: Colors.black,
      ),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Container(
          color: Colors.black,
          child: GestureDetector(
            onTap: _onScreenTap,
            onLongPressStart: _onLongPressStart,
            onLongPressEnd: _onLongPressEnd,
            onDoubleTapDown: (details) => _onDoubleTapDown(details, screenSize.width),
            onHorizontalDragStart: _onHorizontalDragStart,
            onHorizontalDragUpdate: _onHorizontalDragUpdate,
            onHorizontalDragEnd: _onHorizontalDragEnd,
            onVerticalDragStart: (details) => _onVerticalDragStart(details, screenSize.width),
            onVerticalDragUpdate: (details) => _onVerticalDragUpdate(details, screenSize.height),
            onVerticalDragEnd: _onVerticalDragEnd,
            child: Stack(
              children: [
                // ── Video Stream Surface ─────────────────────────────────────────
                Center(
                  child: Container(
                    color: Colors.black,
                    child: SizedBox.expand(
                      child: InteractiveViewer(
                        transformationController: _transformationController,
                        clipBehavior: Clip.none,
                        minScale: 1.0,
                        maxScale: 5.0,
                        panEnabled: !_isLocked,
                        scaleEnabled: !_isLocked,
                        onInteractionUpdate: (details) {
                          if (!_isLocked) {
                            final currentScale = _transformationController.value.getMaxScaleOnAxis();
                            if ((currentScale - _zoomScale).abs() > 0.08) {
                              _zoomScale = currentScale;
                              if (_zoomScale > 1.08) {
                                _showToast("Zoom ${_zoomScale.toStringAsFixed(1)}x", Icons.zoom_in_rounded);
                              } else if ((_zoomScale - 1.0).abs() <= 0.05) {
                                _showToast("Original Size (1.0x)", Icons.zoom_out_rounded);
                              }
                            }
                          }
                        },
                        child: ValueListenableBuilder<VideoPlayerValue>(
                          valueListenable: widget.controller,
                          builder: (context, value, child) {
                            if (!value.isInitialized) {
                              return Container(
                                color: Colors.black,
                                alignment: Alignment.center,
                                child: const CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              );
                            }

                            final double width = value.size.width > 0
                                ? value.size.width
                                : (value.aspectRatio > 0 ? value.aspectRatio * 100 : 160);
                            final double height = value.size.height > 0
                                ? value.size.height
                                : 100;

                            return Container(
                              color: Colors.black,
                              child: SizedBox.expand(
                                child: FittedBox(
                                  fit: _videoFit,
                                  clipBehavior: Clip.none,
                                  child: SizedBox(
                                    width: width,
                                    height: height,
                                    child: Container(
                                      color: Colors.black,
                                      child: VideoPlayer(widget.controller),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),

                // ── 🚀 2X Fast Forward Glowing Badge (On Long Press) ─────────
                if (_isLongPressBoosting)
                  Positioned(
                    top: 40,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: Colors.white38, width: 1.2),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.white.withValues(alpha: 0.15),
                              blurRadius: 16,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(Icons.fast_forward_rounded, color: Colors.white, size: 20),
                            SizedBox(width: 6),
                            Text(
                              "2X SPEED BOOST ⏩",
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 13,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                // ── YouTube Style Left Double-Tap Ripple Overlay (-10s) ──────────
                if (_showDoubleTapLeft && !_isLocked)
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: screenSize.width * 0.45,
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
                                size: 44,
                                shadows: [Shadow(color: Colors.black54, blurRadius: 10)],
                              ),
                              SizedBox(height: 6),
                              Text(
                                "-10 Seconds",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5,
                                  shadows: [Shadow(color: Colors.black87, blurRadius: 8)],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                // ── YouTube Style Right Double-Tap Ripple Overlay (+10s) ─────────
                if (_showDoubleTapRight && !_isLocked)
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    width: screenSize.width * 0.45,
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
                                size: 44,
                                shadows: [Shadow(color: Colors.black54, blurRadius: 10)],
                              ),
                              SizedBox(height: 6),
                              Text(
                                "+10 Seconds",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5,
                                  shadows: [Shadow(color: Colors.black87, blurRadius: 8)],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                // ── Horizontal Drag Seeking Overlay HUD ──────────────────────────
                if (_showSwipeHUD && !_isLocked)
                  Center(
                    child: AnimatedOpacity(
                      opacity: _showSwipeHUD ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 180),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: Colors.white24, width: 1.0),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.5),
                              blurRadius: 12,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(_swipeHUDIcon, color: Colors.white, size: 26),
                                const SizedBox(width: 8),
                                Text(
                                  _swipeHUDText,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                            if (_swipeHUDSubtext.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                _swipeHUDSubtext,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),

                // ── Left Side Vertical Drag Brightness Overlay HUD ───────────────
                if (_showBrightnessHUD && !_isLocked)
                  Positioned(
                    left: 36,
                    top: screenSize.height * 0.22,
                    bottom: screenSize.height * 0.22,
                    child: Center(
                      child: AnimatedOpacity(
                        opacity: _showBrightnessHUD ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 180),
                        child: Container(
                          width: 54,
                          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(color: Colors.white24, width: 1.0),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.4),
                                blurRadius: 10,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Icon(
                                _brightness > 0.6
                                    ? Icons.brightness_7_rounded
                                    : (_brightness > 0.3
                                        ? Icons.brightness_6_rounded
                                        : Icons.brightness_4_rounded),
                                color: Colors.white,
                                size: 22,
                              ),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 12),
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
                                            color: Colors.white,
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
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                // ── Right Side Vertical Drag Volume Overlay HUD ──────────────────
                if (_showVolumeHUD && !_isLocked)
                  Positioned(
                    right: 36,
                    top: screenSize.height * 0.22,
                    bottom: screenSize.height * 0.22,
                    child: Center(
                      child: AnimatedOpacity(
                        opacity: _showVolumeHUD ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 180),
                        child: Container(
                          width: 54,
                          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(color: Colors.white24, width: 1.0),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.4),
                                blurRadius: 10,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Icon(
                                _volume == 0
                                    ? Icons.volume_off_rounded
                                    : (_volume < 0.5
                                        ? Icons.volume_down_rounded
                                        : Icons.volume_up_rounded),
                                color: Colors.white,
                                size: 22,
                              ),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 12),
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
                                            color: Colors.white,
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
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                // ── Lock / Unlock State Change Toast HUD ─────────────────────────
                if (_showToastHUD)
                  Center(
                    child: AnimatedOpacity(
                      opacity: _showToastHUD ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 150),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        decoration: BoxDecoration(
                          color: Colors.black87,
                          borderRadius: BorderRadius.circular(25),
                          border: Border.all(color: Colors.white30, width: 1.0),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.6),
                              blurRadius: 14,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(_toastHUDIcon, color: Colors.white, size: 22),
                            const SizedBox(width: 10),
                            Text(
                              _toastHUDText,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                // ── Floating Unlock Button (Visible when locked and screen tapped)
                if (_isLocked && _showLockOverlay)
                  Positioned(
                    left: 32,
                    bottom: 40,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: _toggleLock,
                        borderRadius: BorderRadius.circular(30),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(color: Colors.white60, width: 1.0),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.5),
                                blurRadius: 12,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: const [
                              Icon(Icons.lock_open_rounded, color: Colors.white, size: 20),
                              SizedBox(width: 8),
                              Text(
                                "UNLOCK",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                // ── Full Player Controls Overlay (Active when NOT locked & controls visible)
                if (_showControls && !_isLocked) ...[
                  Container(
                    color: Colors.black38,
                  ),
                  // Top Header Bar with Language, HD Quality, Speed, Lock, Aspect Ratio
                  Positioned(
                    top: 20,
                    left: 16,
                    right: 16,
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 24),
                          onPressed: () => Navigator.pop(context),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            widget.title.isNotEmpty ? widget.title : "Full Screen Player",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 8),

                        // 1. Audio Track / Language Selector Button
                        if (widget.audioTracks.isNotEmpty)
                          InkWell(
                            onTap: () => _showAudioTrackSelector(context),
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.white24),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.translate_rounded, color: Colors.white, size: 14),
                                  const SizedBox(width: 4),
                                  Text(
                                    _activeAudioTrack.length > 7
                                        ? "${_activeAudioTrack.substring(0, 6)}.."
                                        : _activeAudioTrack,
                                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ),
                          ),

                        // 2. HD Quality Selector Button
                        InkWell(
                          onTap: () => _showQualitySelector(context),
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.white24),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.hd_rounded, color: Colors.white, size: 15),
                                const SizedBox(width: 4),
                                Text(
                                  _activeQuality.contains("Auto")
                                      ? "Auto"
                                      : (_activeQuality.contains("1080")
                                          ? "1080p"
                                          : (_activeQuality.contains("720")
                                              ? "720p"
                                              : (_activeQuality.contains("480")
                                                  ? "480p"
                                                  : _activeQuality))),
                                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // 3. Playback Speed Selector Button
                        InkWell(
                          onTap: () => _showSpeedSelector(context),
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.white24),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.speed_rounded, color: Colors.white, size: 14),
                                const SizedBox(width: 4),
                                Text(
                                  "${_currentPlaybackSpeed}x",
                                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // 4. Lock Screen Button
                        IconButton(
                          icon: const Icon(Icons.lock_outline_rounded, color: Colors.white, size: 22),
                          tooltip: "Lock Screen",
                          onPressed: _toggleLock,
                        ),

                        // 5. Video Aspect Ratio Fit Button
                        GestureDetector(
                          onTap: _cycleFitMode,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.white24),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.aspect_ratio_rounded, color: Colors.white, size: 14),
                                const SizedBox(width: 4),
                                Text(
                                  _videoFit == BoxFit.contain
                                      ? "FIT"
                                      : _videoFit == BoxFit.fill
                                          ? "STRETCH"
                                          : "ZOOM",
                                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Play / Pause / Replay Center Controls
                  Align(
                    alignment: Alignment.center,
                    child: ValueListenableBuilder<VideoPlayerValue>(
                      valueListenable: widget.controller,
                      builder: (context, value, child) {
                        final isBuffering = value.isBuffering || !value.isInitialized;
                        final isPlaying = value.isPlaying;

                        return Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              padding: const EdgeInsets.all(12),
                              icon: const Icon(Icons.replay_10_rounded, color: Colors.white, size: 40),
                              onPressed: () {
                                if (!value.isInitialized) return;
                                final currentPos = value.position;
                                final target = currentPos - const Duration(seconds: 10);
                                widget.controller.seekTo(target < Duration.zero ? Duration.zero : target);
                              },
                            ),
                            const SizedBox(width: 64),
                            CircleAvatar(
                              radius: 28,
                              backgroundColor: Colors.white24,
                              child: isBuffering
                                  ? const SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                      ),
                                    )
                                  : IconButton(
                                      icon: Icon(
                                        isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                        color: Colors.white,
                                        size: 32,
                                      ),
                                      onPressed: _togglePlay,
                                    ),
                            ),
                            const SizedBox(width: 64),
                            IconButton(
                              padding: const EdgeInsets.all(12),
                              icon: const Icon(Icons.forward_10_rounded, color: Colors.white, size: 40),
                              onPressed: () {
                                if (!value.isInitialized) return;
                                final currentPos = value.position;
                                final duration = value.duration;
                                final target = currentPos + const Duration(seconds: 10);
                                final clamped = duration > Duration.zero
                                    ? (target >= duration
                                        ? (duration > const Duration(seconds: 1)
                                            ? duration - const Duration(milliseconds: 300)
                                            : duration)
                                        : target)
                                    : target;
                                widget.controller.seekTo(clamped);
                              },
                            ),
                          ],
                        );
                      },
                    ),
                  ),

                  // Zoom Scale Indicator Badge
                  Positioned(
                    bottom: 76,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          "Pinch Zoom: ${(_zoomScale * 100).toInt()}% • Hold screen for 2X Speed",
                          style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),

                  // Floating Time Badge while Scrubbing / Holding Slider
                  if (_isScrubbing)
                    Positioned(
                      bottom: 74,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.black87,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.white38, width: 1.0),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.5),
                                blurRadius: 12,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: Text(
                            "${_formatDuration(_scrubTargetDuration)} / ${_formatDuration(widget.controller.value.duration)}",
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ),
                    ),

                  // Interactive Timeline Seek Bar
                  Positioned(
                    bottom: 16,
                    left: 20,
                    right: 20,
                    child: Row(
                      children: [
                        ValueListenableBuilder<VideoPlayerValue>(
                          valueListenable: widget.controller,
                          builder: (context, value, child) {
                            final position = _isScrubbing ? _scrubTargetDuration : value.position;
                            final duration = value.duration;

                            return Text(
                              "${_formatDuration(position)} / ${_formatDuration(duration)}",
                              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                            );
                          },
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ValueListenableBuilder<VideoPlayerValue>(
                            valueListenable: widget.controller,
                            builder: (context, value, child) {
                              final duration = value.duration.inMilliseconds.toDouble();
                              final position = value.position.inMilliseconds.toDouble();
                              final maxVal = duration > 0 ? duration : 1.0;
                              final currentVal = _isScrubbing
                                  ? _scrubValue.clamp(0.0, maxVal)
                                  : position.clamp(0.0, maxVal);

                              return SliderTheme(
                                data: SliderThemeData(
                                  trackHeight: 3.5,
                                  activeTrackColor: Colors.white,
                                  inactiveTrackColor: Colors.white24,
                                  thumbColor: Colors.white,
                                  overlayColor: Colors.white.withValues(alpha: 0.2),
                                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6.0),
                                  overlayShape: const RoundSliderOverlayShape(overlayRadius: 14.0),
                                ),
                                child: Slider(
                                  value: currentVal,
                                  min: 0.0,
                                  max: maxVal,
                                  onChangeStart: (val) {
                                    setState(() {
                                      _isScrubbing = true;
                                      _scrubValue = val;
                                      _scrubTargetDuration = Duration(milliseconds: val.toInt());
                                    });
                                  },
                                  onChanged: (val) {
                                    setState(() {
                                      _scrubValue = val;
                                      _scrubTargetDuration = Duration(milliseconds: val.toInt());
                                    });
                                  },
                                  onChangeEnd: (val) {
                                    widget.controller.seekTo(Duration(milliseconds: val.toInt()));
                                    setState(() {
                                      _isScrubbing = false;
                                    });
                                  },
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(Icons.fullscreen_exit_rounded, color: Colors.white, size: 24),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
