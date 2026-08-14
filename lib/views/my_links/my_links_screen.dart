import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/link_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/link_provider.dart';
import '../../providers/album_provider.dart';
import '../../utils/constants.dart';
import '../../widgets/link_card.dart';
import '../../widgets/album_card.dart';

class MyLinksScreen extends StatefulWidget {
  final int initialTab;
  const MyLinksScreen({super.key, this.initialTab = 0});

  @override
  State<MyLinksScreen> createState() => _MyLinksScreenState();
}

class _MyLinksScreenState extends State<MyLinksScreen> {
  int _selectedSubTab = 0; // 0: Bookmarked Videos, 1: Bookmarked Albums

  @override
  void initState() {
    super.initState();
    if (widget.initialTab >= 0 && widget.initialTab <= 1) {
      _selectedSubTab = widget.initialTab;
    }
  }

  void _triggerExtract(BuildContext context, LinkModel link) async {
    final provider = context.read<LinkProvider>();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Extracting direct MP4 stream..."),
        duration: Duration(seconds: 2),
      ),
    );
    final result = await provider.extractMp4ForLink(link);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message),
          backgroundColor:
              result.success ? AppColors.primary : AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final linkProvider = context.watch<LinkProvider>();
    final albumProvider = context.watch<AlbumProvider>();
    final currentUserId = context.watch<AuthProvider>().userModel.uid;

    final savedLinks = linkProvider.filteredSavedLinks;
    final bookmarkedAlbums = albumProvider.getBookmarkedAlbums(currentUserId);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                _selectedSubTab == 0
                    ? Icons.bookmark_rounded
                    : Icons.collections_bookmark_rounded,
                color: _selectedSubTab == 0 ? Colors.cyanAccent : Colors.amber,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              _selectedSubTab == 0 ? "Bookmarked Videos" : "Bookmarked Albums",
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 8),

            // ── Sub-Tab Selector (Saved Videos vs Saved Albums) ──
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _buildSubTabTile(
                      index: 0,
                      label: "Videos",
                      count: savedLinks.length,
                      icon: Icons.bookmark_rounded,
                      activeColor: Colors.cyanAccent,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _buildSubTabTile(
                      index: 1,
                      label: "Albums",
                      count: bookmarkedAlbums.length,
                      icon: Icons.collections_bookmark_rounded,
                      activeColor: Colors.amber,
                    ),
                  ),
                ],
              ),
            ),

            // ── Header Info Summary Bar ─────────────────────────────────
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              margin: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              decoration: BoxDecoration(
                color: AppColors.surface.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: AppColors.glassBorder.withValues(alpha: 0.5)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        _selectedSubTab == 0
                            ? Icons.bookmark_border_rounded
                            : Icons.collections_bookmark_rounded,
                        color: _selectedSubTab == 0
                            ? Colors.cyanAccent
                            : Colors.amber,
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _selectedSubTab == 0
                            ? "${savedLinks.length} Bookmarked Videos"
                            : "${bookmarkedAlbums.length} Bookmarked Albums",
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    _selectedSubTab == 0 ? "Saved Videos" : "Saved Albums",
                    style: TextStyle(
                      color: _selectedSubTab == 0
                          ? Colors.cyanAccent
                          : Colors.amber,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),

            // ── Content List ───────────────────────────────────────────
            Expanded(
              child: _selectedSubTab == 0
                  ? (savedLinks.isEmpty
                      ? _buildEmptyState(
                          title: "No Bookmarked Videos",
                          subtitle:
                              "Tap the bookmark icon on any video card in Home tab to save it to your bookmarks.",
                          icon: Icons.bookmark_outline_rounded,
                          color: Colors.cyanAccent,
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.only(
                              left: 16, right: 16, bottom: 90),
                          itemCount: savedLinks.length,
                          itemBuilder: (context, index) {
                            final item = savedLinks[index];
                            return LinkCard(
                              link: item,
                              isOwner: item.userId == currentUserId,
                              onExtractTap: () =>
                                  _triggerExtract(context, item),
                            );
                          },
                        ))
                  : (bookmarkedAlbums.isEmpty
                      ? _buildEmptyState(
                          title: "No Bookmarked Albums",
                          subtitle:
                              "Tap the bookmark icon on any album card in the Albums tab to save it to your bookmarks.",
                          icon: Icons.collections_bookmark_rounded,
                          color: Colors.amber,
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.only(
                              left: 16, right: 16, bottom: 90),
                          itemCount: bookmarkedAlbums.length,
                          itemBuilder: (context, index) {
                            final alb = bookmarkedAlbums[index];
                            return AlbumCard(album: alb, isHorizontal: false);
                          },
                        )),
            ),
          ],
        ),
      ),
    );
  }



  Widget _buildSubTabTile({
    required int index,
    required String label,
    required int count,
    required IconData icon,
    required Color activeColor,
  }) {
    final isSelected = _selectedSubTab == index;

    return GestureDetector(
      onTap: () => setState(() => _selectedSubTab = index),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: isSelected
              ? activeColor.withValues(alpha: 0.18)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected
                ? activeColor.withValues(alpha: 0.45)
                : Colors.transparent,
            width: 1.2,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 15,
              color: isSelected ? activeColor : AppColors.textMuted,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? activeColor : AppColors.textMuted,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                fontSize: 13,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: isSelected ? activeColor : AppColors.surfaceLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                "$count",
                style: TextStyle(
                  color: isSelected ? Colors.black : AppColors.textMuted,
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 44,
                color: color,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
