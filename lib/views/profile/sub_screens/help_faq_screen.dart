import 'package:flutter/material.dart';
import '../../../utils/constants.dart';
import 'feedback_screen.dart';

class HelpFaqScreen extends StatefulWidget {
  const HelpFaqScreen({super.key});

  @override
  State<HelpFaqScreen> createState() => _HelpFaqScreenState();
}

class _HelpFaqScreenState extends State<HelpFaqScreen> {
  String _searchQuery = "";
  String _selectedCategory = "ALL";
  final Map<int, bool> _helpfulFeedback = {};

  final List<Map<String, dynamic>> _faqs = [
    // ── PLAYBACK & PLAYER ───────────────────────────────────────────────────
    {
      "category": "PLAYBACK & PLAYER",
      "icon": Icons.play_circle_fill_rounded,
      "color": AppColors.primaryAccent,
      "question": "How do Playback Speed, Aspect Ratio, & Custom Controls work?",
      "answer":
          "Inside the Video Player, tap the top AppBar actions to adjust your watching experience:\n"
          "• Speed Pill (0.5x - 2.0x): Slow down or fast-forward playback.\n"
          "• Aspect Ratio Toggle (Fit / Cover / Fill): Scale videos to eliminate black bars on modern screen displays.\n"
          "• Equalizer Badge: Indicates currently playing item in playlist view.",
    },
    {
      "category": "PLAYBACK & PLAYER",
      "icon": Icons.play_circle_fill_rounded,
      "color": AppColors.primaryAccent,
      "question": "Why does a video display 'Video Playback Failed - Open in Browser'?",
      "answer":
          "Some third-party websites restrict embedding via CORS header security or DRM restrictions.\n"
          "When in-app player fails to decode the video, tap 'Open in Browser' banner to launch the link directly in your system default web browser.",
    },
    {
      "category": "PLAYBACK & PLAYER",
      "icon": Icons.play_circle_fill_rounded,
      "color": AppColors.primaryAccent,
      "question": "Can I play YouTube links inside the app?",
      "answer":
          "Yes! Any pasted YouTube video or Shorts link automatically launches in our built-in YouTube player with resolution selectors, custom controls, and background playback.",
    },
    {
      "category": "PLAYBACK & PLAYER",
      "icon": Icons.play_circle_fill_rounded,
      "color": AppColors.primaryAccent,
      "question": "How does the In-App Floating Mini-Player work?",
      "answer":
          "When you minimize a video player, it collapses into a floating glass mini-player bar at the bottom. You can continue browsing feed, searching links, or managing albums while video continues playing uninterrupted.",
    },

    // ── STREAM EXTRACTION ───────────────────────────────────────────────────
    {
      "category": "STREAM EXTRACTION",
      "icon": Icons.bolt_rounded,
      "color": Colors.amber,
      "question": "What is MP4 Auto-Stream Extraction?",
      "answer":
          "Our extraction engine parses raw web links containing HTML5 <video> tags, direct MP4 endpoints, or iframe sources.\n"
          "It extracts the direct .mp4 or .m3u8 stream link so you can stream ad-free directly inside our native player.",
    },
    {
      "category": "STREAM EXTRACTION",
      "icon": Icons.bolt_rounded,
      "color": Colors.amber,
      "question": "Why did stream extraction fail for my saved link?",
      "answer":
          "Extraction may fail if:\n"
          "1. The source website requires user login or paywall authentication.\n"
          "2. The video source uses complex obfuscated JavaScript players.\n"
          "3. The video stream was removed by the host server.\n"
          "In such cases, use the 'Open in Browser' button to view the link directly.",
    },
    {
      "category": "STREAM EXTRACTION",
      "icon": Icons.bolt_rounded,
      "color": Colors.amber,
      "question": "Where can I view all extracted stream MP4 URLs?",
      "answer":
          "Navigate to Profile > Content & Storage > My Recent Added (Extracted Links). There you will find a dedicated library of all extracted video streams.",
    },

    // ── LIVE TV & CHANNELS ──────────────────────────────────────────────────
    {
      "category": "LIVE TV & CHANNELS",
      "icon": Icons.live_tv_rounded,
      "color": Colors.redAccent,
      "question": "How do Live TV channels work?",
      "answer":
          "Live TV channels stream live HLS (.m3u8) feeds across News, Sports, Entertainment, Movies & Music categories.\n"
          "You can mark channels as Favourites by tapping the heart icon for quick 1-tap access on your Home Feed.",
    },
    {
      "category": "LIVE TV & CHANNELS",
      "icon": Icons.live_tv_rounded,
      "color": Colors.redAccent,
      "question": "What to do if a Live TV channel is stuck loading or buffering?",
      "answer":
          "Live stream feeds depend on broadcaster availability. If a channel buffers:\n"
          "1. Check your Wi-Fi or mobile data connectivity.\n"
          "2. Tap the Refresh button on the Live TV Player bar.\n"
          "3. Try switching to an alternative channel category.",
    },

    // ── ALBUMS & SAVING ─────────────────────────────────────────────────────
    {
      "category": "ALBUMS & SAVING",
      "icon": Icons.folder_copy_rounded,
      "color": AppColors.secondary,
      "question": "How do I create Albums & add multiple links into them?",
      "answer":
          "Go to the Albums tab > Tap 'Create Album'. Give it a title, icon, and optional 18+ tag.\n"
          "You can then add saved video links or sub-albums into it to organize your personal link collection.",
    },
    {
      "category": "ALBUMS & SAVING",
      "icon": Icons.folder_copy_rounded,
      "color": AppColors.secondary,
      "question": "Who can view my public links in the Public Feed?",
      "answer":
          "When saving a link, if you set visibility to 'Public', it appears on the global Public Feed for all app users.\n"
          "If you set visibility to 'Private', it stays securely locked in your personal library only.",
    },
    {
      "category": "ALBUMS & SAVING",
      "icon": Icons.folder_copy_rounded,
      "color": AppColors.secondary,
      "question": "How do I export my saved link library?",
      "answer":
          "Go to Profile > Data & Storage Management > Export All Links (JSON). You can copy or download your entire database of saved links and metadata for offline backup.",
    },

    // ── 18+ PRIVACY & SAFETY ────────────────────────────────────────────────
    {
      "category": "18+ PRIVACY & SAFETY",
      "icon": Icons.explicit_rounded,
      "color": Colors.orangeAccent,
      "question": "Is original video link URL hidden from non-uploaders for privacy?",
      "answer":
          "YES! For privacy protection, raw original web URLs and copy-link options are strictly restricted to the user who uploaded the link.\n"
          "Other users viewing your public link cannot see or extract the original raw web URL.",
    },
    {
      "category": "18+ PRIVACY & SAFETY",
      "icon": Icons.explicit_rounded,
      "color": Colors.orangeAccent,
      "question": "How do 18+ Adult Content filter options work?",
      "answer":
          "Go to Profile > 18+ Adult Content Settings:\n"
          "• Hide from Public Feed: Hides adult links & albums from the public feed while keeping your private saved links accessible.\n"
          "• Hide from Everywhere: Strict filter that hides adult content completely across Feed, Saved Library & Watch History.",
    },

    // ── ACCOUNT & SECURITY ──────────────────────────────────────────────────
    {
      "category": "ACCOUNT & SECURITY",
      "icon": Icons.shield_rounded,
      "color": const Color(0xFF10B981),
      "question": "How does Guest Account work vs Google Login sync?",
      "answer":
          "Guest mode lets you test all app features instantly without signing in.\n"
          "However, connecting your Google Account ensures your saved links, albums, and watch history are securely backed up to Firebase Cloud for sync across devices.",
    },
    {
      "category": "ACCOUNT & SECURITY",
      "icon": Icons.shield_rounded,
      "color": const Color(0xFF10B981),
      "question": "How do I enable 4-Digit PIN App Lock?",
      "answer":
          "Go to Profile > App Preferences > App Lock & Security. Set a secret 4-digit PIN lock. Once enabled, the app will request your PIN every time you open LinkStream Play.",
    },
  ];

  List<String> get _categories => [
        "ALL",
        "PLAYBACK & PLAYER",
        "STREAM EXTRACTION",
        "LIVE TV & CHANNELS",
        "ALBUMS & SAVING",
        "18+ PRIVACY & SAFETY",
        "ACCOUNT & SECURITY",
      ];

  @override
  Widget build(BuildContext context) {
    final filteredFaqs = _faqs.where((f) {
      final matchesCategory = _selectedCategory == "ALL" || f["category"] == _selectedCategory;
      final q = f["question"]!.toString().toLowerCase();
      final a = f["answer"]!.toString().toLowerCase();
      final query = _searchQuery.toLowerCase().trim();
      final matchesSearch = query.isEmpty || q.contains(query) || a.contains(query);
      return matchesCategory && matchesSearch;
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // ── Floating Glass Header ────────────────────────────────────────
            SliverToBoxAdapter(
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  border: Border(bottom: BorderSide(color: AppColors.glassBorder)),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.arrow_back_rounded, color: AppColors.textPrimary),
                        ),
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.quiz_rounded,
                              color: AppColors.primaryLight, size: 20),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Help & FAQ Hub",
                                style: TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                "Instant answers to common questions & guides",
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
                    const SizedBox(height: 12),

                    // Search Box
                    TextField(
                      onChanged: (val) => setState(() => _searchQuery = val),
                      style: const TextStyle(color: AppColors.textPrimary, fontSize: 13.5),
                      decoration: InputDecoration(
                        hintText: "Search topics, stream extraction, Live TV, 18+ filters...",
                        hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                        prefixIcon: const Icon(Icons.search_rounded, color: AppColors.primaryLight),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded,
                                    color: AppColors.textMuted, size: 18),
                                onPressed: () => setState(() => _searchQuery = ""),
                              )
                            : null,
                        filled: true,
                        fillColor: AppColors.background,
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: AppColors.glassBorder),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: AppColors.primaryLight),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Category Filter Pills
                    SizedBox(
                      height: 34,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: _categories.length,
                        itemBuilder: (context, idx) {
                          final cat = _categories[idx];
                          final isSelected = _selectedCategory == cat;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(
                                cat == "ALL" ? "All Topics (${_faqs.length})" : cat,
                                style: TextStyle(
                                  color: isSelected ? Colors.white : AppColors.textSecondary,
                                  fontSize: 11,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                ),
                              ),
                              selected: isSelected,
                              selectedColor: AppColors.primary,
                              backgroundColor: AppColors.surfaceLight.withValues(alpha: 0.5),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              side: BorderSide(
                                color: isSelected
                                    ? AppColors.primaryLight
                                    : AppColors.glassBorder,
                              ),
                              onSelected: (_) => setState(() => _selectedCategory = cat),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ── FAQ List ────────────────────────────────────────────────────
            if (filteredFaqs.isEmpty)
              SliverFillRemaining(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.find_in_page_outlined, size: 56, color: AppColors.textMuted),
                      const SizedBox(height: 12),
                      Text(
                        "No matching questions found for '$_searchQuery'",
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 13.5),
                      ),
                      const SizedBox(height: 10),
                      TextButton.icon(
                        onPressed: () => setState(() {
                          _searchQuery = "";
                          _selectedCategory = "ALL";
                        }),
                        icon: const Icon(Icons.refresh_rounded, size: 16),
                        label: const Text("Reset Search Filters"),
                      ),
                    ],
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.all(14),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final item = filteredFaqs[index];
                      final isHelpful = _helpfulFeedback[index];

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: (item["color"] as Color).withValues(alpha: 0.35),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: (item["color"] as Color).withValues(alpha: 0.05),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Theme(
                          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                          child: ExpansionTile(
                            tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                            leading: Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: (item["color"] as Color).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                item["icon"] as IconData,
                                color: item["color"] as Color,
                                size: 18,
                              ),
                            ),
                            iconColor: AppColors.primaryLight,
                            collapsedIconColor: AppColors.textMuted,
                            title: Text(
                              item["question"] as String,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.bold,
                                fontSize: 13.5,
                              ),
                            ),
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: AppColors.background.withValues(alpha: 0.7),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: AppColors.glassBorder),
                                      ),
                                      child: Text(
                                        item["answer"] as String,
                                        style: const TextStyle(
                                          color: AppColors.textSecondary,
                                          fontSize: 12.5,
                                          height: 1.45,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 10),

                                    // Was this helpful feedback row
                                    Row(
                                      children: [
                                        const Text(
                                          "Was this helpful?",
                                          style: TextStyle(
                                            color: AppColors.textMuted,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        const Spacer(),
                                        InkWell(
                                          onTap: () => setState(() => _helpfulFeedback[index] = true),
                                          borderRadius: BorderRadius.circular(12),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: isHelpful == true
                                                  ? AppColors.success.withValues(alpha: 0.2)
                                                  : Colors.transparent,
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: Row(
                                              children: [
                                                Icon(
                                                  Icons.thumb_up_rounded,
                                                  size: 13,
                                                  color: isHelpful == true
                                                      ? AppColors.success
                                                      : AppColors.textMuted,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  "Yes",
                                                  style: TextStyle(
                                                    color: isHelpful == true
                                                        ? AppColors.success
                                                        : AppColors.textMuted,
                                                    fontSize: 11,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        InkWell(
                                          onTap: () =>
                                              setState(() => _helpfulFeedback[index] = false),
                                          borderRadius: BorderRadius.circular(12),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: isHelpful == false
                                                  ? AppColors.danger.withValues(alpha: 0.2)
                                                  : Colors.transparent,
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: Row(
                                              children: [
                                                Icon(
                                                  Icons.thumb_down_rounded,
                                                  size: 13,
                                                  color: isHelpful == false
                                                      ? AppColors.danger
                                                      : AppColors.textMuted,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  "No",
                                                  style: TextStyle(
                                                    color: isHelpful == false
                                                        ? AppColors.danger
                                                        : AppColors.textMuted,
                                                    fontSize: 11,
                                                  ),
                                                ),
                                              ],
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
                      );
                    },
                    childCount: filteredFaqs.length,
                  ),
                ),
              ),

            // ── Still Need Help? Support Footer Banner ───────────────────────
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.all(14),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppColors.primary.withValues(alpha: 0.25),
                      AppColors.secondary.withValues(alpha: 0.15),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.primaryLight.withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.support_agent_rounded, color: Colors.white, size: 24),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Still have questions?",
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            "Send feedback or contact support directly",
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const FeedbackScreen(),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text("Support", style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
