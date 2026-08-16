import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/album_model.dart';
import '../../providers/album_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/link_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/firestore_service.dart';
import '../../utils/constants.dart';
import '../../utils/content_filter_util.dart';
import '../../widgets/album_card.dart';
import '../../widgets/create_album_dialog.dart';
import '../../widgets/in_app_notification.dart';
import '../../widgets/skeleton_loader.dart';

class AlbumsScreen extends StatefulWidget {
  const AlbumsScreen({super.key});

  @override
  State<AlbumsScreen> createState() => _AlbumsScreenState();
}

class _AlbumsScreenState extends State<AlbumsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedFilter = 'All'; // 'All', 'Bookmarked', 'Paid Premium', 'Free', 'My Albums'
  String _searchQuery = '';

  final FirestoreService _firestoreService = FirestoreService();
  List<String> _pinnedFeedIds = [];
  StreamSubscription<List<String>>? _pinnedSub;

  @override
  void initState() {
    super.initState();
    _pinnedSub = _firestoreService.getPinnedPublicFeedItemIdsStream().listen((ids) {
      if (mounted) setState(() => _pinnedFeedIds = ids);
    });
  }

  @override
  void dispose() {
    _pinnedSub?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final albumProvider = context.watch<AlbumProvider>();
    final linkProvider = context.watch<LinkProvider>();
    final theme = context.watch<ThemeProvider>();
    final currentUserId = context.watch<AuthProvider>().userModel.uid;

    // Combine root user albums, public albums, and purchased albums safely (excluding sub-albums)
    final Set<String> seenIds = {};
    final List<AlbumModel> allAlbums = [];
    for (final a in albumProvider.rootAlbums) {
      if (!seenIds.contains(a.id)) {
        seenIds.add(a.id);
        allAlbums.add(a);
      }
    }

    // Sort by Admin custom sequence (sortOrder ascending, then createdAt descending)
    allAlbums.sort((a, b) {
      final orderCompare = a.sortOrder.compareTo(b.sortOrder);
      if (orderCompare != 0) return orderCompare;
      return b.createdAt.compareTo(a.createdAt);
    });

    // Stat counts
    final int totalCount = allAlbums.length;
    final int freeCount = allAlbums.where((a) => a.isPublic && !a.isPaid).length;
    final int premiumCount = allAlbums.where((a) => (a.isPublic && a.isPaid) || a.isPurchasedBy(currentUserId)).length;
    final int myAlbumsCount = allAlbums.where((a) => a.userId == currentUserId).length;
    final int bookmarkedCount = allAlbums.where((a) => a.isSavedBy(currentUserId)).length;

    // Filter albums by category chip + search query + 18+ content setting
    final filteredAlbums = allAlbums.where((album) {
      // 0. 18+ Content Filter (Hides albums containing 18+ content when 18+ hide everywhere is ON)
      final bool isOwner = currentUserId.isNotEmpty && album.userId == currentUserId;
      if (!ContentFilterUtil.isAlbumVisible(album, linkProvider.allRawLinks, isPublicContext: album.isPublic && !isOwner, currentUserId: currentUserId, allAlbums: allAlbums)) {
        return false;
      }

      // 1. Search Query Filter
      if (_searchQuery.isNotEmpty) {
        final query = _searchQuery.toLowerCase();
        final matchesTitle = album.title.toLowerCase().contains(query);
        final matchesUser = album.userName.toLowerCase().contains(query);
        final matchesDesc = album.description.toLowerCase().contains(query);
        if (!matchesTitle && !matchesUser && !matchesDesc) return false;
      }

      // 2. Category Tab Filter
      if (_selectedFilter == 'Paid Premium') {
        return (album.isPublic && album.isPaid) || album.isPurchasedBy(currentUserId);
      } else if (_selectedFilter == 'Free') {
        return album.isPublic && !album.isPaid;
      } else if (_selectedFilter == 'My Albums') {
        return album.userId == currentUserId;
      } else if (_selectedFilter == 'Bookmarked') {
        return album.isSavedBy(currentUserId);
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: theme.backgroundColor,
      appBar: AppBar(
        backgroundColor: theme.backgroundColor,
        elevation: 0,
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
              ),
              child: const Icon(
                Icons.collections_bookmark_rounded,
                color: Colors.amber,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    "Collections & Albums",
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16.5,
                    ),
                  ),
                  Text(
                    "$totalCount Collections Available",
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          // ── Create Album Quick Action ──────────────────────────────
          IconButton(
            icon: Icon(
              Icons.add_circle_outline_rounded,
              color: AppColors.primaryLight,
              size: 24,
            ),
            tooltip: "Create New Album",
            onPressed: () => showCreateAlbumDialog(context),
          ),
          const SizedBox(width: 6),
        ],
      ),

      body: SafeArea(
        child: Column(
          children: [
            // ── 1. Search Bar ─────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: theme.cardBgColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: theme.glassBorderColor),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.15),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.search_rounded,
                      color: AppColors.primaryLight,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 13.5,
                        ),
                        onChanged: (val) {
                          setState(() => _searchQuery = val.trim());
                        },
                        decoration: InputDecoration(
                          hintText: "Search albums by title or creator...",
                          hintStyle: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 13,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 13),
                        ),
                      ),
                    ),
                    if (_searchQuery.isNotEmpty)
                      GestureDetector(
                        onTap: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.white10,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.close_rounded,
                            color: AppColors.textMuted,
                            size: 16,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            // ── 2. Category Filter Chips (Horizontal) ──────────────────────
            SizedBox(
              height: 42,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                children: [
                  _buildFilterChip('All', Icons.grid_view_rounded, totalCount),
                  _buildFilterChip('Bookmarked', Icons.bookmark_rounded, bookmarkedCount),
                  _buildFilterChip('Paid Premium', Icons.workspace_premium_rounded, premiumCount),
                  _buildFilterChip('Free', Icons.local_offer_rounded, freeCount),
                  _buildFilterChip('My Albums', Icons.person_rounded, myAlbumsCount),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // ── 3. Album Items Grid / List View ─────────────────────────────
            Expanded(
              child: albumProvider.isLoading
                  ? ListView.builder(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 90),
                      itemCount: 4,
                      itemBuilder: (context, index) => const SkeletonAlbumCard(),
                    )
                  : filteredAlbums.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(20),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceLight.withValues(alpha: 0.3),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    _selectedFilter == 'Bookmarked'
                                        ? Icons.bookmark_outline_rounded
                                        : (_selectedFilter == 'My Albums'
                                            ? Icons.folder_open_rounded
                                            : Icons.collections_bookmark_rounded),
                                    size: 48,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  _selectedFilter == 'Bookmarked'
                                      ? "No Bookmarked Albums"
                                      : (_selectedFilter == 'My Albums'
                                          ? "No Albums Created Yet"
                                          : "No Albums Found"),
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  _selectedFilter == 'Bookmarked'
                                      ? "Bookmark public or premium collections to access them quickly here."
                                      : (_selectedFilter == 'My Albums'
                                          ? "Create your first album collection to group and share your saved links."
                                          : "Try searching with another keyword or change your category filter."),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 12.5,
                                    height: 1.4,
                                  ),
                                ),
                                if (_selectedFilter == 'My Albums') ...[
                                  const SizedBox(height: 20),
                                  ElevatedButton.icon(
                                    onPressed: () => showCreateAlbumDialog(context),
                                    icon: const Icon(Icons.add_rounded, size: 18),
                                    label: const Text("Create Album Now"),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.primary,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 20, vertical: 12),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      elevation: 4,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        )
                      : ListView.builder(
                          key: const PageStorageKey('albums_list_view'),
                          padding: const EdgeInsets.fromLTRB(14, 4, 14, 90),
                          itemCount: filteredAlbums.length,
                          itemBuilder: (context, index) {
                            final album = filteredAlbums[index];
                            final isAdmin = context.watch<AuthProvider>().isAdmin;
                            final isPinned = _pinnedFeedIds.contains(album.id);
                            return AlbumCard(
                              album: album,
                              isGrid: false,
                              showPublicPinOption: isAdmin && album.isPublic,
                              isPublicPinned: isPinned,
                              onTogglePublicPin: (isAdmin && album.isPublic)
                                  ? () async {
                                      try {
                                        await _firestoreService.togglePinPublicFeedItem(album.id);
                                        final isNowPinned = !_pinnedFeedIds.contains(album.id);
                                        if (context.mounted) {
                                          InAppNotification.show(
                                            context,
                                            title: isNowPinned ? "📌 Album Pinned!" : "Album Unpinned",
                                            message: isNowPinned
                                                ? "'${album.title}' will appear at the top of the Public Feed."
                                                : "Album removed from pinned top.",
                                            type: NotificationType.success,
                                          );
                                        }
                                      } catch (e) {
                                        if (context.mounted) {
                                          InAppNotification.show(
                                            context,
                                            title: "Error",
                                            message: "Failed to update pin: $e",
                                            type: NotificationType.error,
                                          );
                                        }
                                      }
                                    }
                                  : null,
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label, IconData icon, int count) {
    final isSelected = _selectedFilter == label;
    final isPremium = label == 'Paid Premium';

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () {
          setState(() => _selectedFilter = label);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? (isPremium
                    ? Colors.amber
                    : AppColors.primary)
                : AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected
                  ? (isPremium ? Colors.amber : AppColors.primaryLight)
                  : AppColors.glassBorder,
              width: isSelected ? 1.5 : 1.0,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: (isPremium ? Colors.amber : AppColors.primary)
                          .withValues(alpha: 0.35),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : [],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: isSelected
                    ? (isPremium ? Colors.black : Colors.white)
                    : AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: isSelected
                      ? (isPremium ? Colors.black : Colors.white)
                      : AppColors.textPrimary,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  fontSize: 12,
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? (isPremium
                            ? Colors.black.withValues(alpha: 0.2)
                            : Colors.white.withValues(alpha: 0.25))
                        : AppColors.surfaceLight,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    "$count",
                    style: TextStyle(
                      color: isSelected
                          ? (isPremium ? Colors.black : Colors.white)
                          : AppColors.textMuted,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}