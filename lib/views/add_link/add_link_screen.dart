import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../models/album_model.dart';
import '../../models/link_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/link_provider.dart';
import '../../providers/album_provider.dart';
import '../../services/duplicate_detector_service.dart';
import '../../services/r2_storage_service.dart';
import '../../services/url_extractor_service.dart';
import '../../services/playback_settings_service.dart';
import '../../utils/constants.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/create_album_dialog.dart';
import '../../widgets/bulk_extract_dialog.dart';
import '../../widgets/duplicate_video_dialog.dart';
import '../../widgets/edit_link_dialog.dart';
import '../../widgets/in_app_notification.dart';
import '../player/video_player_screen.dart';

class AddLinkScreen extends StatefulWidget {
  const AddLinkScreen({super.key});

  @override
  State<AddLinkScreen> createState() => _AddLinkScreenState();
}

class _AddLinkScreenState extends State<AddLinkScreen> {
  final _formKey = GlobalKey<FormState>();
  final _urlController = TextEditingController();
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _thumbnailController = TextEditingController();
  final _albumSearchController = TextEditingController();

  static const List<String> _alphabets = [
    'All', 'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L', 'M',
    'N', 'O', 'P', 'Q', 'R', 'S', 'T', 'U', 'V', 'W', 'X', 'Y', 'Z', '#'
  ];
  String _selectedAlbumAlphabet = 'All';

  String _selectedCategory = "Movies";
  final _categoryController = TextEditingController();
  String? _selectedAlbumId;
  String? _selectedAlbumName;
  bool _isPublic = PlaybackSettingsService.defaultLinkIsPublic;
  bool _isSaving = false;
  bool _isExtracting = false;
  bool _isUploadingThumbnail = false;
  String? _extractedMp4Url;
  String? _extractedThumbnail;
  String? _extractedTitle;
  String? _extractedDuration;
  String? _extractedUploadDate;
  String? _extractMessage;
  bool _extractSuccess = false;
  LinkModel? _existingSavedLink;
  bool _isPortrait = false;
  bool _isPortraitManuallyChanged = false;

  @override
  void initState() {
    super.initState();
    _isPublic = PlaybackSettingsService.defaultLinkIsPublic;
    _loadSettings();
    _thumbnailController.addListener(_handleThumbnailUrlChange);
    _urlController.addListener(_handleUrlChange);
  }

  Future<void> _loadSettings() async {
    await PlaybackSettingsService.loadSettings();
    if (!mounted) return;
    setState(() {
      _isPublic = PlaybackSettingsService.defaultLinkIsPublic;
    });
  }

  void _handleUrlChange() async {
    final text = _urlController.text.trim();
    if (text.isEmpty) {
      if (_existingSavedLink != null) {
        setState(() {
          _existingSavedLink = null;
        });
      }
      return;
    }

    final match = await DuplicateDetectorService.detectDuplicate(
      context,
      text,
      checkRemoteFirestore: false,
    );
    final existing = match?.link;
    if (mounted && existing != _existingSavedLink) {
      setState(() {
        _existingSavedLink = existing;
        if (existing != null) {
          _extractMessage = "Already saved: ${match?.locationDisplay}";
          _extractSuccess = true;
        }
      });
    }
  }

  void _handleThumbnailUrlChange() {
    final text = _thumbnailController.text.trim();
    if (text.isEmpty) return;
    final ytThumb = UrlExtractorService.getYouTubeThumbnail(text);
    if (ytThumb.isNotEmpty && text != ytThumb) {
      _thumbnailController.value = TextEditingValue(
        text: ytThumb,
        selection: TextSelection.collapsed(offset: ytThumb.length),
      );
    }
  }

  @override
  void dispose() {
    _thumbnailController.removeListener(_handleThumbnailUrlChange);
    _urlController.removeListener(_handleUrlChange);
    _urlController.dispose();
    _titleController.dispose();
    _descController.dispose();
    _thumbnailController.dispose();
    _categoryController.dispose();
    _albumSearchController.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadThumbnail() async {
    final picker = ImagePicker();
    final XFile? file = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 80,
    );
    if (file == null) return;

    setState(() => _isUploadingThumbnail = true);

    try {
      final bytes = await file.readAsBytes();
      final url = await R2StorageService.uploadImage(
        bytes: bytes,
        fileName: file.name,
        folder: 'video_thumbnails',
      );

      if (url != null && mounted) {
        _thumbnailController.text = url;
        InAppNotification.show(
          context,
          title: "Thumbnail Uploaded",
          message: "Video cover compressed & uploaded to Cloudflare R2!",
          type: NotificationType.success,
        );
      } else if (mounted) {
        InAppNotification.show(
          context,
          title: "Storage Notice",
          message: "R2 storage not configured. Paste Image URL directly.",
          type: NotificationType.warning,
        );
      }
    } catch (e) {
      debugPrint("Upload thumbnail error: $e");
    } finally {
      if (mounted) setState(() => _isUploadingThumbnail = false);
    }
  }

  // Auto-detect category based on URL and Title content
  String _detectCategory(String url, String title) {
    return UrlExtractorService.detectCategory(url, title);
  }

  // Paste from clipboard and immediately auto-extract
  void _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data != null && data.text != null && data.text!.trim().isNotEmpty) {
      final pastedText = data.text!.trim();
      _urlController.text = pastedText;
      if (mounted) {
        InAppNotification.show(
          context,
          title: "Link Pasted",
          message: "Auto-extracting video stream & category...",
          type: NotificationType.info,
        );
      }
      _extractMp4Url();
    } else {
      if (mounted) {
        InAppNotification.show(
          context,
          title: "Clipboard Empty",
          message: "Clipboard is empty or contains non-text content",
          type: NotificationType.warning,
        );
      }
    }
  }

  Future<void> _extractMp4Url() async {
    final url = _urlController.text.trim();
    if (url.isEmpty) {
      InAppNotification.show(
        context,
        title: "URL Required",
        message: "Please enter or paste a valid URL first",
        type: NotificationType.error,
      );
      return;
    }

    // 🔍 Deep Duplicate Video Analysis & Instant Pop-up Check
    final duplicateMatch = await DuplicateDetectorService.detectDuplicate(
      context,
      url,
      mp4Url: _extractedMp4Url,
    );

    if (duplicateMatch != null) {
      _existingSavedLink = duplicateMatch.link;
      if (mounted) {
        final proceed = await DuplicateVideoDialog.show(
          context,
          match: duplicateMatch,
          inputUrl: url,
        );
        if (!proceed) {
          setState(() {
            _isExtracting = false;
            _extractMessage = "Already saved: ${duplicateMatch.locationDisplay}";
          });
          return;
        }
      }
    }

    final isAlreadySaved = duplicateMatch != null;

    setState(() {
      _isExtracting = true;
      _extractMessage = isAlreadySaved
          ? "Already saved in your library!"
          : "Extracting video stream, title & category...";
    });

    // 🚀 Check if multiple URLs are present in text for Bulk Extraction
    final parsedUrls = UrlExtractorService.extractAllUrlsFromText(url);
    if (parsedUrls.length > 1) {
      setState(() => _isExtracting = false);
      final bulkResult = UrlExtractorService.createBulkResultFromUrls(parsedUrls);
      AlbumModel? targetAlbum;
      if (!mounted) return;
      if (_selectedAlbumId != null && _selectedAlbumId!.isNotEmpty) {
        targetAlbum = context.read<AlbumProvider>().getAlbumById(_selectedAlbumId!);
      }
      await BulkExtractDialog.show(
        context,
        result: bulkResult,
        originalUrl: parsedUrls.first,
        targetAlbum: targetAlbum,
      );
      return;
    }

    // Check if URL is a VidCloud lecture page
    if (UrlExtractorService.isVidCloudStyle(url)) {
      final bulkResult = await UrlExtractorService.extractVidCloudLectures(url);
      if (bulkResult.success && mounted) {
        setState(() => _isExtracting = false);
        AlbumModel? targetAlbum;
        if (_selectedAlbumId != null && _selectedAlbumId!.isNotEmpty) {
          targetAlbum = context.read<AlbumProvider>().getAlbumById(_selectedAlbumId!);
        }
        await BulkExtractDialog.show(
          context,
          result: bulkResult,
          originalUrl: url,
          targetAlbum: targetAlbum,
        );
        return;
      }
    }

    // Check if URL is a MKVFun/DooPlay multi-episode page
    if (UrlExtractorService.isMkvFunStyle(url)) {
      final bulkResult = await UrlExtractorService.extractMkvFunEpisodes(url);
      if (bulkResult.success && bulkResult.items.isNotEmpty && mounted) {
        setState(() => _isExtracting = false);
        AlbumModel? targetAlbum;
        if (_selectedAlbumId != null && _selectedAlbumId!.isNotEmpty) {
          targetAlbum = context.read<AlbumProvider>().getAlbumById(_selectedAlbumId!);
        }
        await BulkExtractDialog.show(
          context,
          result: bulkResult,
          originalUrl: url,
          targetAlbum: targetAlbum,
        );
        return;
      }
    }

    // Check if URL is an Album or User Profile URL for Bulk Extraction
    if (url.contains('/album/') ||
        url.contains('/user/') ||
        url.contains('/gallery/') ||
        url.contains('hotpic')) {
      final bulkResult = await UrlExtractorService.extractBulkAlbum(url);
      if (bulkResult.success && bulkResult.items.isNotEmpty && mounted) {
        setState(() => _isExtracting = false);
        AlbumModel? targetAlbum;
        if (_selectedAlbumId != null && _selectedAlbumId!.isNotEmpty) {
          targetAlbum = context.read<AlbumProvider>().getAlbumById(_selectedAlbumId!);
        }
        await BulkExtractDialog.show(
          context,
          result: bulkResult,
          originalUrl: url,
          targetAlbum: targetAlbum,
        );
        return;
      }
    }

    final result = await UrlExtractorService.extractMediaUrl(url);

    if (!mounted) return;

    final titleExtracted = result.title ?? '';
    // Use page-extracted category if available, else fall back to keyword detection
    String autoCat = (result.category != null && result.category!.trim().isNotEmpty)
        ? result.category!.trim()
        : _detectCategory(url, titleExtracted);

    final validPresets = AppConstants.categories.where((c) => c != "All").toList();
    if (!validPresets.contains(autoCat)) {
      autoCat = validPresets.firstWhere(
        (p) => p.toLowerCase() == autoCat.toLowerCase(),
        orElse: () => _detectCategory(url, titleExtracted),
      );
    }

    final lowerUrl = url.toLowerCase();
    final lowerCat = autoCat.toLowerCase();
    final bool isVerticalAuto = lowerUrl.contains('/shorts/') ||
        lowerUrl.contains('/reel/') ||
        lowerUrl.contains('tiktok') ||
        lowerUrl.contains('instagr.am') ||
        lowerUrl.contains('pinterest') ||
        lowerUrl.contains('pin.it') ||
        lowerCat.contains('shorts') ||
        lowerCat.contains('reels') ||
        lowerCat.contains('tiktok');

    setState(() {
      _isExtracting = false;
      _selectedCategory = autoCat;
      _categoryController.text = autoCat;
      if (!_isPortraitManuallyChanged) {
        _isPortrait = isVerticalAuto;
      }
      _extractSuccess = result.extractedMp4Url != null;
      _extractMessage = isAlreadySaved
          ? "Already saved in your library!"
          : (result.extractedMp4Url != null
              ? "MP4 stream extracted! Category set to '$autoCat'."
              : "Title & Thumbnail extracted. Category set to '$autoCat'.");

      _extractedMp4Url = (result.extractedMp4Url != null &&
              UrlExtractorService.shouldSaveExtractedUrl(result.extractedMp4Url!))
          ? result.extractedMp4Url
          : null;

      if (titleExtracted.isNotEmpty) {
        _titleController.text = titleExtracted;
        _extractedTitle = titleExtracted;
      }
      if (result.thumbnailUrl != null && result.thumbnailUrl!.isNotEmpty) {
        _extractedThumbnail = result.thumbnailUrl;
      }
      if (result.duration != null && result.duration!.isNotEmpty) {
        _extractedDuration = result.duration;
      }
      if (result.videoUploadDate != null && result.videoUploadDate!.isNotEmpty) {
        _extractedUploadDate = result.videoUploadDate;
      }
    });
  }

  void _saveLink({bool forceSave = false}) async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final rawUrl = _urlController.text.trim();
      final parsedUrls = UrlExtractorService.extractAllUrlsFromText(rawUrl);
      if (parsedUrls.length > 1) {
        setState(() => _isSaving = false);
        final bulkResult = UrlExtractorService.createBulkResultFromUrls(parsedUrls);
        AlbumModel? targetAlbum;
        if (_selectedAlbumId != null && _selectedAlbumId!.isNotEmpty) {
          targetAlbum = context.read<AlbumProvider>().getAlbumById(_selectedAlbumId!);
        }
        await BulkExtractDialog.show(
          context,
          result: bulkResult,
          originalUrl: parsedUrls.first,
          targetAlbum: targetAlbum,
        );
        return;
      }

      final linkProvider = context.read<LinkProvider>();

      if (!forceSave) {
        final duplicateMatch = await DuplicateDetectorService.detectDuplicate(
          context,
          rawUrl,
          mp4Url: _extractedMp4Url,
        );
        if (duplicateMatch != null) {
          setState(() {
            _isSaving = false;
            _existingSavedLink = duplicateMatch.link;
            _extractMessage = "Already saved: ${duplicateMatch.locationDisplay}";
            _extractSuccess = true;
          });
          if (mounted) {
            final proceed = await DuplicateVideoDialog.show(
              context,
              match: duplicateMatch,
              inputUrl: rawUrl,
            );
            if (!proceed) return;
          }
        }
      }

      String title = _titleController.text.trim();
      String? mp4Url = _extractedMp4Url;
      String? thumbUrl = _thumbnailController.text.trim().isNotEmpty
          ? _thumbnailController.text.trim()
          : _extractedThumbnail;

      if (thumbUrl == null || thumbUrl.isEmpty || title.isEmpty) {
        final extractResult = await UrlExtractorService.extractMediaUrl(rawUrl);
        if (!mounted) return;
        final gotUrl = extractResult.extractedMp4Url;
        mp4Url ??= (gotUrl != null && UrlExtractorService.shouldSaveExtractedUrl(gotUrl)) ? gotUrl : null;
        if (title.isEmpty && extractResult.title != null) {
          title = extractResult.title!;
        }
        if ((thumbUrl == null || thumbUrl.isEmpty) && extractResult.thumbnailUrl != null) {
          thumbUrl = extractResult.thumbnailUrl;
        }
      }

      if (thumbUrl != null && thumbUrl.isNotEmpty) {
        if (rawUrl.contains('pornhub') || thumbUrl.contains('phncdn')) {
          final vkMatch = RegExp(r'viewkey=([a-zA-Z0-9]+)').firstMatch(rawUrl);
          final vk = vkMatch?.group(1) ?? '';
          thumbUrl = await UrlExtractorService.ensurePermanentThumbnail(thumbUrl, keyId: vk);
          if (!mounted) return;
        }
      }

      final validPresets = AppConstants.categories.where((c) => c != "All").toList();
      final finalCategory = validPresets.contains(_selectedCategory)
          ? _selectedCategory
          : "Movies";

      if (!mounted) return;
      final user = context.read<AuthProvider>().userModel;
      final albumProvider = context.read<AlbumProvider>();
      final isManualCustomThumb = _thumbnailController.text.trim().isNotEmpty &&
          _thumbnailController.text.trim() != _extractedThumbnail;
      final isManualCustomTitle = _titleController.text.trim().isNotEmpty &&
          _titleController.text.trim() != _extractedTitle;

      final newLink = LinkModel(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        userId: user.uid,
        userName: user.displayName,
        userAvatar: user.photoUrl,
        title: title.isNotEmpty ? title : "Saved Video Link",
        description: _descController.text.trim(),
        originalUrl: rawUrl,
        extractedMp4Url: mp4Url,
        thumbnailUrl: thumbUrl ?? '',
        category: finalCategory,
        isPublic: _isPublic,
        createdAt: DateTime.now(),
        isPortrait: _isPortrait,
        albumId: _selectedAlbumId,
        albumName: _selectedAlbumName,
        hasCustomThumbnail: isManualCustomThumb,
        hasCustomTitle: isManualCustomTitle,
        duration: _extractedDuration,
        videoUploadDate: _extractedUploadDate,
      );

      final success = await linkProvider.addLink(newLink);

      if (_selectedAlbumId != null && _selectedAlbumId!.isNotEmpty) {
        await albumProvider.addLinkToAlbum(_selectedAlbumId!, newLink.id, isImage: newLink.isImage);
      }

      if (mounted) {
        InAppNotification.show(
          context,
          title: "Link Saved Successfully",
          message: success
              ? "Saved to ${_isPublic ? 'Public Feed' : 'Private Collection'}! Ready for playback."
              : "Saved locally to your device.",
          type: NotificationType.success,
        );

        // Reset form
        _urlController.clear();
        _titleController.clear();
        _descController.clear();
        _thumbnailController.clear();
        setState(() {
          _extractedMp4Url = null;
          _extractedThumbnail = null;
          _extractedDuration = null;
          _extractedUploadDate = null;
          _extractMessage = null;
          _selectedAlbumId = null;
          _selectedAlbumName = null;
          _isPublic = false;
        });
      }
    } catch (e) {
      debugPrint("Error saving link: $e");
      if (mounted) {
        InAppNotification.show(
          context,
          title: "Error Saving Link",
          message: "An unexpected error occurred while saving.",
          type: NotificationType.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  /// Section Header Badge
  Widget _buildStepHeader({
    required String stepNumber,
    required String title,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: color.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                Icon(icon, color: color, size: 14),
                const SizedBox(width: 5),
                Text(
                  "STEP $stepNumber",
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                    fontSize: 10.5,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            title,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.bold,
              fontSize: 14.5,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }

  /// Builds a selectable album tile for the album picker UI.
  Widget _buildAlbumTile({
    required bool isSelected,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required String? badgeLabel,
    required Color? badgeColor,
    String? coverUrl,
    required VoidCallback onTap,
  }) {
    final hasCover = coverUrl != null && coverUrl.trim().isNotEmpty;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 58,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withValues(alpha: 0.14)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppColors.primaryLight : AppColors.glassBorder,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: hasCover
                    ? Image.network(
                        coverUrl.trim(),
                        headers: AppConstants.imageHeaders,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Center(
                          child: Icon(icon, color: iconColor, size: 20),
                        ),
                      )
                    : Center(
                        child: Icon(icon, color: iconColor, size: 20),
                      ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: AppColors.textMuted, fontSize: 11),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (isSelected)
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_rounded,
                    color: Colors.white, size: 13),
              )
            else if (badgeLabel != null && badgeColor != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: badgeColor.withValues(alpha: 0.4)),
                ),
                child: Text(
                  badgeLabel,
                  style: TextStyle(
                    color: badgeColor,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final linkProvider = context.watch<LinkProvider>();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Row(
          children: [
            Icon(Icons.add_link_rounded, color: AppColors.primaryLight, size: 18),
            SizedBox(width: 8),
            Text(
              "Add & Save Video Link",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 12),
            child: ElevatedButton.icon(
              onPressed: _isSaving ? null : _saveLink,
              icon: _isSaving
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : const Icon(Icons.check_rounded, size: 16),
              label: Text(
                _isSaving ? "Saving..." : "Save",
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryLight,
                disabledBackgroundColor: AppColors.primaryLight.withValues(alpha: 0.6),
                foregroundColor: Colors.white,
                disabledForegroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Banner Top Description
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.surface.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.glassBorder),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.auto_awesome_rounded,
                            color: AppColors.primaryLight, size: 18),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          "Paste any YouTube, Instagram Reel, or MP4 link to auto-extract stream & category.",
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // ── STEP 1: TARGET URL & SMART EXTRACTION ──────────────────
                _buildStepHeader(
                  stepNumber: "1",
                  title: "Target URL & Extraction",
                  icon: Icons.link_rounded,
                  color: AppColors.primaryLight,
                ),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.glassBorder),
                  ),
                  child: Column(
                    children: [
                      CustomTextField(
                        controller: _urlController,
                        label: "Target Video / Web Link (Single or Bulk Links)",
                        hint: "https://... (Paste multiple links line-by-line for Bulk Upload)",
                        prefixIcon: Icons.link_rounded,
                        maxLines: 3,
                        suffixIcon: Container(
                          margin: const EdgeInsets.only(right: 6),
                          child: IconButton(
                            icon: Icon(Icons.content_paste_rounded,
                                color: AppColors.primaryLight, size: 20),
                            tooltip: "Paste Clipboard Link",
                            onPressed: _pasteFromClipboard,
                          ),
                        ),
                        onChanged: (val) {
                          if (val.trim().startsWith('http://') ||
                              val.trim().startsWith('https://')) {
                            if (!_isExtracting && _extractedMp4Url == null) {
                              _extractMp4Url();
                            }
                          }
                        },
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return "Please enter a valid video link";
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _pasteFromClipboard,
                              icon: const Icon(Icons.content_paste_go_rounded, size: 17),
                              label: const Text(
                                "Paste & Auto Extract",
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton(
                            onPressed: _isExtracting ? null : _extractMp4Url,
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                              side: BorderSide(color: AppColors.glassBorder),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: _isExtracting
                                ? SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2, color: AppColors.primaryLight),
                                  )
                                : Icon(Icons.flash_on_rounded,
                                    color: AppColors.primaryLight, size: 18),
                          ),
                        ],
                      ),

                      // Extraction Feedback Banner Card (Persistent Already Saved Card)
                      if (_extractMessage != null || _existingSavedLink != null) ...[
                        const SizedBox(height: 12),
                        Builder(
                          builder: (context) {
                            final linkProvider = Provider.of<LinkProvider>(context, listen: false);
                            final existingSaved = _existingSavedLink ?? linkProvider.getExistingLink(_urlController.text.trim());
                            final isAlreadySavedMsg = existingSaved != null || (_extractMessage != null && _extractMessage!.toLowerCase().contains("already saved"));

                            final cardBg = isAlreadySavedMsg
                                ? Colors.redAccent.withValues(alpha: 0.14)
                                : (_extractSuccess
                                    ? AppColors.primary.withValues(alpha: 0.12)
                                    : AppColors.surface);
                            final cardBorder = isAlreadySavedMsg
                                ? Colors.redAccent.withValues(alpha: 0.6)
                                : (_extractSuccess
                                    ? AppColors.primaryLight
                                    : AppColors.glassBorder);
                            final iconData = isAlreadySavedMsg
                                ? Icons.warning_amber_rounded
                                : (_extractSuccess
                                    ? Icons.check_circle_rounded
                                    : Icons.info_outline_rounded);
                            final iconColor = isAlreadySavedMsg
                                ? Colors.redAccent
                                : (_extractSuccess
                                    ? AppColors.primaryLight
                                    : AppColors.textMuted);
                            final textColor = isAlreadySavedMsg
                                ? const Color(0xFFF87171)
                                : (_extractSuccess
                                    ? AppColors.primaryLight
                                    : AppColors.textSecondary);

                            return Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: cardBorder),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        iconData,
                                        color: iconColor,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          isAlreadySavedMsg
                                              ? "Already saved in your library!"
                                              : _extractMessage!,
                                          style: TextStyle(
                                            color: textColor,
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),

                                  // 🚀 PROPER STRUCTURED CARD FOR ALREADY SAVED VIDEO
                                  if (isAlreadySavedMsg && existingSaved != null) ...[
                                    const SizedBox(height: 10),
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(alpha: 0.35),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.4)),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              if (existingSaved.thumbnailUrl.isNotEmpty) ...[
                                                ClipRRect(
                                                  borderRadius: BorderRadius.circular(6),
                                                  child: Image.network(
                                                    existingSaved.thumbnailUrl,
                                                    headers: AppConstants.imageHeaders,
                                                    width: 65,
                                                    height: 65,
                                                    fit: BoxFit.cover,
                                                    errorBuilder: (context, error, stackTrace) => Container(
                                                      width: 65,
                                                      height: 65,
                                                      color: AppColors.surfaceLight,
                                                      child: Icon(Icons.movie_rounded, color: AppColors.textMuted),
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 10),
                                              ],
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      existingSaved.title,
                                                      maxLines: 2,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 13,
                                                        fontWeight: FontWeight.bold,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 5),
                                                    Wrap(
                                                      spacing: 6,
                                                      runSpacing: 4,
                                                      children: [
                                                        Container(
                                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                          decoration: BoxDecoration(
                                                            color: AppColors.primary.withValues(alpha: 0.25),
                                                            borderRadius: BorderRadius.circular(4),
                                                          ),
                                                          child: Text(
                                                            existingSaved.category,
                                                            style: TextStyle(color: AppColors.primaryLight, fontSize: 10, fontWeight: FontWeight.bold),
                                                          ),
                                                        ),
                                                        if (existingSaved.albumName != null && existingSaved.albumName!.isNotEmpty)
                                                          Container(
                                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                            decoration: BoxDecoration(
                                                              color: Colors.amber.withValues(alpha: 0.25),
                                                              borderRadius: BorderRadius.circular(4),
                                                            ),
                                                            child: Text(
                                                              "📁 ${existingSaved.albumName}",
                                                              style: const TextStyle(color: Colors.amber, fontSize: 10, fontWeight: FontWeight.bold),
                                                            ),
                                                          ),
                                                      ],
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 10),
                                          Row(
                                            children: [
                                              Expanded(
                                                child: ElevatedButton.icon(
                                                  onPressed: () {
                                                    Navigator.push(
                                                      context,
                                                      MaterialPageRoute(
                                                        builder: (_) => VideoPlayerScreen(link: existingSaved),
                                                      ),
                                                    );
                                                  },
                                                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                                                  label: const Text("PLAY SAVED VIDEO", style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                                                  style: ElevatedButton.styleFrom(
                                                    backgroundColor: Colors.redAccent,
                                                    foregroundColor: Colors.white,
                                                    padding: const EdgeInsets.symmetric(vertical: 9),
                                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              OutlinedButton.icon(
                                                onPressed: () {
                                                  showEditLinkDialog(context, existingSaved);
                                                },
                                                icon: const Icon(Icons.edit_rounded, size: 15, color: Colors.white),
                                                label: const Text("EDIT", style: TextStyle(fontSize: 11.5, color: Colors.white)),
                                                style: OutlinedButton.styleFrom(
                                                  side: const BorderSide(color: Colors.white38),
                                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ] else ...[
                                    if (_extractedThumbnail != null &&
                                        _extractedThumbnail!.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: Image.network(
                                          _extractedThumbnail!,
                                          headers: AppConstants.imageHeaders,
                                          height: 110,
                                          width: double.infinity,
                                          fit: BoxFit.cover,
                                          errorBuilder: (context, error, stackTrace) =>
                                              const SizedBox.shrink(),
                                        ),
                                      ),
                                    ],
                                    if (_extractedMp4Url != null) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        "Direct MP4: $_extractedMp4Url",
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                            color: AppColors.textMuted, fontSize: 11),
                                      ),
                                    ],
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // ── STEP 2: VIDEO DETAILS & THUMBNAIL ─────────────────────
                _buildStepHeader(
                  stepNumber: "2",
                  title: "Video Details & Cover",
                  icon: Icons.movie_creation_rounded,
                  color: Colors.amber,
                ),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.glassBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CustomTextField(
                        controller: _titleController,
                        label: "Video Title",
                        hint: "e.g. Action Movie Trailer 1080p",
                        prefixIcon: Icons.title_rounded,
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return "Please enter a video title";
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),

                      // Interactive Custom Thumbnail Picker Card
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.glassBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  "Custom Cover Thumbnail",
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13.5,
                                  ),
                                ),
                                if (_thumbnailController.text.trim().isNotEmpty)
                                  GestureDetector(
                                    onTap: () => setState(() => _thumbnailController.clear()),
                                    child: const Text(
                                      "Remove",
                                      style: TextStyle(
                                          color: AppColors.danger,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.bold),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),

                            GestureDetector(
                              onTap: _isUploadingThumbnail ? null : _pickAndUploadThumbnail,
                              child: Container(
                                height: 120,
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  color: AppColors.background,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: AppColors.primaryLight.withValues(alpha: 0.4),
                                    width: 1.2,
                                  ),
                                ),
                                child: _isUploadingThumbnail
                                    ? Center(
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            CircularProgressIndicator(
                                                strokeWidth: 2.5, color: AppColors.primaryLight),
                                            SizedBox(height: 8),
                                            Text("Compressing & Uploading...",
                                                style: TextStyle(
                                                    color: AppColors.primaryLight,
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.bold)),
                                          ],
                                        ),
                                      )
                                    : (_thumbnailController.text.trim().isNotEmpty
                                        ? ClipRRect(
                                            borderRadius: BorderRadius.circular(9),
                                            child: Stack(
                                              fit: StackFit.expand,
                                              children: [
                                                Image.network(
                                                  _thumbnailController.text.trim(),
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (context, error, stackTrace) =>
                                                      Center(
                                                          child: Text("Invalid Image URL",
                                                              style: TextStyle(color: AppColors.textMuted))),
                                                ),
                                                Positioned(
                                                  right: 8,
                                                  bottom: 8,
                                                  child: Container(
                                                    padding: const EdgeInsets.symmetric(
                                                        horizontal: 8, vertical: 4),
                                                    decoration: BoxDecoration(
                                                      color: Colors.black.withValues(alpha: 0.75),
                                                      borderRadius: BorderRadius.circular(6),
                                                    ),
                                                    child: const Row(
                                                      children: [
                                                        Icon(Icons.edit_rounded,
                                                            color: Colors.white, size: 12),
                                                        SizedBox(width: 4),
                                                        Text("Change Thumbnail",
                                                            style: TextStyle(
                                                                color: Colors.white,
                                                                fontSize: 11,
                                                                fontWeight: FontWeight.bold)),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          )
                                        : Column(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Icon(Icons.add_a_photo_rounded,
                                                  size: 32, color: AppColors.primaryLight),
                                              SizedBox(height: 6),
                                              Text(
                                                "Tap to Select Custom Thumbnail (Gallery)",
                                                style: TextStyle(
                                                    color: AppColors.primaryLight,
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 12.5),
                                              ),
                                              SizedBox(height: 2),
                                              Text(
                                                "Auto-compressed before upload",
                                                style: TextStyle(
                                                    color: AppColors.textMuted, fontSize: 11),
                                              ),
                                            ],
                                          )),
                              ),
                            ),
                            const SizedBox(height: 10),

                            CustomTextField(
                              controller: _thumbnailController,
                              label: "Or Paste Image URL (Optional)",
                              hint: "https://example.com/thumbnail.jpg",
                              prefixIcon: Icons.link_rounded,
                              onChanged: (val) => setState(() {}),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Portrait / Vertical Cover vs Landscape Switch
                      _buildOrientationToggle(),
                      const SizedBox(height: 14),

                      CustomTextField(
                        controller: _descController,
                        label: "Description / Notes (Optional)",
                        hint: "Add personal notes or extra details...",
                        prefixIcon: Icons.notes_rounded,
                        maxLines: 2,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // ── STEP 3: CATEGORY & COLLECTION ALBUM ──────────────────
                _buildStepHeader(
                  stepNumber: "3",
                  title: "Category & Collection Album",
                  icon: Icons.category_rounded,
                  color: AppColors.secondary,
                ),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.glassBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Category Label
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "Select Category",
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              "Selected: $_selectedCategory",
                              style: TextStyle(
                                color: AppColors.primaryLight,
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Category Dropdown
                      Builder(
                        builder: (context) {
                          final presetList = AppConstants.categories
                              .where((c) => c != "All")
                              .toList();
                          final currentVal = presetList.contains(_selectedCategory)
                              ? _selectedCategory
                              : presetList.first;

                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.glassBorder),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: currentVal,
                                isExpanded: true,
                                dropdownColor: AppColors.surface,
                                icon: Icon(Icons.keyboard_arrow_down_rounded,
                                    color: AppColors.primaryLight),
                                items: presetList.map((cat) {
                                  return DropdownMenuItem<String>(
                                    value: cat,
                                    child: Row(
                                      children: [
                                        Icon(
                                          cat == "18+ / Adult"
                                              ? Icons.explicit_rounded
                                              : Icons.category_rounded,
                                          color: cat == "18+ / Adult"
                                              ? AppColors.danger
                                              : AppColors.primaryLight,
                                          size: 18,
                                        ),
                                        const SizedBox(width: 10),
                                        Text(
                                          cat,
                                          style: TextStyle(
                                            color: cat == "18+ / Adult"
                                                ? AppColors.danger
                                                : AppColors.textPrimary,
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() {
                                      _selectedCategory = val;
                                      _categoryController.text = val;
                                    });
                                  }
                                },
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 10),

                      // Quick Category Chips
                      SizedBox(
                        height: 36,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: AppConstants.categories
                              .where((c) => c != "All")
                              .map((cat) {
                            final isSelected = _selectedCategory == cat;
                            return GestureDetector(
                              onTap: () => setState(() {
                                _selectedCategory = cat;
                                _categoryController.text = cat;
                              }),
                              child: Container(
                                margin: const EdgeInsets.only(right: 8),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 7),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? (cat == "18+ / Adult"
                                          ? AppColors.danger
                                          : AppColors.primary)
                                      : AppColors.surface,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: isSelected
                                        ? (cat == "18+ / Adult"
                                            ? AppColors.danger
                                            : AppColors.primaryLight)
                                        : AppColors.glassBorder,
                                  ),
                                ),
                                child: Text(
                                  cat,
                                  style: TextStyle(
                                    color: isSelected
                                        ? Colors.white
                                        : AppColors.textSecondary,
                                    fontSize: 12,
                                    fontWeight: isSelected
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Album Selection Section
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "Album / Collection",
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                            ),
                          ),
                          GestureDetector(
                            onTap: () async {
                              final created = await showCreateAlbumDialog(context);
                              if (created != null) {
                                setState(() {
                                  _selectedAlbumId = created.id;
                                  _selectedAlbumName = created.title;
                                });
                              }
                            },
                            child: Row(
                              children: [
                                Icon(Icons.add_circle_outline_rounded,
                                    color: AppColors.primaryLight, size: 15),
                                SizedBox(width: 4),
                                Text(
                                  "+ Create Album",
                                  style: TextStyle(
                                    color: AppColors.primaryLight,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // 🔍 Compact Album Search Bar & A-Z Index Strip Container
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.glassBorder),
                        ),
                        child: Column(
                          children: [
                            // 1. Compact Search Field
                            SizedBox(
                              height: 36,
                              child: TextField(
                                controller: _albumSearchController,
                                onChanged: (_) => setState(() {}),
                                style: const TextStyle(color: Colors.white, fontSize: 12.5),
                                decoration: InputDecoration(
                                  hintText: "Search album collection by title...",
                                  hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 12),
                                  prefixIcon: Icon(Icons.search_rounded, color: AppColors.primaryLight, size: 18),
                                  suffixIcon: _albumSearchController.text.isNotEmpty
                                      ? GestureDetector(
                                          onTap: () {
                                            _albumSearchController.clear();
                                            setState(() {});
                                          },
                                          child: Icon(Icons.clear_rounded, color: AppColors.textMuted, size: 16),
                                        )
                                      : null,
                                  contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 10),
                                  filled: true,
                                  fillColor: AppColors.background,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),

                            // 2. A-Z Alphabet Filter Quick Chips
                            SizedBox(
                              height: 28,
                              child: ListView.builder(
                                scrollDirection: Axis.horizontal,
                                itemCount: _alphabets.length,
                                itemBuilder: (context, index) {
                                  final letter = _alphabets[index];
                                  final isSelected = _selectedAlbumAlphabet == letter;
                                  return GestureDetector(
                                    onTap: () => setState(() => _selectedAlbumAlphabet = letter),
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 150),
                                      margin: const EdgeInsets.only(right: 5),
                                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: isSelected ? AppColors.primaryLight : AppColors.background,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: isSelected ? AppColors.primaryLight : AppColors.glassBorder,
                                        ),
                                      ),
                                      child: Text(
                                        letter,
                                        style: TextStyle(
                                          color: isSelected ? Colors.white : AppColors.textSecondary,
                                          fontSize: 11,
                                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),

                      // 📂 Filtered Album Tile List
                      Consumer<AlbumProvider>(
                        builder: (context, albumProvider, child) {
                          final allAlbums = albumProvider.userAlbums;
                          final query = _albumSearchController.text.trim().toLowerCase();

                          // Filter logic: Search Query + Alphabet Filter
                          List<AlbumModel> filteredAlbums = allAlbums;
                          if (query.isNotEmpty) {
                            filteredAlbums = filteredAlbums.where((alb) {
                              return alb.title.toLowerCase().contains(query) ||
                                  alb.description.toLowerCase().contains(query);
                            }).toList();
                          }
                          if (_selectedAlbumAlphabet != 'All') {
                            if (_selectedAlbumAlphabet == '#') {
                              filteredAlbums = filteredAlbums.where((alb) {
                                final first = alb.title.trim().isEmpty ? '' : alb.title.trim()[0];
                                return !RegExp(r'[a-zA-Z]').hasMatch(first);
                              }).toList();
                            } else {
                              filteredAlbums = filteredAlbums.where((alb) {
                                return alb.title
                                    .trim()
                                    .toLowerCase()
                                    .startsWith(_selectedAlbumAlphabet.toLowerCase());
                              }).toList();
                            }
                          }

                          final List<Widget> tileWidgets = [];

                          // Always show "None (Uncategorized)" tile when no filter or if it matches search
                          if (query.isEmpty && _selectedAlbumAlphabet == 'All') {
                            tileWidgets.add(
                              _buildAlbumTile(
                                isSelected: _selectedAlbumId == null,
                                icon: Icons.folder_off_rounded,
                                iconColor: AppColors.textMuted,
                                title: "None (Uncategorized)",
                                subtitle: "Save without adding to any album",
                                badgeLabel: null,
                                badgeColor: null,
                                onTap: () => setState(() {
                                  _selectedAlbumId = null;
                                  _selectedAlbumName = null;
                                }),
                              ),
                            );
                          }

                          if (filteredAlbums.isEmpty) {
                            tileWidgets.add(
                              Container(
                                padding: const EdgeInsets.all(12),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: AppColors.surface.withValues(alpha: 0.5),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  allAlbums.isEmpty
                                      ? "No albums created yet. Tap '+ Create Album' above."
                                      : "No albums match '${query.isNotEmpty ? query : _selectedAlbumAlphabet}'",
                                  style: TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            );
                          } else {
                            final allLinks = linkProvider.allRawLinks;
                            for (final alb in filteredAlbums) {
                              final isSelected = _selectedAlbumId == alb.id;
                              final cover = alb.getEffectiveCoverUrl(allLinks);
                              tileWidgets.add(
                                _buildAlbumTile(
                                  isSelected: isSelected,
                                  icon: alb.isPaid
                                      ? Icons.workspace_premium_rounded
                                      : alb.isPublic
                                          ? Icons.folder_shared_rounded
                                          : Icons.folder_special_rounded,
                                  iconColor: alb.isPaid
                                      ? Colors.amber
                                      : alb.isPublic
                                          ? AppColors.primaryLight
                                          : AppColors.warningYellow,
                                  title: alb.title,
                                  subtitle: alb.description.isNotEmpty
                                      ? alb.description
                                      : "${alb.linkIds.length} videos • ${alb.isPublic ? 'Public' : 'Private'}",
                                  badgeLabel: alb.isPaid
                                      ? "₹${alb.price.toStringAsFixed(0)}"
                                      : alb.isPublic
                                          ? "PUBLIC"
                                          : "PRIVATE",
                                  badgeColor: alb.isPaid
                                      ? Colors.amber
                                      : alb.isPublic
                                          ? AppColors.primaryLight
                                          : AppColors.warningYellow,
                                  coverUrl: cover,
                                  onTap: () => setState(() {
                                    _selectedAlbumId = alb.id;
                                    _selectedAlbumName = alb.title;
                                  }),
                                ),
                              );
                            }
                          }

                          return Container(
                            constraints: const BoxConstraints(maxHeight: 210),
                            child: ListView.separated(
                              shrinkWrap: true,
                              padding: EdgeInsets.zero,
                              physics: const ClampingScrollPhysics(),
                              itemCount: tileWidgets.length,
                              separatorBuilder: (context, index) => const SizedBox(height: 6),
                              itemBuilder: (context, index) => tileWidgets[index],
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // ── STEP 4: PRIVACY & SAVE ACTION ─────────────────────────
                _buildStepHeader(
                  stepNumber: "4",
                  title: "Privacy & Save Action",
                  icon: Icons.shield_rounded,
                  color: AppColors.successGreen,
                ),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.glassBorder),
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.glassBorder),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Icon(
                                    _isPublic
                                        ? Icons.public_rounded
                                        : Icons.lock_outline_rounded,
                                    color: _isPublic
                                        ? AppColors.primaryLight
                                        : AppColors.warningYellow,
                                    size: 22,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              _isPublic ? "Public Feed" : "Private Link",
                                              style: TextStyle(
                                                color: AppColors.textPrimary,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 13.5,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                  horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: (_isPublic
                                                        ? AppColors.primaryLight
                                                        : AppColors.warningYellow)
                                                    .withValues(alpha: 0.2),
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                _isPublic ? "Public" : "Default Private",
                                                style: TextStyle(
                                                  color: _isPublic
                                                      ? AppColors.primaryLight
                                                      : AppColors.warningYellow,
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        Text(
                                          _isPublic
                                              ? "Visible to everyone on Home screen"
                                              : "Only visible in your private collection",
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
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
                            Switch(
                              value: _isPublic,
                              activeThumbColor: AppColors.primaryLight,
                              onChanged: (val) => setState(() => _isPublic = val),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      PrimaryGradientButton(
                        text: _isSaving ? "Saving Link..." : "Save Link to Collection",
                        icon: Icons.save_rounded,
                        isLoading: _isSaving || linkProvider.isLoading,
                        onPressed: _saveLink,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOrientationToggle() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _isPortrait ? AppColors.primaryLight : AppColors.glassBorder,
          width: _isPortrait ? 1.5 : 1.0,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            setState(() {
              _isPortrait = !_isPortrait;
              _isPortraitManuallyChanged = true;
            });
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _isPortrait
                        ? AppColors.primary.withValues(alpha: 0.2)
                        : Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    _isPortrait
                        ? Icons.crop_portrait_rounded
                        : Icons.crop_landscape_rounded,
                    color: _isPortrait
                        ? AppColors.primaryLight
                        : AppColors.textSecondary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            _isPortrait
                                ? "Portrait / Vertical Cover"
                                : "Landscape / Horizontal Cover",
                            style: TextStyle(
                              color: _isPortrait
                                  ? AppColors.primaryLight
                                  : AppColors.textPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: (_isPortrait ? AppColors.primaryLight : AppColors.textMuted).withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _isPortrait ? "3:4 Tall" : "16:9 Wide",
                              style: TextStyle(
                                color: _isPortrait ? AppColors.primaryLight : AppColors.textMuted,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _isPortrait
                            ? "Card will show as tall vertical poster (for Reels, Shorts, Posters)"
                            : "Card will show as standard wide horizontal card (for Movies, YouTube)",
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Switch(
                  value: _isPortrait,
                  onChanged: (v) {
                    setState(() {
                      _isPortrait = v;
                      _isPortraitManuallyChanged = true;
                    });
                  },
                  activeThumbColor: AppColors.primaryLight,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}