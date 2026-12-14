import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/channel_model.dart';
import '../../models/link_model.dart';
import '../../models/album_model.dart';
import '../../providers/link_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/album_provider.dart';
import '../../providers/favourite_channels_provider.dart';
import '../../providers/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/cloudflare_api_service.dart';
import '../../services/iptv_service.dart';
import '../../utils/constants.dart';
import '../../widgets/link_card.dart';
import '../../widgets/album_card.dart';
import '../../widgets/edit_link_dialog.dart';
import '../../widgets/skeleton_loader.dart';
import '../../widgets/fast_network_image.dart';
import '../../widgets/in_app_notification.dart';
import '../live_tv/live_tv_player_screen.dart';
import '../live_tv/live_tv_screen.dart';
import '../albums/albums_screen.dart';
import '../profile/sub_screens/extracted_links_screen.dart';
import '../player/video_player_screen.dart';
import '../youtube/youtube_browser_screen.dart';
import '../main_layout_screen.dart' show scrollBarVisible;
import 'history_screen.dart';

class HomeFeedScreen extends StatefulWidget {
  final Function(int)? onSelectTab;
  const HomeFeedScreen({super.key, this.onSelectTab});

  @override
  State<HomeFeedScreen> createState() => _HomeFeedScreenState();
}

class _HomeFeedScreenState extends State<HomeFeedScreen> {
  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<bool> _headerVisibleNotifier = ValueNotifier<bool>(true);
  double _lastScrollOffset = 0;
  Timer? _scrollStopTimer;

  // ── Public Feed Pinning ──────────────────────────────────────────────────
  final CloudflareApiService _api = CloudflareApiService.instance;
  List<String> _pinnedFeedIds = [];

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadPinnedIds();
  }

  Future<void> _loadPinnedIds() async {
    try {
      final ids = await _api.fetchPinnedIds();
      if (mounted) setState(() => _pinnedFeedIds = ids);
    } catch (_) {}
  }

  void _onScroll() {
    final offset = _scrollController.offset;
    final delta = offset - _lastScrollOffset;
    _lastScrollOffset = offset;

    _scrollStopTimer?.cancel();

    // Hide header + bottom bar when scrolling down, show when scrolling up
    if (delta > 4 && _headerVisibleNotifier.value && offset > 60) {
      _headerVisibleNotifier.value = false;
      scrollBarVisible.value = false;
    } else if (delta < -4 && !_headerVisibleNotifier.value) {
      _headerVisibleNotifier.value = true;
      scrollBarVisible.value = true;
    }

    // Smoothly reappear header & bottom bar when scroll pauses!
    _scrollStopTimer = Timer(const Duration(milliseconds: 300), () {
      if (mounted && !_headerVisibleNotifier.value) {
        _headerVisibleNotifier.value = true;
        scrollBarVisible.value = true;
      }
    });
  }

  void _triggerExtract(BuildContext context, link) async {
    final provider = context.read<LinkProvider>();
    InAppNotification.show(
      context,
      title: "Extracting Stream ⚡",
      message: "Extracting direct MP4 stream URL...",
      type: NotificationType.info,
    );
    final result = await provider.extractMp4ForLink(link);
    if (context.mounted) {
      InAppNotification.show(
        context,
        title: result.success ? "Extraction Complete 🎬" : "Extraction Failed ❌",
        message: result.message,
        type: result.success ? NotificationType.success : NotificationType.error,
      );
    }
  }

  void _openPlayer(BuildContext context, LinkModel link) {
    Navigator.push(
      context,
      VideoPlayerScreen.route(link: link),
    );
  }

  void _openChannel(BuildContext context, ChannelModel channel) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LiveTvPlayerScreen(
          channel: channel,
          channelList: context
              .read<FavouriteChannelsProvider>()
              .favourites,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _scrollStopTimer?.cancel();
    _headerVisibleNotifier.dispose();
    _searchController.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _confirmDeleteLink(BuildContext context, LinkModel item) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          "Delete Uploaded Link?",
          style: TextStyle(color: context.appColors.textPrimary, fontWeight: FontWeight.bold),
        ),
        content: Text(
          "Are you sure you want to delete '${item.title}'? This action cannot be undone.",
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            child: Text("Cancel", style: TextStyle(color: AppColors.textMuted)),
            onPressed: () => Navigator.pop(ctx),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text("Delete", style: TextStyle(color: Colors.white)),
            onPressed: () {
              Navigator.pop(ctx);
              context.read<LinkProvider>().deleteLink(item.id);
              context.read<AlbumProvider>().removeCachedLinkFromAlbums(item.id);
              InAppNotification.show(
                context,
                title: "Link Deleted",
                message: "Link has been deleted from public feed.",
                type: NotificationType.info,
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final authUid = context.select<AuthProvider, String>((a) => a.userModel.uid);
    final isAdmin = context.select<AuthProvider, bool>((a) => a.isAdmin);
    final searchQuery = context.select<LinkProvider, String>((l) => l.searchQuery);
    final selectedCategory = context.select<LinkProvider, String>((l) => l.selectedCategory);
    final publicLinks = context.select<LinkProvider, List<LinkModel>>((l) => l.filteredPublicLinks);
    final history = context.select<LinkProvider, List<LinkModel>>(
      (l) => l.watchHistoryLinks.take(10).toList(),
    );
    final bool isSearchActive =
        searchQuery.isNotEmpty || (_isSearching && _searchController.text.trim().isNotEmpty);

    return PopScope(
      canPop: !_isSearching && searchQuery.isEmpty && _searchController.text.trim().isEmpty,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_isSearching || searchQuery.isNotEmpty || _searchController.text.trim().isNotEmpty) {
          FocusScope.of(context).unfocus();
          setState(() {
            _isSearching = false;
            _searchController.clear();
          });
          context.read<LinkProvider>().setSearchQuery("");
        }
      },
      child: Scaffold(
        backgroundColor: colors.background,
        body: SafeArea(
          child: Stack(
          children: [
            // ── Scrollable Feed ──────────────────────────────────────────
            NotificationListener<ScrollNotification>(
              onNotification: (scrollNotification) {
                if (scrollNotification is ScrollEndNotification) {
                  _scrollStopTimer?.cancel();
                  _scrollStopTimer = Timer(const Duration(milliseconds: 150), () {
                    if (mounted && !_headerVisibleNotifier.value) {
                      _headerVisibleNotifier.value = true;
                      scrollBarVisible.value = true;
                    }
                  });
                }
                return false;
              },
              child: CustomScrollView(
                cacheExtent: 1000.0,
                controller: _scrollController,
                slivers: [
                // Spacer for floating header
                SliverToBoxAdapter(child: SizedBox(height: _isSearching ? 75 : 115)),

                // ── Instagram-Style Story Bar (YouTube & Live TV Channels) ──
                if (!isSearchActive)
                  const SliverToBoxAdapter(
                    child: _InstagramStoryBar(),
                  ),

                // ── Quick Feature Navigation Grid (Albums & My Recent Added) ──
                if (!isSearchActive) ...[
                  SliverToBoxAdapter(
                    child: _HomeNavigationGrid(onSelectTab: widget.onSelectTab),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 4)),
                ],

                // ── Favourite Channels Section (isolated Selector) ─────────
                if (!isSearchActive)
                  Selector<FavouriteChannelsProvider, List<ChannelModel>>(
                    selector: (_, p) => p.favourites,
                    builder: (context, favouriteChannels, _) {
                      if (favouriteChannels.isEmpty) {
                        return const SliverToBoxAdapter(child: SizedBox.shrink());
                      }
                      return SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _SectionHeader(
                              icon: Icons.favorite_rounded,
                              title: "Favourite Channels",
                              subtitle: "${favouriteChannels.length} channels",
                              color: colors.primary,
                            ),
                            SizedBox(
                              height: 110,
                              child: ListView.builder(
                                scrollDirection: Axis.horizontal,
                                padding: const EdgeInsets.only(left: 14, right: 6),
                                itemCount: favouriteChannels.length,
                                itemBuilder: (context, index) {
                                  final ch = favouriteChannels[index];
                                  return _FavChannelCard(
                                    channel: ch,
                                    onTap: () => _openChannel(context, ch),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 6),
                          ],
                        ),
                      );
                    },
                  ),

                // ── History Section ──────────────────────────────────────
                if (!isSearchActive && history.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: _SectionHeader(
                      icon: Icons.history_rounded,
                      title: "Recently Viewed",
                      subtitle: "${history.length} videos",
                      color: colors.primary,
                      onViewAll: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const HistoryScreen(),
                        ),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 168,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.only(left: 14, right: 6),
                        itemCount: history.length,
                        itemBuilder: (context, index) => _HorizontalCard(
                          link: history[index],
                          badge: "WATCH",
                          badgeIcon: Icons.play_arrow_rounded,
                          badgeColor: colors.primary,
                          onTap: () => _openPlayer(context, history[index]),
                        ),
                      ),
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 6)),
                ],

                // ── All Links / Search Results Section Header ─────────────────
                SliverToBoxAdapter(
                  child: _SectionHeader(
                    icon: isSearchActive ? Icons.search_rounded : Icons.public_rounded,
                    title: isSearchActive ? "Search Results" : "Public Feed",
                    subtitle: isSearchActive
                        ? "Showing ${publicLinks.length} items matching '$searchQuery'"
                        : "${publicLinks.length} items • Random Mix",
                    color: colors.primary,
                    actionLabel: isSearchActive ? null : "Shuffle",
                    actionIcon: isSearchActive ? null : Icons.shuffle_rounded,
                    onViewAll: isSearchActive
                        ? null
                        : () {
                            context.read<LinkProvider>().shufflePublicFeed();
                            InAppNotification.show(
                              context,
                              title: "Randomized Feed 🎲",
                              message: "Public Feed shuffled with fresh random links!",
                              type: NotificationType.info,
                            );
                          },
                  ),
                ),

                // ── Public Feed List (Video Links + Public Albums Interspersed) ──
                Selector2<AlbumProvider, LinkProvider, List<AlbumModel>>(
                  selector: (_, albumProv, linkProv) =>
                      albumProv.getFilteredRootPublicAlbums(linkProv.allRawLinks),
                  builder: (context, rawPublicAlbums, _) {
                    if (publicLinks.isEmpty) {
                      return SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        sliver: SliverList(
                          delegate: SliverChildListDelegate(
                            const [
                              SkeletonLinkCard(),
                              SkeletonAlbumCard(),
                              SkeletonLinkCard(),
                              SkeletonLinkCard(),
                            ],
                          ),
                        ),
                      );
                    }

                    // Filter root public albums (excluding sub-albums) by search query if active and deduplicate by ID
                    final Set<String> seenAlbumIds = {};
                    final List<AlbumModel> filteredPublicAlbums = [];
                    for (final album in rawPublicAlbums) {
                      if (!seenAlbumIds.contains(album.id)) {
                        seenAlbumIds.add(album.id);
                        if (searchQuery.isNotEmpty) {
                          final query = searchQuery.toLowerCase();
                          final matches = album.title.toLowerCase().contains(query) ||
                              album.userName.toLowerCase().contains(query) ||
                              album.description.toLowerCase().contains(query);
                          if (matches) filteredPublicAlbums.add(album);
                        } else {
                          filteredPublicAlbums.add(album);
                        }
                      }
                    }

                    // ── Sort: Pinned items bubble to TOP ──────────────────
                    final sortedLinks = [...publicLinks];
                    sortedLinks.sort((a, b) {
                      final aPinned = _pinnedFeedIds.contains(a.id);
                      final bPinned = _pinnedFeedIds.contains(b.id);
                      if (aPinned && !bPinned) return -1;
                      if (!aPinned && bPinned) return 1;
                      if (aPinned && bPinned) {
                        return _pinnedFeedIds.indexOf(a.id).compareTo(_pinnedFeedIds.indexOf(b.id));
                      }
                      return 0;
                    });
                    final sortedAlbums = [...filteredPublicAlbums];
                    sortedAlbums.sort((a, b) {
                      final aPinned = _pinnedFeedIds.contains(a.id);
                      final bPinned = _pinnedFeedIds.contains(b.id);
                      if (aPinned && !bPinned) return -1;
                      if (!aPinned && bPinned) return 1;
                      if (aPinned && bPinned) {
                        return _pinnedFeedIds.indexOf(a.id).compareTo(_pinnedFeedIds.indexOf(b.id));
                      }
                      return 0;
                    });

                    // Build feed entries list (links + albums interspersed)
                    final List<_FeedEntry> feedEntries = [];

                    if (selectedCategory == "Albums") {
                      for (final album in sortedAlbums) {
                        feedEntries.add(_FeedEntry(album: album));
                      }
                    } else {
                      int albumIdx = 0;
                      for (int i = 0; i < sortedLinks.length; i++) {
                        feedEntries.add(_FeedEntry(link: sortedLinks[i]));
                        if ((i + 1) % 4 == 0 && albumIdx < sortedAlbums.length) {
                          feedEntries.add(_FeedEntry(album: sortedAlbums[albumIdx]));
                          albumIdx++;
                        }
                      }
                      if (sortedLinks.isEmpty && sortedAlbums.isNotEmpty) {
                        for (final album in sortedAlbums) {
                          feedEntries.add(_FeedEntry(album: album));
                        }
                      }
                    }

                    if (feedEntries.isEmpty) {
                      return SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.all(40),
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.video_library_outlined,
                                    size: 56, color: colors.textMuted),
                                const SizedBox(height: 14),
                                Text(
                                  "No items available in this category",
                                  style: TextStyle(
                                      color: colors.textSecondary, fontSize: 14),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }

                    return SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final entry = feedEntries[index];
                            Widget child;
                            if (entry.link != null) {
                              final item = entry.link!;
                              final isPinned = _pinnedFeedIds.contains(item.id);
                              final isOwner = item.userId == authUid;
                              child = LinkCard(
                                link: item,
                                isOwner: isOwner,
                                showManagementOptions: isOwner,
                                onExtractTap: () => _triggerExtract(context, item),
                                onEditTap: isOwner ? () => showEditLinkDialog(context, item) : null,
                                onDeleteTap: isOwner ? () => _confirmDeleteLink(context, item) : null,
                                showPublicPinOption: isAdmin,
                                isPublicPinned: isPinned,
                                onTogglePublicPin: isAdmin
                                    ? () => _togglePinFeedItem(context, item.id)
                                    : null,
                              );
                            } else {
                              final album = entry.album!;
                              final isPinned = _pinnedFeedIds.contains(album.id);
                              child = Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: AlbumCard(
                                  album: album,
                                  showPublicPinOption: isAdmin,
                                  isPublicPinned: isPinned,
                                  onTogglePublicPin: isAdmin
                                      ? () => _togglePinFeedItem(context, album.id)
                                      : null,
                                ),
                              );
                            }
                            return _FeedItemAnimator(
                              index: index,
                              child: child,
                            );
                          },
                          childCount: feedEntries.length,
                          addAutomaticKeepAlives: true,
                          addRepaintBoundaries: true,
                        ),
                      ),
                    );
                  },
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 20)),
              ],
            ),
          ),

            // ── Floating Glassmorphic Dynamic Island Header ──────────────
            ValueListenableBuilder<bool>(
              valueListenable: _headerVisibleNotifier,
              builder: (context, isHeaderVisible, child) {
                return AnimatedPositioned(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeInOut,
                  top: isHeaderVisible ? 6 : -140,
                  left: 12,
                  right: 12,
                  child: child!,
                );
              },
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: AppColors.surface.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: AppColors.primaryLight.withValues(alpha: 0.35),
                        width: 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.5),
                          blurRadius: 20,
                          spreadRadius: 1,
                          offset: const Offset(0, 6),
                        ),
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.25),
                          blurRadius: 12,
                          spreadRadius: -2,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Dynamic Animated Header Row (Title vs Styled Search Bar)
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          transitionBuilder: (Widget child, Animation<double> animation) {
                            return FadeTransition(
                              opacity: animation,
                              child: SizeTransition(
                                sizeFactor: animation,
                                axisAlignment: 0.0,
                                child: child,
                              ),
                            );
                          },
                          child: _isSearching
                              ? KeyedSubtree(
                                  key: const ValueKey('search_active'),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 2),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.search_rounded,
                                          color: AppColors.primaryLight,
                                          size: 20,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: TextField(
                                            controller: _searchController,
                                            autofocus: true,
                                            onChanged: (val) {
                                              setState(() {
                                                context.read<LinkProvider>().setSearchQuery(val);
                                              });
                                              if (val.trim().isNotEmpty &&
                                                  _scrollController.hasClients &&
                                                  _scrollController.offset > 0) {
                                                _scrollController.animateTo(
                                                  0,
                                                  duration: const Duration(milliseconds: 250),
                                                  curve: Curves.easeOut,
                                                );
                                              }
                                            },
                                            style: TextStyle(
                                              color: AppColors.textPrimary,
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w500,
                                            ),
                                            decoration: InputDecoration(
                                              hintText: "Search videos, MP4 links, albums...",
                                              hintStyle: TextStyle(
                                                color: AppColors.textMuted,
                                                fontSize: 12.5,
                                              ),
                                              border: InputBorder.none,
                                              enabledBorder: InputBorder.none,
                                              focusedBorder: InputBorder.none,
                                              isDense: true,
                                              contentPadding: EdgeInsets.symmetric(vertical: 6),
                                            ),
                                          ),
                                        ),
                                        if (_searchController.text.isNotEmpty)
                                          GestureDetector(
                                            onTap: () {
                                              _searchController.clear();
                                              context.read<LinkProvider>().setSearchQuery("");
                                              setState(() {});
                                            },
                                            child: Padding(
                                              padding: EdgeInsets.symmetric(horizontal: 6),
                                              child: Icon(
                                                Icons.close_rounded,
                                                color: AppColors.textMuted,
                                                size: 18,
                                              ),
                                            ),
                                          ),
                                        const SizedBox(width: 6),
                                        GestureDetector(
                                          onTap: () {
                                            FocusScope.of(context).unfocus();
                                            setState(() {
                                              _isSearching = false;
                                              _searchController.clear();
                                            });
                                            context.read<LinkProvider>().setSearchQuery("");
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 12, vertical: 5),
                                            decoration: BoxDecoration(
                                              color: AppColors.primary.withValues(alpha: 0.18),
                                              borderRadius: BorderRadius.circular(14),
                                              border: Border.all(
                                                color: AppColors.primaryLight.withValues(alpha: 0.4),
                                              ),
                                            ),
                                            child: Text(
                                              "Cancel",
                                              style: TextStyle(
                                                color: AppColors.primaryLight,
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              : KeyedSubtree(
                                  key: const ValueKey('header_normal'),
                                  child: Row(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(6),
                                        child: Image.asset(
                                          'assets/images/image.png',
                                          width: 26,
                                          height: 26,
                                          fit: BoxFit.contain,
                                        ),
                                      ),
                                      const SizedBox(width: 9),
                                      Text(
                                        AppConstants.appName,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16.5,
                                          letterSpacing: 0.3,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const Spacer(),
                                      GestureDetector(
                                        onTap: () => setState(() => _isSearching = true),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 6),
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: [
                                                AppColors.primary.withValues(alpha: 0.3),
                                                AppColors.primaryLight.withValues(alpha: 0.2),
                                              ],
                                            ),
                                            borderRadius: BorderRadius.circular(18),
                                            border: Border.all(
                                              color: AppColors.primaryLight.withValues(alpha: 0.4),
                                              width: 1,
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Icon(Icons.search_rounded,
                                                  color: AppColors.primaryLight, size: 15),
                                              SizedBox(width: 5),
                                              Text(
                                                "Search",
                                                style: TextStyle(
                                                  color: AppColors.primaryLight,
                                                  fontSize: 12,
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
                        ),

                        if (!_isSearching) ...[
                          const SizedBox(height: 8),

                          // Category Pills
                          SizedBox(
                            height: 34,
                            child: Selector<LinkProvider, String>(
                              selector: (_, p) => p.selectedCategory,
                              builder: (context, selectedCategory, _) =>
                                  ListView.builder(
                                scrollDirection: Axis.horizontal,
                                itemCount: AppConstants.categories.length,
                                itemBuilder: (context, index) {
                                  final cat = AppConstants.categories[index];
                                  final isSelected = selectedCategory == cat;
                                  return GestureDetector(
                                    onTap: () => context
                                        .read<LinkProvider>()
                                        .setCategory(cat),
                                  child: AnimatedContainer(
                                    duration:
                                        const Duration(milliseconds: 180),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 5),
                                    margin: const EdgeInsets.only(right: 6),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? AppColors.primary
                                          : AppColors.background
                                              .withValues(alpha: 0.6),
                                      borderRadius:
                                          BorderRadius.circular(16),
                                      border: Border.all(
                                        color: isSelected
                                            ? AppColors.secondary
                                            : AppColors.glassBorder,
                                        width: isSelected ? 1.4 : 0.8,
                                      ),
                                    ),
                                    child: Center(
                                      child: Text(
                                        cat,
                                        style: TextStyle(
                                          color: isSelected
                                              ? Colors.white
                                              : AppColors.textSecondary,
                                          fontWeight: isSelected
                                              ? FontWeight.bold
                                              : FontWeight.w500,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                            ),
                          ),
                        ],
                      ],
                    ),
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

  void _togglePinFeedItem(BuildContext context, String itemId) async {
    try {
      final updatedPins = await _api.togglePinItem(itemId);
      final isPinned = updatedPins.contains(itemId);
      if (mounted) {
        setState(() => _pinnedFeedIds = updatedPins);
      }
      if (context.mounted) {
        InAppNotification.show(
          context,
          title: isPinned ? "📌 Pinned to Top!" : "Unpinned",
          message: isPinned
              ? "This item will appear at the top of the Public Feed."
              : "Item removed from pinned top.",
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
}

// ── Feed Entry Data Class ────────────────────────────────────────────────────
class _FeedEntry {
  final LinkModel? link;
  final AlbumModel? album;
  _FeedEntry({this.link, this.album}) : assert(link != null || album != null);
}

// ── Staggered Fade+Slide Animation Wrapper ───────────────────────────────────
class _FeedItemAnimator extends StatefulWidget {
  final int index;
  final Widget child;
  const _FeedItemAnimator({required this.index, required this.child});

  @override
  State<_FeedItemAnimator> createState() => _FeedItemAnimatorState();
}

class _FeedItemAnimatorState extends State<_FeedItemAnimator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    final delay = Duration(milliseconds: (widget.index * 55).clamp(0, 400));
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _opacity = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _slide = Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));
    Future.delayed(delay, () {
      if (mounted) _ctrl.forward();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _slide,
        child: widget.child,
      ),
    );
  }
}

// ── Section Header Widget ────────────────────────────────────────────────────
class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback? onViewAll;
  final String? actionLabel;
  final IconData? actionIcon;

  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    this.onViewAll,
    this.actionLabel = "View All",
    this.actionIcon,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.2,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(
                  color: color.withValues(alpha: 0.8),
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const Spacer(),
          if (onViewAll != null && actionLabel != null)
            GestureDetector(
              onTap: onViewAll,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: color.withValues(alpha: 0.35),
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (actionIcon != null) ...[
                      Icon(actionIcon, color: color, size: 12),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      actionLabel!,
                      style: TextStyle(
                        color: color,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (actionIcon == null) ...[
                      const SizedBox(width: 3),
                      Icon(Icons.arrow_forward_ios_rounded, color: color, size: 10),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ── Horizontal Scroll Card Widget ────────────────────────────────────────────
class _HorizontalCard extends StatelessWidget {
  final LinkModel link;
  final String badge;
  final IconData? badgeIcon;
  final Color badgeColor;
  final VoidCallback onTap;

  const _HorizontalCard({
    required this.link,
    required this.badge,
    this.badgeIcon,
    required this.badgeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasThumb = link.thumbnailUrl.isNotEmpty;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 148,
        margin: const EdgeInsets.only(right: 12, bottom: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: AppColors.surface,
          border: Border.all(
            color: badgeColor.withValues(alpha: 0.35),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.4),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
            BoxShadow(
              color: badgeColor.withValues(alpha: 0.22),
              blurRadius: 16,
              spreadRadius: 1,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            children: [
              // 1. Color-Matched Ambient Blur Layer (Side-only for portrait media)
              if (hasThumb)
                Positioned.fill(
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(
                      sigmaX: 30,
                      sigmaY: (link.isPortrait || link.isImage) ? 0.0 : 30.0,
                    ),
                    child: Transform.scale(
                      scaleX: (link.isPortrait || link.isImage) ? 1.6 : 1.4,
                      scaleY: (link.isPortrait || link.isImage) ? 1.0 : 1.4,
                      child: FastNetworkImage(
                        imageUrl: link.thumbnailUrl,
                        fit: (link.isPortrait || link.isImage) ? BoxFit.fitHeight : BoxFit.cover,
                        memCacheWidth: 200,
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
              // 2. Foreground Thumbnail (BoxFit.cover for uniform video card layout)
              Positioned.fill(
                child: hasThumb
                    ? FastNetworkImage(
                        imageUrl: link.thumbnailUrl,
                        fit: BoxFit.cover,
                        memCacheWidth: 400,
                      )
                    : _PlaceholderThumb(color: badgeColor),
              ),

              // 4. Gradient overlay for text readability
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.55),
                        Colors.black.withValues(alpha: 0.9),
                      ],
                      stops: const [0.35, 0.65, 1.0],
                    ),
                  ),
                ),
              ),

              // Top badge
              Positioned(
                top: 8,
                left: 8,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (badgeIcon != null) ...[
                        Icon(
                          badgeIcon,
                          color: Colors.white,
                          size: 10,
                        ),
                        const SizedBox(width: 3),
                      ],
                      Text(
                        badge,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Bottom title
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  child: Text(
                    link.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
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
}

// ── Placeholder Thumbnail ────────────────────────────────────────────────────
class _PlaceholderThumb extends StatelessWidget {
  final Color color;
  const _PlaceholderThumb({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: 0.3),
            AppColors.surface,
          ],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.video_library_rounded,
          color: color.withValues(alpha: 0.5),
          size: 32,
        ),
      ),
    );
  }
}

// ── Favourite Channel Card ────────────────────────────────────────────────────
class _FavChannelCard extends StatelessWidget {
  final ChannelModel channel;
  final VoidCallback onTap;

  const _FavChannelCard({required this.channel, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 92,
        margin: const EdgeInsets.only(right: 10, bottom: 4),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppColors.primary.withValues(alpha: 0.35),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.4),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.18),
              blurRadius: 10,
              spreadRadius: -1,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            children: [
              // Ambient soft glow background
              Positioned(
                top: -10,
                right: -10,
                child: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.primary.withValues(alpha: 0.15),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Channel Logo Container with fast network image
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: AppColors.background.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.glassBorder,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: FastNetworkImage(
                          imageUrl: channel.logoUrl,
                          width: 48,
                          height: 48,
                          memCacheWidth: 100,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    // Name
                    Text(
                      channel.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
              // LIVE Red Status Badge Top Right
              Positioned(
                top: 4,
                right: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: Colors.redAccent,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    "LIVE",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 7,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.4,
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
}

// ── Quick Feature Navigation Grid Widget ──────────────────────────────────────
class _HomeNavigationGrid extends StatelessWidget {
  final Function(int)? onSelectTab;
  const _HomeNavigationGrid({this.onSelectTab});

  @override
  Widget build(BuildContext context) {
    final albumProvider = context.watch<AlbumProvider>();
    final linkProvider = context.watch<LinkProvider>();

    final allAlbumsSet = <String>{
      ...albumProvider.publicAlbums.map((a) => a.id),
      ...albumProvider.userAlbums.map((a) => a.id),
    };
    final userAlbumCount = allAlbumsSet.length;
    final extractedCount = linkProvider.uploadedLinks.isNotEmpty
        ? linkProvider.uploadedLinks.length
        : linkProvider.extractedVideos.length;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.widgets_rounded, color: AppColors.primaryLight, size: 16),
              SizedBox(width: 6),
              Text(
                "Quick Library & Features",
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 14.5,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              // 1. Albums Card
              Expanded(
                child: _BigFeatureCard(
                  title: "Albums",
                  subtitle: "$userAlbumCount Collections",
                  icon: Icons.folder_special_rounded,
                  badgeText: "Public & Private",
                  gradientColors: const [Color(0xFF6D28D9), Color(0xFF4F46E5)],
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AlbumsScreen(),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 10),
              // 2. My Recent Added Card
              Expanded(
                child: _BigFeatureCard(
                  title: "My Recent Added",
                  subtitle: "$extractedCount Extracted",
                  icon: Icons.flash_on_rounded,
                  badgeText: "Direct MP4s",
                  gradientColors: const [Color(0xFF047857), Color(0xFF10B981)],
                  onTap: () {
                    if (onSelectTab != null) {
                      onSelectTab!(1);
                    } else {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ExtractedLinksScreen(),
                        ),
                      );
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BigFeatureCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final String badgeText;
  final List<Color> gradientColors;
  final VoidCallback onTap;

  const _BigFeatureCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.badgeText,
    required this.gradientColors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        height: 105,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            colors: gradientColors,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.22),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: gradientColors.first.withValues(alpha: 0.4),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, color: Colors.white, size: 20),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    badgeText,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.88),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── Instagram-Style Story Bar Component ─────────────────────────────────────
class _InstagramStoryBar extends StatefulWidget {
  const _InstagramStoryBar();

  @override
  State<_InstagramStoryBar> createState() => _InstagramStoryBarState();
}

class _InstagramStoryBarState extends State<_InstagramStoryBar> {
  List<ChannelModel> _storyChannels = [];
  Set<String> _homePinnedChannelNames = {};
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadStoryChannels();
  }

  @override
  void didUpdateWidget(covariant _InstagramStoryBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _loadStoryChannels();
  }

  bool _isIndianChannel(ChannelModel c) {
    final country = c.country.toUpperCase();
    final group = c.groupTitle.toLowerCase();
    if (country == 'IN' || country == 'INDIA' || group == 'india' || group.contains('india')) {
      return true;
    }
    final lang = c.language.toLowerCase();
    return lang == 'hindi' ||
        lang == 'bengali' ||
        lang == 'bangla' ||
        lang == 'tamil' ||
        lang == 'telugu' ||
        lang == 'kannada' ||
        lang == 'malayalam' ||
        lang == 'marathi' ||
        lang == 'gujarati' ||
        lang == 'punjabi' ||
        lang == 'urdu';
  }

  Future<void> _loadStoryChannels() async {
    if (!mounted) return;
    final userId = context.read<AuthProvider>().userModel.uid;
    setState(() => _isLoading = true);
    try {
      final prefs = await SharedPreferences.getInstance();

      if (userId.isNotEmpty) {
        final cloudPins = await IptvService.loadPinnedChannelsFromCloud(userId);
        if (cloudPins.containsKey('pinnedHomeChannels')) {
          await prefs.setStringList('iptv_home_pinned_channels', cloudPins['pinnedHomeChannels']!);
        }
      }

      final homePinnedList = prefs.getStringList('iptv_home_pinned_channels') ?? [];
      final customAdminChannels = await IptvService.loadCustomChannels();

      final channels = await IptvService.fetchChannels();

      final channelMap = <String, ChannelModel>{};
      for (final c in channels) {
        channelMap[c.name.toLowerCase()] = c;
      }
      for (final c in customAdminChannels) {
        channelMap[c.name.toLowerCase()] = c;
      }

      if (!mounted) return;
      final favProvider = context.read<FavouriteChannelsProvider>();
      final favList = favProvider.favourites;

      final List<ChannelModel> finalStoryList = [];
      final Set<String> addedKeys = {};

      // 0. User's Favourite Channels FIRST at ABSOLUTE TOP #1 (Only for this logged-in user!)
      for (final favCh in favList) {
        final key = favCh.name.toLowerCase();
        if (!addedKeys.contains(key)) {
          addedKeys.add(key);
          finalStoryList.add(favCh);
        }
      }

      // 1. Pinned Channels SECOND (LIFO order: Most Recently Pinned FIRST!)
      for (final pinnedName in homePinnedList) {
        final key = pinnedName.toLowerCase();
        if (!addedKeys.contains(key) && channelMap.containsKey(key)) {
          addedKeys.add(key);
          finalStoryList.add(channelMap[key]!);
        }
      }

      // 2. Admin Custom Channels THIRD (Unpinned admin channels)
      for (final adminCh in customAdminChannels) {
        final key = adminCh.name.toLowerCase();
        if (!addedKeys.contains(key)) {
          addedKeys.add(key);
          finalStoryList.add(adminCh);
        }
      }

      // 3. Remaining Server Channels FOURTH (Indian Channels top priority)
      final indianChannels = channels.where((c) => _isIndianChannel(c)).toList();
      final otherChannels = channels.where((c) => !_isIndianChannel(c)).toList();

      for (final ch in [...indianChannels, ...otherChannels]) {
        final key = ch.name.toLowerCase();
        if (!addedKeys.contains(key)) {
          addedKeys.add(key);
          finalStoryList.add(ch);
        }
      }

      if (mounted) {
        setState(() {
          _homePinnedChannelNames = homePinnedList.toSet();
          _storyChannels = finalStoryList.take(25).toList();
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Watch favourite channels provider so story bar updates in real-time on favourite toggle
    context.watch<FavouriteChannelsProvider>();

    return Container(
      height: 98,
      margin: const EdgeInsets.only(bottom: 8),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          // 1. 🔴 YouTube Story Avatar
          _StoryAvatar(
            title: "YouTube",
            icon: Icons.play_arrow_rounded,
            gradientColors: const [Color(0xFFFF0000), Color(0xFFFF4E50)],
            isYouTube: true,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const YouTubeBrowserScreen(),
                ),
              );
            },
          ),

          // 2. 📺 Live TV All Channels Story Avatar
          _StoryAvatar(
            title: "Live TV",
            icon: Icons.live_tv_rounded,
            gradientColors: const [Color(0xFFFF8C00), Color(0xFFFFA500)],
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const LiveTvScreen(),
                ),
              );
              _loadStoryChannels();
            },
          ),

          // 3..N 📡 Channels Story Avatars
          if (_isLoading)
            ...List.generate(
              5,
              (index) => const Padding(
                padding: EdgeInsets.only(right: 12),
                child: Column(
                  children: [
                    ShimmerBox(width: 58, height: 58, borderRadius: 29),
                    SizedBox(height: 6),
                    ShimmerBox(width: 48, height: 10, borderRadius: 5),
                  ],
                ),
              ),
            )
          else
            ..._storyChannels.map((ch) {
              final isPinned = _homePinnedChannelNames.contains(ch.name);
              return _StoryAvatar(
                title: ch.name,
                imageUrl: ch.logoUrl,
                isPinnedToHome: isPinned,
                gradientColors: isPinned
                    ? const [Color(0xFFFFD700), Color(0xFFFF8C00)]
                    : const [
                        Color(0xFFE1306C),
                        Color(0xFFF77737),
                        Color(0xFFFCAF45),
                      ],
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => LiveTvPlayerScreen(
                        channel: ch,
                        channelList: _storyChannels,
                      ),
                    ),
                  );
                },
              );
            }),
        ],
      ),
    );
  }
}

// ── Instagram Story Avatar Item Widget ──────────────────────────────────────
class _StoryAvatar extends StatefulWidget {
  final String title;
  final IconData? icon;
  final String? imageUrl;
  final List<Color> gradientColors;
  final bool isYouTube;
  final bool isPinnedToHome;
  final VoidCallback onTap;

  const _StoryAvatar({
    required this.title,
    this.icon,
    this.imageUrl,
    required this.gradientColors,
    this.isYouTube = false,
    this.isPinnedToHome = false,
    required this.onTap,
  });

  @override
  State<_StoryAvatar> createState() => _StoryAvatarState();
}

class _StoryAvatarState extends State<_StoryAvatar> with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.65, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasImage = widget.imageUrl != null && widget.imageUrl!.trim().isNotEmpty;
    final isLiveTvAll = widget.title == "Live TV";
    final isChannel = !widget.isYouTube && !isLiveTvAll;

    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _isPressed ? 0.92 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: Container(
          width: 76,
          margin: const EdgeInsets.only(right: 10),
          child: Column(
            children: [
              // Instagram-Style Circular Story Ring with Multi-Color Glow
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(2.8),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: widget.gradientColors,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: widget.gradientColors.first.withValues(alpha: 0.45),
                          blurRadius: 10,
                          spreadRadius: 1.5,
                        ),
                      ],
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.background,
                      ),
                      child: CircleAvatar(
                        radius: 27,
                        backgroundColor: widget.isYouTube
                            ? const Color(0xFF1F1F1F)
                            : AppColors.surface,
                        child: widget.isYouTube
                            ? Container(
                                width: 34,
                                height: 24,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFFFF0000), Color(0xFFCC0000)],
                                  ),
                                  borderRadius: BorderRadius.circular(7),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.red.withValues(alpha: 0.5),
                                      blurRadius: 6,
                                    ),
                                  ],
                                ),
                                child: const Center(
                                  child: Icon(
                                    Icons.play_arrow_rounded,
                                    color: Colors.white,
                                    size: 22,
                                  ),
                                ),
                              )
                            : isLiveTvAll
                                ? ClipOval(
                                    child: Container(
                                      color: Colors.white.withValues(alpha: 0.12),
                                      child: Image.asset(
                                        'assets/images/Live_TV.png',
                                        width: 54,
                                        height: 54,
                                        fit: BoxFit.cover,
                                        errorBuilder: (context, error, stackTrace) {
                                          return Container(
                                            width: 38,
                                            height: 38,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              gradient: LinearGradient(
                                                colors: [
                                                  Colors.orange.withValues(alpha: 0.3),
                                                  Colors.deepOrange.withValues(alpha: 0.1),
                                                ],
                                              ),
                                            ),
                                            child: const Icon(
                                              Icons.live_tv_rounded,
                                              color: Colors.orangeAccent,
                                              size: 24,
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  )
                                : hasImage
                                    ? ClipOval(
                                        child: Container(
                                          color: Colors.white.withValues(alpha: 0.12),
                                          child: FastNetworkImage(
                                            imageUrl: widget.imageUrl!,
                                            width: 54,
                                            height: 54,
                                            memCacheWidth: 120,
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                      )
                                    : Icon(
                                        widget.icon ?? Icons.tv_rounded,
                                        color: Colors.orangeAccent,
                                        size: 26,
                                      ),
                      ),
                    ),
                  ),

                  // Top-Right Pulsing LIVE Badge for Live TV channels
                  if (isChannel)
                    Positioned(
                      top: -1,
                      right: -3,
                      child: AnimatedBuilder(
                        animation: _pulseAnimation,
                        builder: (context, child) {
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.redAccent,
                                  Color.lerp(Colors.redAccent, Colors.red[900], _pulseAnimation.value)!,
                                ],
                              ),
                              borderRadius: BorderRadius.circular(6),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.redAccent.withValues(alpha: 0.4 * _pulseAnimation.value),
                                  blurRadius: 6 * _pulseAnimation.value,
                                  spreadRadius: 0.5,
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Opacity(
                                  opacity: _pulseAnimation.value,
                                  child: const Icon(Icons.circle, color: Colors.white, size: 4),
                                ),
                                const SizedBox(width: 2.5),
                                const Text(
                                  "LIVE",
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 7.5,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: widget.isPinnedToHome
                      ? Colors.amberAccent
                      : AppColors.textPrimary,
                  fontSize: 11,
                  fontWeight: widget.isPinnedToHome ? FontWeight.bold : FontWeight.w600,
                  letterSpacing: 0.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}