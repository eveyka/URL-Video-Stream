import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../providers/link_provider.dart';
import '../../../providers/album_provider.dart';
import '../../../services/playback_settings_service.dart';
import '../../../utils/constants.dart';

class AdultContentSettingsScreen extends StatefulWidget {
  const AdultContentSettingsScreen({super.key});

  @override
  State<AdultContentSettingsScreen> createState() => _AdultContentSettingsScreenState();
}

class _AdultContentSettingsScreenState extends State<AdultContentSettingsScreen> {
  late bool _filterPublicFeed;
  late bool _hideAllApp;

  @override
  void initState() {
    super.initState();
    _filterPublicFeed = PlaybackSettingsService.filterPublicFeed18Plus;
    _hideAllApp = PlaybackSettingsService.hideAllApp18Plus;
  }

  void _notifyFeed() {
    if (!mounted) return;
    context.read<LinkProvider>().notifyFeedUpdate();
    context.read<AlbumProvider>().notifyFeedUpdate();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Row(
          children: [
            Icon(Icons.eighteen_up_rating_rounded, color: Colors.amber, size: 24),
            SizedBox(width: 8),
            Text(
              "18+ Adult Content Settings",
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── 1. HERO INFORMATION BANNER ──────────────────────────────────
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.amber.withValues(alpha: 0.15),
                    AppColors.surface,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.amber.withValues(alpha: 0.35), width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.amber.withValues(alpha: 0.4)),
                    ),
                    child: const Icon(Icons.shield_rounded, color: Colors.amber, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Content Privacy & Safety Controls",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.2,
                          ),
                        ),
                        SizedBox(height: 5),
                        Text(
                          "Customize how explicit 18+ adult links, videos, and NSFW albums are filtered or hidden across the app.",
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12.5,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ── 2. SECTION: VISIBILITY MODES ──────────────────────────────
            Padding(
              padding: EdgeInsets.only(left: 4),
              child: Row(
                children: [
                  Icon(Icons.tune_rounded, size: 16, color: AppColors.primaryLight),
                  SizedBox(width: 6),
                  Text(
                    "VISIBILITY & FILTER MODES",
                    style: TextStyle(
                      color: AppColors.primaryLight,
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // ── FILTER OPTION 1: Hide from Public Feed ─────────────────────────
            _buildSettingCard(
              title: "Hide from Public Feed",
              subtitle: "Filter adult content out of public exploration",
              icon: _filterPublicFeed ? Icons.public_off_rounded : Icons.public_rounded,
              accentColor: AppColors.primaryLight,
              isActive: _filterPublicFeed,
              onToggle: (val) async {
                setState(() => _filterPublicFeed = val);
                await PlaybackSettingsService.setFilterPublicFeed18Plus(val);
                _notifyFeed();
              },
              detailsList: [
                _DetailPoint(
                  icon: Icons.check_circle_outline_rounded,
                  color: AppColors.success,
                  title: "Jab ON rahega:",
                  desc: "Public Home Feed aur Public Search results me 18+ videos aur adult albums dusre users aur public ke liye hide rahenge.",
                ),
                _DetailPoint(
                  icon: Icons.lock_person_rounded,
                  color: AppColors.primaryLight,
                  title: "Aapka Personal Access:",
                  desc: "Aapke khud ke upload kiye huye ya save kiye huye 18+ videos aapke My Added aur private folders me accessible rahenge.",
                ),
                _DetailPoint(
                  icon: Icons.remove_red_eye_outlined,
                  color: AppColors.warningYellow,
                  title: "Jab OFF rahega:",
                  desc: "18+ content Public Feed par normally mix hokar sabhi users ko visible rahega.",
                ),
              ],
            ),

            const SizedBox(height: 16),

            // ── FILTER OPTION 2: Hide from Everywhere ──────────────────────────
            _buildSettingCard(
              title: "Hide from Everywhere (Strict Family Mode)",
              subtitle: "Completely conceal all 18+ content across the entire app",
              icon: Icons.block_rounded,
              accentColor: AppColors.danger,
              isActive: _hideAllApp,
              onToggle: (val) async {
                setState(() => _hideAllApp = val);
                await PlaybackSettingsService.setHideAllApp18Plus(val);
                _notifyFeed();
              },
              detailsList: [
                _DetailPoint(
                  icon: Icons.block_rounded,
                  color: AppColors.danger,
                  title: "Jab ON rahega (Full Strict Block):",
                  desc: "Poore app me kahi bhi (Home Feed, Search, Saved Links, Watch History, Albums) koi bhi 18+ adult video ya thumbnail show nahi hoga.",
                ),
                _DetailPoint(
                  icon: Icons.family_restroom_rounded,
                  color: AppColors.secondary,
                  title: "Best For Family & Public Places:",
                  desc: "Agar aap app ko public jagah ya friends/family ke samne open karte hain, toh yeh mode sabhi adult content ko 100% invisible rakhta hai.",
                ),
                _DetailPoint(
                  icon: Icons.visibility_off_rounded,
                  color: Colors.amber,
                  title: "Jab OFF rahega:",
                  desc: "Normal visibility rules apply hongi aur 18+ content aapke permitted sections me available rahega.",
                ),
              ],
            ),

            const SizedBox(height: 24),

            // ── 3. SECTION: HOW AUTO-DETECTION WORKS ────────────────────────
            const Padding(
              padding: EdgeInsets.only(left: 4),
              child: Row(
                children: [
                  Icon(Icons.auto_awesome_rounded, size: 16, color: Colors.amber),
                  SizedBox(width: 6),
                  Text(
                    "HOW SMART 18+ DETECTION WORKS",
                    style: TextStyle(
                      color: Colors.amber,
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildDetectionRow(
                    icon: Icons.category_rounded,
                    title: "Category Sniffing",
                    desc: "Links categorized as '18+ / Adult' are automatically tagged and filtered.",
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Divider(color: AppColors.glassBorder, height: 1),
                  ),
                  _buildDetectionRow(
                    icon: Icons.language_rounded,
                    title: "Adult Domain Recognition",
                    desc: "URLs from major adult networks (Pornhub, XVideos, XNXX, etc.) are detected instantly.",
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Divider(color: AppColors.glassBorder, height: 1),
                  ),
                  _buildDetectionRow(
                    icon: Icons.text_fields_rounded,
                    title: "Smart Keyword & Title Matcher",
                    desc: "Explicit titles, descriptions, and tags are analyzed in real-time to protect your feed.",
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ── 4. LIVE SYNC NOTE ──────────────────────────────────────────
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.primaryLight.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.bolt_rounded, color: AppColors.primaryLight, size: 20),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      "Changes take effect immediately across all feeds and screens without requiring an app restart.",
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
    required bool isActive,
    required ValueChanged<bool> onToggle,
    required List<_DetailPoint> detailsList,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isActive ? accentColor.withValues(alpha: 0.6) : AppColors.glassBorder,
          width: isActive ? 1.4 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: isActive ? accentColor.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.15),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row with Switch
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: isActive
                        ? accentColor.withValues(alpha: 0.2)
                        : AppColors.surfaceLight.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    icon,
                    color: isActive ? accentColor : AppColors.textMuted,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: isActive ? Colors.white : AppColors.textSecondary,
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: isActive,
                  activeThumbColor: accentColor,
                  onChanged: onToggle,
                ),
              ],
            ),
          ),

          Divider(color: AppColors.glassBorder, height: 1),

          // Detailed Explanations
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.2),
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
            ),
            child: Column(
              children: detailsList.map((d) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(d.icon, color: d.color, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: RichText(
                          text: TextSpan(
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                              height: 1.35,
                            ),
                            children: [
                              TextSpan(
                                text: "${d.title} ",
                                style: TextStyle(
                                  color: d.color,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              TextSpan(text: d.desc),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetectionRow({
    required IconData icon,
    required String title,
    required String desc,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: Colors.amber.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: Colors.amber, size: 16),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                desc,
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11.5,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DetailPoint {
  final IconData icon;
  final Color color;
  final String title;
  final String desc;

  const _DetailPoint({
    required this.icon,
    required this.color,
    required this.title,
    required this.desc,
  });
}