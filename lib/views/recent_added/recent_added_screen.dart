import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/album_model.dart';
import '../../providers/album_provider.dart';
import '../../utils/constants.dart';
import '../../widgets/album_card.dart';

class RecentAddedScreen extends StatefulWidget {
  const RecentAddedScreen({super.key});

  @override
  State<RecentAddedScreen> createState() => _RecentAddedScreenState();
}

class _RecentAddedScreenState extends State<RecentAddedScreen> {
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    final albumProvider = context.watch<AlbumProvider>();

    // 1. Gather all top-level root albums (Sub-albums remain nested inside parent albums)
    final Set<String> seenAlbumIds = {};
    final List<AlbumModel> recentAlbums = [];
    for (final album in albumProvider.rootAlbums) {
      if (!seenAlbumIds.contains(album.id)) {
        seenAlbumIds.add(album.id);
        recentAlbums.add(album);
      }
    }

    // 2. Sort by newest created timestamp descending (Most Recently Added Albums at TOP)
    recentAlbums.sort((a, b) {
      final cmp = b.createdAt.compareTo(a.createdAt);
      if (cmp != 0) return cmp;
      final aId = int.tryParse(a.id) ?? 0;
      final bId = int.tryParse(b.id) ?? 0;
      return bId.compareTo(aId);
    });

    // 3. Search Filtering
    final filteredAlbums = recentAlbums.where((album) {
      final matchesSearch = _searchQuery.isEmpty ||
          album.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          album.description.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          album.userName.toLowerCase().contains(_searchQuery.toLowerCase());
      return matchesSearch;
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.fiber_new_rounded,
                color: Colors.amber,
                size: 22,
              ),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Recent Added Albums",
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  "Your latest added & bulk upload collections",
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // ── Search Header ──────────────────────────────────
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              color: AppColors.surface.withValues(alpha: 0.5),
              child: Container(
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.cardBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.glassBorder),
                ),
                child: TextField(
                  onChanged: (val) => setState(() => _searchQuery = val.trim()),
                  style: const TextStyle(color: AppColors.textPrimary, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: "Search recent albums by title or creator...",
                    hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 13),
                    prefixIcon: const Icon(Icons.search_rounded,
                        color: AppColors.primaryLight, size: 20),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded,
                                color: AppColors.textMuted, size: 18),
                            onPressed: () => setState(() => _searchQuery = ''),
                          )
                        : null,
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                ),
              ),
            ),

            // ── Main Content List ─────────────────────────────────────
            Expanded(
              child: filteredAlbums.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.collections_bookmark_rounded,
                            size: 64,
                            color: AppColors.textMuted.withValues(alpha: 0.4),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            _searchQuery.isNotEmpty
                                ? "No recent albums found matching filter"
                                : "No recently added albums yet!",
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            "Albums you create or add will appear here automatically.",
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.only(bottom: 100),
                      children: [
                        // ── 1. Horizontal Recent Albums Carousel Section ──────────
                        if (filteredAlbums.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: AppColors.primary.withValues(alpha: 0.2),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: AppColors.primaryLight.withValues(alpha: 0.5)),
                                      ),
                                      child: const Row(
                                        children: [
                                          Icon(Icons.bolt_rounded, color: AppColors.primaryLight, size: 16),
                                          SizedBox(width: 4),
                                          Text(
                                            "RECENT COLLECTIONS",
                                            style: TextStyle(
                                              color: AppColors.primaryLight,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      "(${filteredAlbums.length} Collections)",
                                      style: const TextStyle(
                                        color: AppColors.textMuted,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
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

                          // Horizontal Carousel
                          SizedBox(
                            height: 220,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              itemCount: filteredAlbums.length,
                              itemBuilder: (context, index) {
                                final album = filteredAlbums[index];
                                return Padding(
                                  padding: const EdgeInsets.only(right: 12),
                                  child: AlbumCard(
                                    album: album,
                                    isHorizontal: true,
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // ── 2. All Recent Albums Vertical Section ────────────────
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                "All Recent Albums (${filteredAlbums.length})",
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (_searchQuery.isNotEmpty)
                                GestureDetector(
                                  onTap: () => setState(() {
                                    _searchQuery = '';
                                  }),
                                  child: const Text(
                                    "Reset Search",
                                    style: TextStyle(
                                      color: AppColors.primaryLight,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),

                        // Vertical List Items
                        ...filteredAlbums.map((album) {
                          return Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                            child: AlbumCard(
                              album: album,
                              isHorizontal: false,
                            ),
                          );
                        }),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
