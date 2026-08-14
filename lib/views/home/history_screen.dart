import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/link_model.dart';
import '../../providers/link_provider.dart';
import '../../services/watch_history_service.dart';
import '../../utils/constants.dart';
import '../../widgets/skeleton_loader.dart';
import '../../widgets/fast_network_image.dart';
import '../player/video_player_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<WatchEntry> _entries = [];
  bool _isLoading = true;

  // Filter States
  String _selectedDayFilter = 'All'; // 'All', 'Today', 'Yesterday', 'This Week', 'Earlier'
  String _selectedTimeFilter = 'All'; // 'All', 'Morning', 'Afternoon', 'Evening', 'Night'

  final List<String> _dayFilters = [
    'All',
    'Today',
    'Yesterday',
    'This Week',
    'Earlier',
  ];

  final List<Map<String, dynamic>> _timeFilters = [
    {'id': 'All', 'label': 'All Times', 'icon': Icons.access_time_rounded, 'color': AppColors.textMuted},
    {'id': 'Morning', 'label': 'Morning 🌅', 'icon': Icons.wb_sunny_rounded, 'color': Colors.amber},
    {'id': 'Afternoon', 'label': 'Afternoon ☀️', 'icon': Icons.wb_sunny_outlined, 'color': Colors.orangeAccent},
    {'id': 'Evening', 'label': 'Evening 🌆', 'icon': Icons.nights_stay_outlined, 'color': Colors.purpleAccent},
    {'id': 'Night', 'label': 'Night 🌙', 'icon': Icons.bedtime_rounded, 'color': Colors.indigoAccent},
  ];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    if (mounted) setState(() => _isLoading = true);

    final provider = context.read<LinkProvider>();
    final fsHistory = provider.watchHistoryLinks;
    final localEntries = await WatchHistoryService.loadDeduped();

    final merged = <String, WatchEntry>{};

    for (final e in localEntries) {
      merged[e.linkId] = e;
    }

    for (final link in fsHistory) {
      merged[link.id] = WatchEntry(
        linkId: link.id,
        watchedAt: link.createdAt,
        title: link.title,
        thumbnailUrl: link.thumbnailUrl,
        originalUrl: link.originalUrl,
        extractedMp4Url: link.extractedMp4Url ?? '',
        category: link.category,
        isPortrait: link.isPortrait,
      );
    }

    // Sort by most recent
    final entries = merged.values.toList()
      ..sort((a, b) => b.watchedAt.compareTo(a.watchedAt));

    if (mounted) {
      setState(() {
        _entries = entries;
        _isLoading = false;
      });
    }
  }

  Future<void> _clearHistory() async {
    final linkProvider = context.read<LinkProvider>();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          "Clear History?",
          style: TextStyle(color: AppColors.textPrimary, fontSize: 16),
        ),
        content: const Text(
          "All watch history will be deleted. This cannot be undone.",
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Cancel",
                style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("Clear",
                style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (confirm == true) {
      if (mounted) {
        setState(() => _isLoading = true);
      }
      await linkProvider.clearFirebaseHistory();
      if (mounted) {
        setState(() {
          _entries = [];
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _deleteEntry(WatchEntry entry) async {
    final linkProvider = context.read<LinkProvider>();
    await linkProvider.deleteWatchHistoryEntry(entry.linkId);
    if (mounted) {
      setState(() {
        _entries.removeWhere((e) => e.linkId == entry.linkId);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Removed from History"),
          backgroundColor: AppColors.surface,
          behavior: SnackBarBehavior.floating,
          duration: Duration(milliseconds: 1500),
        ),
      );
    }
  }

  void _openPlayer(BuildContext context, LinkModel link) {
    Navigator.push(
      context,
      VideoPlayerScreen.route(link: link),
    ).then((_) => _loadHistory());
  }

  /// Returns Time Slot details (Morning, Afternoon, Evening, Night) for a DateTime
  static Map<String, dynamic> getTimeSlot(DateTime dt) {
    final hour = dt.hour;
    if (hour >= 5 && hour < 12) {
      return {
        'id': 'Morning',
        'label': 'Morning',
        'emoji': '🌅',
        'icon': Icons.wb_sunny_rounded,
        'color': Colors.amber,
        'timeRange': '5:00 AM - 12:00 PM',
      };
    } else if (hour >= 12 && hour < 17) {
      return {
        'id': 'Afternoon',
        'label': 'Afternoon',
        'emoji': '☀️',
        'icon': Icons.wb_sunny_outlined,
        'color': Colors.orangeAccent,
        'timeRange': '12:00 PM - 5:00 PM',
      };
    } else if (hour >= 17 && hour < 21) {
      return {
        'id': 'Evening',
        'label': 'Evening',
        'emoji': '🌆',
        'icon': Icons.nights_stay_outlined,
        'color': Colors.purpleAccent,
        'timeRange': '5:00 PM - 9:00 PM',
      };
    } else {
      return {
        'id': 'Night',
        'label': 'Night',
        'emoji': '🌙',
        'icon': Icons.bedtime_rounded,
        'color': Colors.indigoAccent,
        'timeRange': '9:00 PM - 5:00 AM',
      };
    }
  }

  /// Filter entries by Day and Time Slot
  List<WatchEntry> _filterEntries(List<WatchEntry> entries) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final weekStart = today.subtract(Duration(days: today.weekday - 1));

    return entries.where((entry) {
      final date = DateTime(
        entry.watchedAt.year,
        entry.watchedAt.month,
        entry.watchedAt.day,
      );

      // Day filter
      bool matchesDay = true;
      if (_selectedDayFilter == 'Today') {
        matchesDay = (date == today);
      } else if (_selectedDayFilter == 'Yesterday') {
        matchesDay = (date == yesterday);
      } else if (_selectedDayFilter == 'This Week') {
        matchesDay = (date.isAfter(weekStart) || date == weekStart);
      } else if (_selectedDayFilter == 'Earlier') {
        matchesDay = date.isBefore(weekStart);
      }

      // Time filter
      bool matchesTime = true;
      if (_selectedTimeFilter != 'All') {
        final slot = getTimeSlot(entry.watchedAt);
        matchesTime = (slot['id'] == _selectedTimeFilter);
      }

      return matchesDay && matchesTime;
    }).toList();
  }

  /// Groups entries by Day, and inside each Day by Time Slot
  Map<String, Map<String, List<WatchEntry>>> _groupEntriesHierarchical(
      List<WatchEntry> entries) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final weekStart = today.subtract(Duration(days: today.weekday - 1));

    final Map<String, Map<String, List<WatchEntry>>> hierarchicalGroups = {};

    for (final entry in entries) {
      final date = DateTime(
        entry.watchedAt.year,
        entry.watchedAt.month,
        entry.watchedAt.day,
      );

      String dayCategory;
      if (date == today) {
        dayCategory = 'Today';
      } else if (date == yesterday) {
        dayCategory = 'Yesterday';
      } else if (date.isAfter(weekStart) || date == weekStart) {
        dayCategory = 'This Week';
      } else {
        dayCategory = 'Earlier';
      }

      final slot = getTimeSlot(entry.watchedAt);
      final timeSlotName = "${slot['emoji']} ${slot['label']} (${slot['timeRange']})";

      hierarchicalGroups.putIfAbsent(dayCategory, () => {});
      hierarchicalGroups[dayCategory]!.putIfAbsent(timeSlotName, () => []);
      hierarchicalGroups[dayCategory]![timeSlotName]!.add(entry);
    }

    return hierarchicalGroups;
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour;
    final m = dt.minute.toString().padLeft(2, '0');
    final period = h >= 12 ? 'PM' : 'AM';
    final hour = h % 12 == 0 ? 12 : h % 12;
    return '$hour:$m $period';
  }

  String _formatDate(DateTime dt) {
    const months = [
      '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${months[dt.month]} ${dt.day}';
  }

  @override
  Widget build(BuildContext context) {
    final allLinks = [
      ...context.watch<LinkProvider>().publicLinks,
      ...context.watch<LinkProvider>().uploadedLinks,
    ];

    final linkMap = {for (final l in allLinks) l.id: l};
    final validEntries = _entries.where((e) {
      final hasLink = linkMap.containsKey(e.linkId);
      final hasMetadata = e.title.isNotEmpty || e.originalUrl.isNotEmpty;
      return hasLink || hasMetadata;
    }).toList();
    final filteredEntries = _filterEntries(validEntries);
    final groupedData = _groupEntriesHierarchical(filteredEntries);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: AppColors.textPrimary, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.history_rounded,
                  color: AppColors.primary, size: 16),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Watch History",
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  "${filteredEntries.length} of ${validEntries.length} videos",
                  style: TextStyle(
                    color: AppColors.primary.withValues(alpha: 0.85),
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          if (validEntries.isNotEmpty)
            TextButton.icon(
              onPressed: _clearHistory,
              icon: const Icon(Icons.delete_sweep_rounded,
                  color: AppColors.danger, size: 20),
              label: const Text(
                "Clear All",
                style: TextStyle(
                  color: AppColors.danger,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.glassBorder),
        ),
      ),
      body: _isLoading
          ? ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              itemCount: 5,
              itemBuilder: (context, index) => const SkeletonLinkCard(),
            )
          : validEntries.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.history_rounded,
                          size: 52,
                          color: AppColors.primary.withValues(alpha: 0.3)),
                      const SizedBox(height: 14),
                      const Text(
                        "No watch history yet",
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        "Play a video to see it here",
                        style: TextStyle(
                            color: AppColors.textMuted, fontSize: 12),
                      ),
                    ],
                  ),
                )
              : Column(
                  children: [
                    // ── Filter Section ─────────────────────────────────────
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.surface.withValues(alpha: 0.5),
                        border: const Border(
                          bottom: BorderSide(color: AppColors.glassBorder, width: 0.5),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 1. Day Filter Row
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: Row(
                              children: _dayFilters.map((day) {
                                final isSelected = _selectedDayFilter == day;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: FilterChip(
                                    label: Text(day),
                                    selected: isSelected,
                                    onSelected: (selected) {
                                      setState(() => _selectedDayFilter = day);
                                    },
                                    selectedColor: AppColors.primary,
                                    backgroundColor: AppColors.surface,
                                    labelStyle: TextStyle(
                                      color: isSelected
                                          ? Colors.white
                                          : AppColors.textSecondary,
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                      fontSize: 12,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 2),
                                    side: BorderSide(
                                      color: isSelected
                                          ? AppColors.primaryLight
                                          : AppColors.glassBorder,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),

                          const SizedBox(height: 6),

                          // 2. Time Slot Filter Row (Morning, Afternoon, Evening, Night)
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: Row(
                              children: _timeFilters.map((tf) {
                                final isSelected = _selectedTimeFilter == tf['id'];
                                final IconData icon = tf['icon'];
                                final Color color = tf['color'];
                                return Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ChoiceChip(
                                    avatar: Icon(
                                      icon,
                                      size: 14,
                                      color: isSelected ? Colors.white : color,
                                    ),
                                    label: Text(tf['label']),
                                    selected: isSelected,
                                    onSelected: (selected) {
                                      if (selected) {
                                        setState(() => _selectedTimeFilter = tf['id']);
                                      }
                                    },
                                    selectedColor: AppColors.primaryLight,
                                    backgroundColor: AppColors.surface,
                                    labelStyle: TextStyle(
                                      color: isSelected
                                          ? Colors.white
                                          : AppColors.textSecondary,
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                      fontSize: 11.5,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    side: BorderSide(
                                      color: isSelected
                                          ? AppColors.primaryLight
                                          : AppColors.glassBorder,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // ── History List ───────────────────────────────────────
                    Expanded(
                      child: filteredEntries.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.filter_alt_off_rounded,
                                      size: 42, color: AppColors.textMuted),
                                  const SizedBox(height: 10),
                                  Text(
                                    "No history found for $_selectedDayFilter / $_selectedTimeFilter",
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  TextButton.icon(
                                    onPressed: () {
                                      setState(() {
                                        _selectedDayFilter = 'All';
                                        _selectedTimeFilter = 'All';
                                      });
                                    },
                                    icon: const Icon(Icons.refresh_rounded, size: 16),
                                    label: const Text("Reset Filters"),
                                    style: TextButton.styleFrom(
                                        foregroundColor: AppColors.primaryLight),
                                  ),
                                ],
                              ),
                            )
                          : RefreshIndicator(
                              onRefresh: _loadHistory,
                              color: AppColors.primary,
                              child: ListView(
                                padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
                                children: [
                                  for (final dayGroup in groupedData.entries) ...[
                                    // ── Day Group Header ─────────────────
                                    Padding(
                                      padding: const EdgeInsets.only(
                                          top: 12, bottom: 6),
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.calendar_today_rounded,
                                            size: 13,
                                            color: AppColors.primaryLight,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            dayGroup.key,
                                            style: const TextStyle(
                                              color: AppColors.textPrimary,
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 0.3,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Divider(
                                              color: AppColors.glassBorder,
                                              height: 1,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),

                                    // ── Time Slot Sub-Groups ────────────
                                    for (final timeGroup in dayGroup.value.entries) ...[
                                      Padding(
                                        padding: const EdgeInsets.only(
                                            left: 6, top: 6, bottom: 6),
                                        child: Row(
                                          children: [
                                            Text(
                                              timeGroup.key,
                                              style: TextStyle(
                                                color: AppColors.primaryAccent
                                                    .withValues(alpha: 0.9),
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                  horizontal: 6, vertical: 1),
                                              decoration: BoxDecoration(
                                                color: AppColors.primary
                                                    .withValues(alpha: 0.15),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Text(
                                                "${timeGroup.value.length}",
                                                style: const TextStyle(
                                                  color: AppColors.primaryLight,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),

                                      // ── History Entries ────────────────
                                      for (final entry in timeGroup.value)
                                        Builder(builder: (context) {
                                          LinkModel? link = linkMap[entry.linkId];
                                          if (link == null && (entry.title.isNotEmpty || entry.originalUrl.isNotEmpty)) {
                                            link = entry.toLinkModel();
                                          }
                                          if (link == null) {
                                            return const SizedBox.shrink();
                                          }
                                          return _HistoryCard(
                                            link: link,
                                            entry: entry,
                                            formatTime: _formatTime,
                                            formatDate: _formatDate,
                                            showDate: dayGroup.key == 'This Week' ||
                                                dayGroup.key == 'Earlier',
                                            onTap: () => _openPlayer(context, link!),
                                            onDelete: () => _deleteEntry(entry),
                                          );
                                        }),
                                    ],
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

// ── History Card ──────────────────────────────────────────────────────────────
class _HistoryCard extends StatelessWidget {
  final LinkModel link;
  final WatchEntry entry;
  final String Function(DateTime) formatTime;
  final String Function(DateTime) formatDate;
  final bool showDate;
  final VoidCallback onTap;

  final VoidCallback onDelete;

  const _HistoryCard({
    required this.link,
    required this.entry,
    required this.formatTime,
    required this.formatDate,
    required this.showDate,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final timeStr = showDate
        ? '${formatDate(entry.watchedAt)}, ${formatTime(entry.watchedAt)}'
        : formatTime(entry.watchedAt);

    final timeSlot = _HistoryScreenState.getTimeSlot(entry.watchedAt);
    final String timeEmoji = timeSlot['emoji'];
    final String timeLabel = timeSlot['label'];
    final Color slotColor = timeSlot['color'];

    return RepaintBoundary(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.glassBorder, width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            // Thumbnail
            ClipRRect(
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(14),
                bottomLeft: Radius.circular(14),
              ),
              child: SizedBox(
                width: 104,
                height: 76,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    FastNetworkImage(
                      imageUrl: link.thumbnailUrl,
                      fit: BoxFit.cover,
                      memCacheWidth: 300,
                    ),
                          // Red Progress Line Overlay
                          if (entry.positionMs > 2000)
                            Positioned(
                              bottom: 0,
                              left: 0,
                              right: 0,
                              child: Container(
                                height: 3.5,
                                color: Colors.black45,
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: FractionallySizedBox(
                                    widthFactor: (entry.watchProgressPercentage > 0 ? (entry.watchProgressPercentage / 100.0) : 0.35).clamp(0.04, 1.0),
                                    child: Container(
                                      decoration: const BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [Color(0xFFFF1744), Color(0xFFFF5252)],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                    ],
                  ),
                ),
              ),

            // Info
            Expanded(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      link.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.access_time_rounded,
                            size: 11,
                            color: AppColors.textMuted),
                        const SizedBox(width: 4),
                        Text(
                          timeStr,
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 10.5,
                          ),
                        ),
                        const SizedBox(width: 6),
                        // Time Slot Pill (Morning, Afternoon, Evening, Night)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: slotColor.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                                color: slotColor.withValues(alpha: 0.4),
                                width: 0.8),
                          ),
                          child: Text(
                            "$timeEmoji $timeLabel",
                            style: TextStyle(
                              color: slotColor,
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (entry.positionMs > 2000) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: Colors.redAccent.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.redAccent.withValues(alpha: 0.5), width: 0.8),
                            ),
                            child: Text(
                              entry.totalDurationMs > 0
                                  ? "${entry.watchProgressPercentage.round()}% Watched"
                                  : "▶ ${(entry.positionMs ~/ 60000)}:${((entry.positionMs ~/ 1000) % 60).toString().padLeft(2, '0')}",
                              style: const TextStyle(
                                color: Colors.redAccent,
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          link.isPublic
                              ? Icons.public_rounded
                              : Icons.lock_rounded,
                          size: 11,
                          color: AppColors.primary.withValues(alpha: 0.7),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          link.isPublic ? "Public" : "Private",
                          style: TextStyle(
                            color: AppColors.primary.withValues(alpha: 0.7),
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (link.isExtracted) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              "MP4",
                              style: TextStyle(
                                color: AppColors.primary,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // Delete Button & Arrow
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: AppColors.textMuted, size: 18),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  onPressed: onDelete,
                  tooltip: "Remove from History",
                ),
                const Padding(
                  padding: EdgeInsets.only(right: 10),
                  child: Icon(Icons.chevron_right_rounded,
                      color: AppColors.textMuted, size: 20),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
}
