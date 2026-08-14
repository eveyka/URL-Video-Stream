import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../providers/album_provider.dart';
import '../../../providers/link_provider.dart';
import '../../../services/playback_settings_service.dart';
import '../../../utils/constants.dart';

class PlaybackSettingsScreen extends StatefulWidget {
  const PlaybackSettingsScreen({super.key});

  @override
  State<PlaybackSettingsScreen> createState() => _PlaybackSettingsScreenState();
}

class _PlaybackSettingsScreenState extends State<PlaybackSettingsScreen> {
  bool _backgroundPlay = false;
  bool _showMiniPlayer = false;
  bool _autoScrapeMp4 = true;
  bool _hardwareAccel = true;
  bool _smooth4kMode = true;
  bool _autoPlayNext = true;
  bool _muteOnStart = false;
  String _selectedQuality = "Ultra HD (2160p 4K / Max Quality)";
  String _bufferSize = "Maximum Data Buffer (30.0 sec - Max Speed)";
  String _selectedAudioLanguage = "Default / Auto";

  // Privacy & Auto-Save settings state
  bool _autoSavePlayedLinks = false;
  bool _autoSavePrivacyIsPublic = false;
  bool _defaultLinkIsPublic = false;
  bool _filterPublicFeed18Plus = true;
  bool _hideAllApp18Plus = true;

  final List<String> _qualityOptions = [
    "Ultra HD (2160p 4K / Max Quality)",
    "High (1080p Full HD - High Bandwidth)",
    "Auto (720p/1080p)",
    "Medium (720p)",
    "Data Saver (480p)",
  ];

  final List<String> _bufferOptions = [
    "Maximum Data Buffer (30.0 sec - Max Speed)",
    "Ultra Buffer (10.0 sec - Stutter-Free)",
    "High (5.0 sec - Smooth Streaming)",
    "Medium (3.0 sec - Standard)",
    "Low (1.5 sec - Faster start)",
  ];

  final List<String> _audioLanguageOptions = [
    "Default / Auto",
    "Hindi 🇮🇳",
    "English 🇬🇧",
    "Tamil 🇮🇳",
    "Telugu 🇮🇳",
    "Bengali 🇮🇳",
    "Malayalam 🇮🇳",
    "Kannada 🇮🇳",
    "Marathi 🇮🇳",
    "Gujarati 🇮🇳",
    "Spanish 🇪🇸",
    "French 🇫🇷",
    "German 🇩🇪",
    "Japanese 🇯🇵",
    "Korean 🇰🇷",
  ];

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    await PlaybackSettingsService.loadSettings();
    if (!mounted) return;
    setState(() {
      _backgroundPlay = PlaybackSettingsService.backgroundPlay;
      _showMiniPlayer = PlaybackSettingsService.showMiniPlayer;
      _autoScrapeMp4 = PlaybackSettingsService.autoScrapeMp4;
      _hardwareAccel = PlaybackSettingsService.hardwareAccel;
      _smooth4kMode = PlaybackSettingsService.smooth4kMode;
      _autoPlayNext = PlaybackSettingsService.autoPlayNext;
      _muteOnStart = PlaybackSettingsService.muteOnStart;
      _selectedQuality = PlaybackSettingsService.quality;
      _bufferSize = PlaybackSettingsService.bufferSize;
      _selectedAudioLanguage = PlaybackSettingsService.defaultAudioLanguage;
      _autoSavePlayedLinks = PlaybackSettingsService.autoSavePlayedLinks;
      _autoSavePrivacyIsPublic = PlaybackSettingsService.autoSavePrivacyIsPublic;
      _defaultLinkIsPublic = PlaybackSettingsService.defaultLinkIsPublic;
      _filterPublicFeed18Plus = PlaybackSettingsService.filterPublicFeed18Plus;
      _hideAllApp18Plus = PlaybackSettingsService.hideAllApp18Plus;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text("Playback & Engine Settings"),
        backgroundColor: AppColors.surface,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Background Play & Mini-Player ─────────────────────────
            const Text(
              "BACKGROUND PLAYBACK & MINI PLAYER",
              style: TextStyle(
                color: AppColors.primaryAccent,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 10),

            Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppConstants.borderRadius),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Column(
                children: [
                  SwitchListTile(
                    activeTrackColor: AppColors.primaryLight,
                    value: _backgroundPlay,
                    onChanged: (val) async {
                      setState(() => _backgroundPlay = val);
                      await PlaybackSettingsService.setBackgroundPlay(val);
                    },
                    title: const Text("Background Playback", style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold)),
                    subtitle: const Text(
                      "Keep playing stream audio/video when app is minimized or navigating",
                      style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                  ),
                  const Divider(color: AppColors.glassBorder, height: 1),
                  SwitchListTile(
                    activeTrackColor: AppColors.secondary,
                    value: _showMiniPlayer,
                    onChanged: (val) async {
                      setState(() => _showMiniPlayer = val);
                      await PlaybackSettingsService.setShowMiniPlayer(val);
                    },
                    title: const Text("Floating Mini-Player Overlay", style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold)),
                    subtitle: Text(
                      _showMiniPlayer
                          ? (_backgroundPlay
                              ? "Show floating mini-player overlay on screen even when app is minimized"
                              : "Show floating mini-player overlay inside app only (hidden on minimize)")
                          : "Mini-player HIDDEN: Media controls will appear in System Notification Shade",
                      style: TextStyle(
                        color: _showMiniPlayer ? AppColors.textMuted : AppColors.secondary,
                        fontSize: 12,
                        fontWeight: _showMiniPlayer ? FontWeight.normal : FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 10),

            // Notification Controls Help Info Banner
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Row(
                children: [
                  Icon(
                    _showMiniPlayer ? Icons.picture_in_picture_alt_rounded : Icons.notifications_active_rounded,
                    color: _showMiniPlayer ? AppColors.primaryLight : AppColors.secondary,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _showMiniPlayer
                          ? (_backgroundPlay
                              ? "Floating Mini-Player is enabled on screen & stays visible when app is minimized."
                              : "Floating Mini-Player is active inside app (e.g. back button). Will hide when app is minimized.")
                          : "Mini-Player is HIDDEN. Active video controls (Play, Pause, Stop) will show in your System Notification Bar when minimized.",
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ── Extraction Preferences ──────────────────────────────────
            const Text(
              "EXTRACTION ENGINE PREFERENCES",
              style: TextStyle(
                color: AppColors.primaryAccent,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 10),

            Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppConstants.borderRadius),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Column(
                children: [
                  SwitchListTile(
                    activeTrackColor: AppColors.primaryLight,
                    value: _autoScrapeMp4,
                    onChanged: (val) async {
                      setState(() => _autoScrapeMp4 = val);
                      await PlaybackSettingsService.setAutoScrapeMp4(val);
                    },
                    title: const Text("Auto-Scrape Direct MP4 Links", style: TextStyle(color: AppColors.textPrimary)),
                    subtitle: const Text(
                      "Automatically parse HTML video tags when adding a web URL",
                      style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),
            const Text(
              "VIDEO PLAYER PREFERENCES",
              style: TextStyle(
                color: AppColors.primaryAccent,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 10),

            Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppConstants.borderRadius),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Column(
                children: [
                  SwitchListTile(
                    activeTrackColor: AppColors.secondary,
                    value: _hardwareAccel,
                    onChanged: (val) async {
                      setState(() => _hardwareAccel = val);
                      await PlaybackSettingsService.setHardwareAccel(val);
                    },
                    title: const Text("Hardware Decoding Acceleration", style: TextStyle(color: AppColors.textPrimary)),
                    subtitle: const Text(
                      "Uses GPU hardware decoders for smooth 60fps video playback",
                      style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                  ),
                  const Divider(color: AppColors.glassBorder, height: 1),
                  SwitchListTile(
                    activeTrackColor: Colors.amber,
                    value: _smooth4kMode,
                    onChanged: (val) async {
                      setState(() => _smooth4kMode = val);
                      await PlaybackSettingsService.setSmooth4kMode(val);
                    },
                    title: const Text("4K (2160p) Smooth Optimization", style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold)),
                    subtitle: const Text(
                      "Detects 4K GPU frame rendering lag & auto-tunes playback to 1080p 60fps Smooth HD",
                      style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                  ),
                  const Divider(color: AppColors.glassBorder, height: 1),
                  SwitchListTile(
                    activeTrackColor: AppColors.primaryLight,
                    value: _autoPlayNext,
                    onChanged: (val) async {
                      setState(() => _autoPlayNext = val);
                      await PlaybackSettingsService.setAutoPlayNext(val);
                    },
                    title: const Text("Auto-Play Videos", style: TextStyle(color: AppColors.textPrimary)),
                    subtitle: const Text(
                      "Start playing automatically when opening video player",
                      style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                  ),
                  const Divider(color: AppColors.glassBorder, height: 1),
                  SwitchListTile(
                    activeTrackColor: AppColors.primaryLight,
                    value: _muteOnStart,
                    onChanged: (val) async {
                      setState(() => _muteOnStart = val);
                      await PlaybackSettingsService.setMuteOnStart(val);
                    },
                    title: const Text("Start Muted", style: TextStyle(color: AppColors.textPrimary)),
                    subtitle: const Text(
                      "Mute video audio by default when starting playback",
                      style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),
            const Text(
              "STREAM QUALITY & LIVE TV BUFFER",
              style: TextStyle(
                color: AppColors.primaryAccent,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 10),

            Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppConstants.borderRadius),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.high_quality_rounded, color: AppColors.secondary),
                    title: const Text("Default Playback Resolution", style: TextStyle(color: AppColors.textPrimary)),
                    subtitle: Text(_selectedQuality, style: const TextStyle(color: AppColors.primaryLight, fontSize: 13)),
                    trailing: const Icon(Icons.arrow_drop_down_rounded, color: AppColors.textSecondary),
                    onTap: () {
                      showModalBottomSheet(
                        context: context,
                        backgroundColor: AppColors.surface,
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                        ),
                        builder: (ctx) => SafeArea(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: _qualityOptions
                                .map(
                                  (q) => ListTile(
                                    title: Text(q, style: const TextStyle(color: AppColors.textPrimary)),
                                    trailing: _selectedQuality == q
                                        ? const Icon(Icons.check_circle_rounded, color: AppColors.success)
                                        : null,
                                    onTap: () async {
                                      setState(() => _selectedQuality = q);
                                      await PlaybackSettingsService.setQuality(q);
                                      if (ctx.mounted) Navigator.pop(ctx);
                                    },
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                      );
                    },
                  ),
                  const Divider(color: AppColors.glassBorder, height: 1),
                  ListTile(
                    leading: const Icon(Icons.live_tv_rounded, color: AppColors.warningYellow),
                    title: const Text("Live TV Pre-Buffer Duration", style: TextStyle(color: AppColors.textPrimary)),
                    subtitle: Text(_bufferSize, style: const TextStyle(color: AppColors.warningYellow, fontSize: 13)),
                    trailing: const Icon(Icons.arrow_drop_down_rounded, color: AppColors.textSecondary),
                    onTap: () {
                      showModalBottomSheet(
                        context: context,
                        backgroundColor: AppColors.surface,
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                        ),
                        builder: (ctx) => SafeArea(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: _bufferOptions
                                .map(
                                  (b) => ListTile(
                                    title: Text(b, style: const TextStyle(color: AppColors.textPrimary)),
                                    trailing: _bufferSize == b
                                        ? const Icon(Icons.check_circle_rounded, color: AppColors.success)
                                        : null,
                                    onTap: () async {
                                      setState(() => _bufferSize = b);
                                      await PlaybackSettingsService.setBufferSize(b);
                                      if (ctx.mounted) Navigator.pop(ctx);
                                    },
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                      );
                    },
                  ),
                  const Divider(color: AppColors.glassBorder, height: 1),
                  ListTile(
                    leading: const Icon(Icons.record_voice_over_rounded, color: AppColors.primaryAccent),
                    title: const Text("Default Audio Language", style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold)),
                    subtitle: Text(
                      _selectedAudioLanguage == "Default / Auto"
                          ? "Default / Auto (Play original track)"
                          : "Auto-play in $_selectedAudioLanguage when available",
                      style: TextStyle(
                        color: _selectedAudioLanguage == "Default / Auto"
                            ? AppColors.textMuted
                            : AppColors.primaryAccent,
                        fontSize: 12.5,
                        fontWeight: _selectedAudioLanguage == "Default / Auto" ? FontWeight.normal : FontWeight.w600,
                      ),
                    ),
                    trailing: const Icon(Icons.arrow_drop_down_rounded, color: AppColors.textSecondary),
                    onTap: () {
                      showModalBottomSheet(
                        context: context,
                        backgroundColor: AppColors.surface,
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                        ),
                        builder: (ctx) => SafeArea(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.all(16.0),
                                child: Text(
                                  "Select Preferred Audio Language",
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const Divider(color: AppColors.glassBorder, height: 1),
                              Expanded(
                                child: ListView(
                                  shrinkWrap: true,
                                  children: _audioLanguageOptions
                                      .map(
                                        (lang) => ListTile(
                                          leading: const Icon(Icons.translate_rounded, color: AppColors.primaryLight, size: 20),
                                          title: Text(lang, style: const TextStyle(color: AppColors.textPrimary)),
                                          subtitle: Text(
                                            lang == "Default / Auto"
                                                ? "Use original video audio track"
                                                : "Direct auto-play when video supports $lang",
                                            style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5),
                                          ),
                                          trailing: _selectedAudioLanguage == lang
                                              ? const Icon(Icons.check_circle_rounded, color: AppColors.primary)
                                              : null,
                                          onTap: () async {
                                            setState(() => _selectedAudioLanguage = lang);
                                            await PlaybackSettingsService.setDefaultAudioLanguage(lang);
                                            if (ctx.mounted) Navigator.pop(ctx);
                                          },
                                        ),
                                      )
                                      .toList(),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),
            const Text(
              "PLAY BY URL & LINK PRIVACY PREFERENCES",
              style: TextStyle(
                color: AppColors.primaryAccent,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 10),

            Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppConstants.borderRadius),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Column(
                children: [
                  // 1. Auto-Save Played Links Switch
                  SwitchListTile(
                    activeTrackColor: AppColors.primaryLight,
                    value: _autoSavePlayedLinks,
                    onChanged: (val) async {
                      setState(() => _autoSavePlayedLinks = val);
                      await PlaybackSettingsService.setAutoSavePlayedLinks(val);
                    },
                    title: const Text(
                      "Auto-Save 'Play by URL' History",
                      style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
                    ),
                    subtitle: const Text(
                      "Automatically save played video links to your library when streaming via 'Play by URL'",
                      style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                  ),

                  // 2. Auto-Save Privacy Mode (Visible ONLY when Auto-Save is ON!)
                  if (_autoSavePlayedLinks) ...[
                    const Divider(color: AppColors.glassBorder, height: 1),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                _autoSavePrivacyIsPublic ? Icons.public_rounded : Icons.lock_outline_rounded,
                                color: _autoSavePrivacyIsPublic ? AppColors.primaryLight : AppColors.warningYellow,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              const Text(
                                "Auto-Save Privacy Mode",
                                style: TextStyle(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _autoSavePrivacyIsPublic
                                ? "🌐 Public: Auto-saved played links will be visible in Public Community Stream"
                                : "🔒 Private: Auto-saved played links will be saved Privately (Only visible to you)",
                            style: TextStyle(
                              color: _autoSavePrivacyIsPublic ? AppColors.primaryLight : AppColors.warningYellow,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  onTap: () async {
                                    setState(() => _autoSavePrivacyIsPublic = false);
                                    await PlaybackSettingsService.setAutoSavePrivacyIsPublic(false);
                                  },
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 10),
                                    decoration: BoxDecoration(
                                      color: !_autoSavePrivacyIsPublic
                                          ? AppColors.warningYellow.withValues(alpha: 0.2)
                                          : AppColors.background,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: !_autoSavePrivacyIsPublic
                                            ? AppColors.warningYellow
                                            : AppColors.glassBorder,
                                      ),
                                    ),
                                    child: const Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.lock_rounded, color: AppColors.warningYellow, size: 16),
                                        SizedBox(width: 6),
                                        Text(
                                          "Private (Only Me)",
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: InkWell(
                                  onTap: () async {
                                    setState(() => _autoSavePrivacyIsPublic = true);
                                    await PlaybackSettingsService.setAutoSavePrivacyIsPublic(true);
                                  },
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 10),
                                    decoration: BoxDecoration(
                                      color: _autoSavePrivacyIsPublic
                                          ? AppColors.primary.withValues(alpha: 0.2)
                                          : AppColors.background,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: _autoSavePrivacyIsPublic
                                            ? AppColors.primaryLight
                                            : AppColors.glassBorder,
                                      ),
                                    ),
                                    child: const Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.public_rounded, color: AppColors.primaryLight, size: 16),
                                        SizedBox(width: 6),
                                        Text(
                                          "Public (Stream)",
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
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
                        ],
                      ),
                    ),
                  ],

                  const Divider(color: AppColors.glassBorder, height: 1),

                  // 3. Default Privacy Mode for New Links Anywhere in App
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              _defaultLinkIsPublic ? Icons.public_rounded : Icons.lock_outline_rounded,
                              color: _defaultLinkIsPublic ? AppColors.primaryLight : AppColors.warningYellow,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              "Default Privacy for New Links",
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _defaultLinkIsPublic
                              ? "🌐 Default Public: New links default to Public when saving"
                              : "🔒 Default Private: New links default to Private (Only Me) when saving",
                          style: TextStyle(
                            color: _defaultLinkIsPublic ? AppColors.primaryLight : AppColors.warningYellow,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: () async {
                                  setState(() => _defaultLinkIsPublic = false);
                                  await PlaybackSettingsService.setDefaultLinkIsPublic(false);
                                },
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  decoration: BoxDecoration(
                                    color: !_defaultLinkIsPublic
                                        ? AppColors.warningYellow.withValues(alpha: 0.2)
                                        : AppColors.background,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: !_defaultLinkIsPublic
                                          ? AppColors.warningYellow
                                          : AppColors.glassBorder,
                                    ),
                                  ),
                                  child: const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.lock_rounded, color: AppColors.warningYellow, size: 16),
                                      SizedBox(width: 6),
                                      Text(
                                        "Default Private",
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: InkWell(
                                onTap: () async {
                                  setState(() => _defaultLinkIsPublic = true);
                                  await PlaybackSettingsService.setDefaultLinkIsPublic(true);
                                },
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  decoration: BoxDecoration(
                                    color: _defaultLinkIsPublic
                                        ? AppColors.primary.withValues(alpha: 0.2)
                                        : AppColors.background,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: _defaultLinkIsPublic
                                          ? AppColors.primaryLight
                                          : AppColors.glassBorder,
                                    ),
                                  ),
                                  child: const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.public_rounded, color: AppColors.primaryLight, size: 16),
                                      SizedBox(width: 6),
                                      Text(
                                        "Default Public",
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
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
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ── 18+ Adult Content Filter ────────────────────────────────
            const Text(
              "18+ ADULT CONTENT SAFETY",
              style: TextStyle(
                color: AppColors.primaryAccent,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Column(
                children: [
                  // Option 1: Hide from Public Feed
                  SwitchListTile(
                    value: _filterPublicFeed18Plus,
                    onChanged: (val) async {
                      setState(() => _filterPublicFeed18Plus = val);
                      await PlaybackSettingsService.setFilterPublicFeed18Plus(val);
                      if (context.mounted) {
                        context.read<LinkProvider>().notifyFeedUpdate();
                        context.read<AlbumProvider>().notifyFeedUpdate();
                      }
                    },
                    activeThumbColor: AppColors.primaryLight,
                    title: const Row(
                      children: [
                        Icon(Icons.public_off_rounded, color: AppColors.primaryLight, size: 20),
                        SizedBox(width: 8),
                        Text(
                          "Hide from Public Feed",
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                    subtitle: const Text(
                      "🌐 Hide 18+ links & adult albums from the Public Feed.",
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11,
                        height: 1.3,
                      ),
                    ),
                  ),
                  const Divider(height: 1, color: AppColors.glassBorder),
                  // Option 2: Hide Everywhere App-Wide
                  SwitchListTile(
                    value: _hideAllApp18Plus,
                    onChanged: (val) async {
                      setState(() => _hideAllApp18Plus = val);
                      await PlaybackSettingsService.setHideAllApp18Plus(val);
                      if (context.mounted) {
                        context.read<LinkProvider>().notifyFeedUpdate();
                        context.read<AlbumProvider>().notifyFeedUpdate();
                      }
                    },
                    activeThumbColor: AppColors.danger,
                    title: const Row(
                      children: [
                        Icon(Icons.block_rounded, color: AppColors.danger, size: 20),
                        SizedBox(width: 8),
                        Text(
                          "Hide from Everywhere",
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                    subtitle: const Text(
                      "🚫 Hide adult content completely across Saved Links, History & Feed.",
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11,
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
