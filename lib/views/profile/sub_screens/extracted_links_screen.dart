import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../providers/link_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/album_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../models/link_model.dart';
import '../../../models/album_model.dart';
import '../../../utils/constants.dart';
import '../../../utils/content_filter_util.dart';
import '../../../widgets/link_card.dart';
import '../../../widgets/edit_link_dialog.dart';
import '../../../widgets/in_app_notification.dart';
import '../../../widgets/fast_network_image.dart';
import '../../player/video_player_screen.dart';
import '../../player/image_viewer_screen.dart';
import '../../albums/album_detail_screen.dart';

/// Helper model for timeline feed section (Single link or Bulk Upload group)
class _FeedSection {
  final bool isBulk;
  final String title;
  final String? albumId;
  final DateTime timestamp;
  final List<LinkModel> items;

  _FeedSection({
    required this.isBulk,
    required this.title,
    this.albumId,
    required this.timestamp,
    required this.items,
  });
}

class ExtractedLinksScreen extends StatefulWidget {
  final String mode; // 'All', 'Uploads', 'Saved'

  const ExtractedLinksScreen({
    super.key,
    this.mode = 'All',
  });

  @override
  State<ExtractedLinksScreen> createState() => _ExtractedLinksScreenState();
}

class _ExtractedLinksScreenState extends State<ExtractedLinksScreen> {
  String _selectedFilter = "All"; // "All", "Public", "Private"
  String _selectedCategory = "All";
  String _searchQuery = "";

  final List<String> _categories = [
    "All",
    "Movies",
    "Music",
    "Gaming",
    "Entertainment",
    "Shorts / Reels",
    "TV Series",
    "18+ / Adult",
    "Other",
  ];

  void _triggerExtract(BuildContext context, LinkModel link) async {
    final provider = context.read<LinkProvider>();
    InAppNotification.show(
      context,
      title: "Re-extracting Stream 🔄",
      message: "Re-extracting direct MP4 stream URL...",
      type: NotificationType.info,
    );
    final result = await provider.extractMp4ForLink(link);
    if (context.mounted) {
      InAppNotification.show(
        context,
        title: result.success ? "Stream Extracted! ⚡" : "Extraction Error ❌",
        message: result.message,
        type: result.success ? NotificationType.success : NotificationType.error,
      );
    }
  }

  void _showDeletingDialog(BuildContext context, String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: AppColors.glassBorder),
          ),
          content: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.danger.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const SizedBox(
                    width: 36,
                    height: 36,
                    child: CircularProgressIndicator(
                      color: AppColors.danger,
                      strokeWidth: 3.5,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  "Deleting from cloud storage. Please wait...",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context, String id) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text("Delete Extracted Link?"),
        content: const Text(
          "Are you sure you want to remove this extracted video link?",
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            child: const Text("Cancel"),
            onPressed: () => Navigator.pop(ctx),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
            ),
            child: const Text("Delete"),
            onPressed: () async {
              Navigator.pop(ctx);
              _showDeletingDialog(context, "Deleting Link...");
              await context.read<LinkProvider>().deleteLink(id);
              if (mounted) {
                Navigator.pop(context);
                InAppNotification.show(
                  context,
                  title: "Link Deleted 🗑️",
                  message: "Extracted video link removed successfully.",
                  type: NotificationType.warning,
                );
              }
            },
          ),
        ],
      ),
    );
  }

  void _openAlbumScreen(BuildContext context, _FeedSection section) {
    final albumProvider = context.read<AlbumProvider>();

    AlbumModel? targetAlbum;
    if (section.albumId != null && section.albumId!.isNotEmpty) {
      try {
        targetAlbum = albumProvider.accessibleAlbums.firstWhere(
          (a) => a.id == section.albumId,
        );
      } catch (_) {}
    }

    targetAlbum ??= AlbumModel(
      id: section.albumId ?? 'bulk_${section.title.replaceAll(' ', '_')}',
      title: section.title,
      userId: section.items.isNotEmpty ? section.items.first.userId : '',
      createdAt: section.timestamp,
      coverUrl: section.items.isNotEmpty ? section.items.first.thumbnailUrl : '',
      linkIds: section.items.map((e) => e.id).toList(),
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AlbumDetailScreen(album: targetAlbum!),
      ),
    );
  }

  /// Groups links in chronological timeline order:
  /// - Real Bulk Uploads / Album collections (sharing albumId or albumName) → Horizontal Carousel
  /// - All individual / non-bulk links → Single Vertical LinkCard
  List<_FeedSection> _groupIntoFeedSections(List<LinkModel> sortedLinks) {
    final List<_FeedSection> sections = [];
    final Set<String> processedLinkIds = {};

    // Group links by albumId / albumName
    final Map<String, List<LinkModel>> albumGroups = {};
    for (final link in sortedLinks) {
      final key = link.albumId ?? (link.albumName != null && link.albumName!.isNotEmpty ? link.albumName : null);
      if (key != null && key.isNotEmpty) {
        albumGroups.putIfAbsent(key, () => []).add(link);
      }
    }

    for (final current in sortedLinks) {
      if (processedLinkIds.contains(current.id)) {
        continue;
      }

      final albumKey = current.albumId ?? (current.albumName != null && current.albumName!.isNotEmpty ? current.albumName : null);

      // Link belongs to a real Bulk Upload / Album collection with > 1 item
      if (albumKey != null && albumKey.isNotEmpty && albumGroups.containsKey(albumKey)) {
        final groupLinks = albumGroups[albumKey]!;
        for (final l in groupLinks) {
          processedLinkIds.add(l.id);
        }

        if (groupLinks.length > 1) {
          final albumTitle = current.albumName != null && current.albumName!.isNotEmpty
              ? current.albumName!
              : "Bulk Collection";

          sections.add(_FeedSection(
            isBulk: true,
            title: albumTitle,
            albumId: current.albumId,
            timestamp: groupLinks.first.createdAt,
            items: groupLinks,
          ));
          continue;
        }
      }

      // Standalone single link -> Vertical Card
      processedLinkIds.add(current.id);
      sections.add(_FeedSection(
        isBulk: false,
        title: current.title,
        timestamp: current.createdAt,
        items: [current],
      ));
    }

    return sections;
  }

  Widget _buildFilterTab(String filterName, IconData icon) {
    final isSelected = _selectedFilter == filterName;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedFilter = filterName;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            gradient: isSelected ? AppColors.primaryGradient : null,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 14,
                color: isSelected ? Colors.white : AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                filterName,
                style: TextStyle(
                  color: isSelected ? Colors.white : AppColors.textSecondary,
                  fontSize: 12.5,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final linkProvider = context.watch<LinkProvider>();
    final currentUserId = context.watch<AuthProvider>().userModel.uid;
    final canPop = Navigator.canPop(context);

    // 1. Gather all candidate links across uploaded, saved, and raw links
    final Set<String> seenIds = {};
    final List<LinkModel> userAddedLinks = [];

    final List<LinkModel> allCandidateLinks = [
      ...linkProvider.uploadedLinks,
      ...linkProvider.savedLinks,
      ...linkProvider.allRawLinks,
    ];

    if (widget.mode == 'Uploads') {
      for (final l in allCandidateLinks) {
        if (!seenIds.contains(l.id) && l.userId == currentUserId) {
          seenIds.add(l.id);
          userAddedLinks.add(l);
        }
      }
    } else if (widget.mode == 'Saved') {
      for (final l in allCandidateLinks) {
        if (!seenIds.contains(l.id) && l.isSavedBy(currentUserId)) {
          seenIds.add(l.id);
          userAddedLinks.add(l);
        }
      }
    } else {
      // Mode: 'Recent' / 'My Recent Added' — includes all links uploaded/added by user OR saved by user
      for (final l in allCandidateLinks) {
        if (!seenIds.contains(l.id) && (l.userId == currentUserId || l.isSavedBy(currentUserId))) {
          seenIds.add(l.id);
          userAddedLinks.add(l);
        }
      }
    }

    // 2. Sort by original creation date descending (Newest Added Link ALWAYS at TOP; re-extracting stream does not alter added order)
    userAddedLinks.sort((a, b) {
      final timeCmp = b.createdAt.compareTo(a.createdAt);
      if (timeCmp != 0) return timeCmp;

      final aId = int.tryParse(a.id) ?? 0;
      final bId = int.tryParse(b.id) ?? 0;
      return bId.compareTo(aId);
    });

    // 3. Filter by 18+ setting, Public/Private, Category, and Search Query
    final List<LinkModel> filteredLinks = userAddedLinks.where((l) {
      if (!ContentFilterUtil.isLinkVisible(l, isPublicContext: false, currentUserId: currentUserId)) return false;
      final matchesPrivacy = _selectedFilter == "All" ||
          (_selectedFilter == "Public" && l.isPublic) ||
          (_selectedFilter == "Private" && !l.isPublic);
      final matchesCategory = _selectedCategory == "All" ||
          l.category.toLowerCase() == _selectedCategory.toLowerCase();
      final matchesSearch = _searchQuery.isEmpty ||
          l.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          l.originalUrl.toLowerCase().contains(_searchQuery.toLowerCase());
      return matchesPrivacy && matchesCategory && matchesSearch;
    }).toList();

    // 4. Group filtered links into timeline sections (Single vertical cards vs Horizontal bulk carousels)
    final List<_FeedSection> feedSections = _groupIntoFeedSections(filteredLinks);

    final theme = context.watch<ThemeProvider>();

    final String screenTitle = widget.mode == 'Uploads'
        ? "My Uploaded Links"
        : (widget.mode == 'Saved' ? "Saved & Bookmarked Links" : "My Recent Added");

    final IconData headerIcon = widget.mode == 'Uploads'
        ? Icons.cloud_upload_rounded
        : (widget.mode == 'Saved' ? Icons.bookmark_rounded : Icons.video_library_rounded);

    return Scaffold(
      backgroundColor: theme.backgroundColor,
      body: CustomScrollView(
        slivers: [
          // ── 1. Floating Top App Bar + Search & Category Header ─────────────────
          SliverAppBar(
            floating: true,
            snap: true,
            pinned: false,
            backgroundColor: theme.surfaceColor,
            elevation: 0,
            leading: canPop
                ? IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new_rounded,
                        color: AppColors.textPrimary, size: 18),
                    onPressed: () => Navigator.pop(context),
                  )
                : null,
            title: Row(
              children: [
                Icon(headerIcon,
                    color: AppColors.primaryLight, size: 18),
                const SizedBox(width: 8),
                Text(
                  screenTitle,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(92.0),
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                color: AppColors.surface,
                child: Column(
                  children: [
                    // Search TextField
                    Container(
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.cardBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.glassBorder),
                      ),
                      child: TextField(
                        onChanged: (val) =>
                            setState(() => _searchQuery = val.trim()),
                        style: const TextStyle(
                            color: AppColors.textPrimary, fontSize: 13),
                        decoration: InputDecoration(
                          hintText: "Search recent links by title or URL...",
                          hintStyle: const TextStyle(
                              color: AppColors.textMuted, fontSize: 12.5),
                          prefixIcon: const Icon(Icons.search_rounded,
                              color: AppColors.primaryLight, size: 18),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear_rounded,
                                      color: AppColors.textMuted, size: 16),
                                  onPressed: () =>
                                      setState(() => _searchQuery = ''),
                                )
                              : null,
                          border: InputBorder.none,
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Category Filter Chips
                    SizedBox(
                      height: 30,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _categories.length,
                        separatorBuilder: (context, index) => const SizedBox(width: 6),
                        itemBuilder: (context, index) {
                          final cat = _categories[index];
                          final isSelected = cat == _selectedCategory;
                          return ChoiceChip(
                            label: Text(cat),
                            selected: isSelected,
                            onSelected: (_) =>
                                setState(() => _selectedCategory = cat),
                            selectedColor: AppColors.primary.withValues(alpha: 0.3),
                            backgroundColor: AppColors.cardBg,
                            labelStyle: TextStyle(
                              color: isSelected
                                  ? AppColors.primaryLight
                                  : AppColors.textSecondary,
                              fontSize: 11.5,
                              fontWeight:
                                  isSelected ? FontWeight.bold : FontWeight.normal,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                              side: BorderSide(
                                color: isSelected
                                    ? AppColors.primaryLight.withValues(alpha: 0.6)
                                    : AppColors.glassBorder,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // ── 2. Sticky Persistent Header for Privacy Tabs (Pinned) ───────────
          SliverPersistentHeader(
            pinned: true,
            delegate: _StickyFilterHeaderDelegate(
              height: 56.0,
              child: Container(
                color: AppColors.background,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.glassBorder),
                  ),
                  child: Row(
                    children: [
                      _buildFilterTab("All", Icons.apps_rounded),
                      _buildFilterTab("Public", Icons.public_rounded),
                      _buildFilterTab("Private", Icons.lock_outline_rounded),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // ── 3. Count Header Summary ──────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Recent Added Items (${filteredLinks.length})",
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (_selectedFilter != "All" ||
                      _selectedCategory != "All" ||
                      _searchQuery.isNotEmpty)
                    GestureDetector(
                      onTap: () => setState(() {
                        _selectedFilter = "All";
                        _selectedCategory = "All";
                        _searchQuery = "";
                      }),
                      child: const Text(
                        "Reset Filters",
                        style: TextStyle(
                          color: AppColors.primaryLight,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // ── 4. Main Timeline Content List ─────────────────────────────────────
          filteredLinks.isEmpty
              ? SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.video_library_rounded,
                            size: 48,
                            color: AppColors.primaryLight,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _searchQuery.isNotEmpty ||
                                  _selectedCategory != "All" ||
                                  _selectedFilter != "All"
                              ? "No matching recent links found"
                              : "No recent links added yet!",
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 40),
                          child: Text(
                            "Add or save video links to populate your recent collection.",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: AppColors.textMuted, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final section = feedSections[index];

                        // If section is a Bulk Upload batch → Render Horizontal Scroll Carousel at this position!
                        if (section.isBulk) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Bulk Header Row
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: GestureDetector(
                                          onTap: () => _openAlbumScreen(context, section),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Flexible(
                                                child: Container(
                                                  padding: const EdgeInsets.symmetric(
                                                      horizontal: 8, vertical: 4),
                                                  decoration: BoxDecoration(
                                                    gradient: AppColors.primaryGradient,
                                                    borderRadius: BorderRadius.circular(8),
                                                    boxShadow: [
                                                      BoxShadow(
                                                        color: AppColors.primary.withValues(alpha: 0.4),
                                                        blurRadius: 6,
                                                      ),
                                                    ],
                                                  ),
                                                  child: Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      const Icon(Icons.layers_rounded,
                                                          color: Colors.white, size: 13),
                                                      const SizedBox(width: 5),
                                                      Flexible(
                                                        child: Text(
                                                          "BULK UPLOADS • ${section.title.toUpperCase()}",
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                          style: const TextStyle(
                                                            color: Colors.white,
                                                            fontSize: 10.5,
                                                            fontWeight: FontWeight.bold,
                                                            letterSpacing: 0.5,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                "(${section.items.length})",
                                                style: const TextStyle(
                                                  color: AppColors.textMuted,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              const SizedBox(width: 3),
                                              const Icon(
                                                Icons.arrow_forward_ios_rounded,
                                                color: AppColors.primaryLight,
                                                size: 11,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      const Text(
                                        "Swipe 👉",
                                        style: TextStyle(
                                          color: AppColors.textMuted,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                                // Horizontal Scrollable Cards List
                                SizedBox(
                                  height: 200,
                                  child: ListView.builder(
                                    scrollDirection: Axis.horizontal,
                                    itemCount: section.items.length,
                                    itemBuilder: (context, itemIdx) {
                                      final item = section.items[itemIdx];
                                      final isOwner = item.userId == currentUserId;
                                      return Padding(
                                        padding: const EdgeInsets.only(right: 12),
                                        child: _HorizontalBulkLinkCard(
                                          link: item,
                                          isOwner: isOwner,
                                          playlist: section.items,
                                          playlistIndex: itemIdx,
                                          onExtractTap: () => _triggerExtract(context, item),
                                          onEditTap: isOwner
                                              ? () => showEditLinkDialog(context, item)
                                              : null,
                                          onDeleteTap: () => _confirmDelete(context, item.id),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        // Single Link Item → Render standard Vertical LinkCard at this position!
                        final item = section.items.first;
                        final isOwner = item.userId == currentUserId;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: LinkCard(
                            link: item,
                            isOwner: isOwner,
                            showManagementOptions: true,
                            playlist: filteredLinks,
                            playlistIndex: index,
                            onExtractTap: () => _triggerExtract(context, item),
                            onEditTap: isOwner
                                ? () => showEditLinkDialog(context, item)
                                : null,
                            onDeleteTap: () => _confirmDelete(context, item.id),
                          ),
                        );
                      },
                      childCount: feedSections.length,
                    ),
                  ),
                ),
        ],
      ),
    );
  }
}

/// Custom Sticky Header Delegate for the All / Public / Private Filter Tabs
class _StickyFilterHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;

  _StickyFilterHeaderDelegate({required this.child, required this.height});

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    return SizedBox(
      height: height,
      child: child,
    );
  }

  @override
  double get maxExtent => height;

  @override
  double get minExtent => height;

  @override
  bool shouldRebuild(covariant _StickyFilterHeaderDelegate oldDelegate) {
    return oldDelegate.height != height || oldDelegate.child != child;
  }
}

/// Sleek Full-Thumbnail Horizontal Card for Bulk Uploaded items
class _HorizontalBulkLinkCard extends StatelessWidget {
  final LinkModel link;
  final bool isOwner;
  final List<LinkModel>? playlist;
  final int playlistIndex;
  final VoidCallback onExtractTap;
  final VoidCallback? onEditTap;
  final VoidCallback onDeleteTap;

  const _HorizontalBulkLinkCard({
    required this.link,
    required this.isOwner,
    this.playlist,
    this.playlistIndex = 0,
    required this.onExtractTap,
    this.onEditTap,
    required this.onDeleteTap,
  });

  void _openMedia(BuildContext context) {
    if (link.isImage) {
      final fullResUrl = (link.extractedMp4Url != null && link.extractedMp4Url!.isNotEmpty)
          ? link.extractedMp4Url!
          : (link.originalUrl.isNotEmpty ? link.originalUrl : link.thumbnailUrl);

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ImageViewerScreen(
            imageUrl: fullResUrl,
            title: link.title,
            originalUrl: link.originalUrl,
          ),
        ),
      );
    } else {
      Navigator.push(
        context,
        VideoPlayerScreen.route(
          link: link,
          playlist: playlist,
          playlistIndex: playlistIndex,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = context.watch<AuthProvider>().userModel.uid;
    final isBookmarked = link.isSavedBy(currentUserId);
    final thumbUrl = link.thumbnailUrl.isNotEmpty
        ? link.thumbnailUrl
        : (link.extractedMp4Url ?? '');

    return GestureDetector(
      onTap: () => _openMedia(context),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 165,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: link.isImage
                ? Colors.cyan.withValues(alpha: 0.6)
                : AppColors.glassBorder,
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.4),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Stack(
            children: [
              // ── 1. Full-Bleed Thumbnail Image ─────────────────────────────
              Positioned.fill(
                child: FastNetworkImage(
                  imageUrl: thumbUrl,
                  fit: BoxFit.cover,
                  memCacheWidth: 400,
                ),
              ),

              // ── 2. Rich Dark Gradient Overlay for Readable Text ───────────
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.black.withValues(alpha: 0.45),
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.85),
                        Colors.black.withValues(alpha: 0.95),
                      ],
                      stops: const [0.0, 0.35, 0.75, 1.0],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                ),
              ),

              // ── 3. Top Badges Row (Category & Bookmark) ───────────────────
              Positioned(
                top: 8,
                left: 8,
                right: 8,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Category Chip
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          link.category,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 8.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),

                    // Bookmark Icon Button
                    GestureDetector(
                      onTap: () {
                        context
                            .read<LinkProvider>()
                            .toggleBookmarkLink(currentUserId, link);
                        InAppNotification.show(
                          context,
                          title: isBookmarked
                              ? "Removed Bookmark 🔖"
                              : "Bookmark Saved 📌",
                          message: isBookmarked
                              ? "Link removed from My Saved Links."
                              : "Link saved to My Saved Links!",
                          type: isBookmarked
                              ? NotificationType.info
                              : NotificationType.success,
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: isBookmarked
                              ? AppColors.primary
                              : Colors.black54,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isBookmarked
                                ? AppColors.primaryLight
                                : Colors.white30,
                          ),
                        ),
                        child: Icon(
                          isBookmarked
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_outline_rounded,
                          color: Colors.white,
                          size: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // ── 4. Center Play / View Button ──────────────────────────────
              Center(
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.black.withValues(alpha: 0.6),
                    border: Border.all(
                      color: AppColors.primaryLight,
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.6),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                  child: Icon(
                    link.isImage
                        ? Icons.fullscreen_rounded
                        : Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
              ),

              // ── 5. Bottom Overlay Content (Title & Meta) ─────────────────
              Positioned(
                left: 8,
                right: 6,
                bottom: 6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Title Text
                    Text(
                      link.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        height: 1.2,
                        shadows: [
                          Shadow(
                            color: Colors.black,
                            blurRadius: 4,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),

                    // Privacy Tag + Actions
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              link.isPublic
                                  ? Icons.public_rounded
                                  : Icons.lock_outline_rounded,
                              size: 11,
                              color: link.isPublic
                                  ? AppColors.textSecondary
                                  : Colors.amber,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              link.isPublic ? "Public" : "Private",
                              style: TextStyle(
                                color: link.isPublic
                                    ? AppColors.textSecondary
                                    : Colors.amber,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),

                        // Quick Action Popup Menu
                        SizedBox(
                          width: 24,
                          height: 24,
                          child: PopupMenuButton<String>(
                            icon: const Icon(Icons.more_vert_rounded,
                                color: Colors.white70, size: 16),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            color: AppColors.surface,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: const BorderSide(color: AppColors.glassBorder),
                            ),
                            onSelected: (val) {
                              if (val == 'reextract') {
                                onExtractTap();
                              } else if (val == 'edit') {
                                if (onEditTap != null) onEditTap!();
                              } else if (val == 'delete') {
                                onDeleteTap();
                              }
                            },
                            itemBuilder: (ctx) => [
                              const PopupMenuItem(
                                value: 'reextract',
                                child: Row(
                                  children: [
                                    Icon(Icons.refresh_rounded,
                                        color: AppColors.primaryLight, size: 16),
                                    SizedBox(width: 8),
                                    Text("Re-extract Stream",
                                        style: TextStyle(
                                            color: AppColors.textPrimary,
                                            fontSize: 12)),
                                  ],
                                ),
                              ),
                              if (isOwner && onEditTap != null)
                                const PopupMenuItem(
                                  value: 'edit',
                                  child: Row(
                                    children: [
                                      Icon(Icons.edit_rounded,
                                          color: Colors.white, size: 16),
                                      SizedBox(width: 8),
                                      Text("Edit Details",
                                          style: TextStyle(
                                              color: AppColors.textPrimary,
                                              fontSize: 12)),
                                    ],
                                  ),
                                ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Row(
                                  children: [
                                    Icon(Icons.delete_outline_rounded,
                                        color: AppColors.danger, size: 16),
                                    const SizedBox(width: 8),
                                    Text("Delete Link",
                                        style: TextStyle(
                                            color: AppColors.danger,
                                            fontSize: 12)),
                                  ],
                                ),
                              ),
                            ],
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
    );
  }
}
