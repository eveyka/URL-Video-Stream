import 'package:flutter/material.dart';
import '../../../utils/constants.dart';

class AboutAppScreen extends StatelessWidget {
  const AboutAppScreen({super.key});

  void _showPolicyDialog(BuildContext context, String title, String content) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.glassBorder),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.gavel_rounded, color: AppColors.primaryLight, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Text(
              content,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12.5,
                height: 1.5,
              ),
            ),
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text("I Understand"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text("About LinkStream Play"),
        backgroundColor: AppColors.surface,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── HERO BRANDING CARD ──────────────────────────────────────────
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppColors.surface,
                    AppColors.primary.withValues(alpha: 0.12),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.primaryLight.withValues(alpha: 0.35)),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // App Logo Container
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.45),
                          blurRadius: 20,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: Image.asset(
                        'assets/images/image.png',
                        width: 76,
                        height: 76,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            decoration: BoxDecoration(
                              gradient: AppColors.primaryGradient,
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: const Icon(
                              Icons.play_circle_fill_rounded,
                              size: 44,
                              color: Colors.white,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  const Text(
                    AppConstants.appName,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 6),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                              color: AppColors.primaryLight.withValues(alpha: 0.5)),
                        ),
                        child: const Text(
                          "v${AppConstants.appVersion} (Build 101)",
                          style: TextStyle(
                            color: AppColors.primaryAccent,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.success.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.success.withValues(alpha: 0.5)),
                        ),
                        child: const Text(
                          "STABLE RELEASE",
                          style: TextStyle(
                            color: AppColors.success,
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  const Text(
                    "Universal Media Link Saver, Ad-Free Auto MP4 Stream Extractor, & Live TV Station Hub",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ── APP HIGHLIGHTS & CORE FEATURES ───────────────────────────────
            const _SectionTitle(
              title: "APP HIGHLIGHTS & CORE CAPABILITIES",
              icon: Icons.stars_rounded,
            ),
            const SizedBox(height: 8),

            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Column(
                children: const [
                  _FeatureTile(
                    icon: Icons.bolt_rounded,
                    iconColor: Colors.amber,
                    title: "MP4 Auto-Stream Extractor",
                    subtitle:
                        "Parses raw web page links to extract direct HTML5 video source streams.",
                  ),
                  _FeatureDivider(),
                  _FeatureTile(
                    icon: Icons.live_tv_rounded,
                    iconColor: Colors.redAccent,
                    title: "Live TV & IPTV Station Hub",
                    subtitle:
                        "Stream live HLS (.m3u8) feeds across News, Sports, Music & Entertainment.",
                  ),
                  _FeatureDivider(),
                  _FeatureTile(
                    icon: Icons.speed_rounded,
                    iconColor: AppColors.primaryAccent,
                    title: "Custom Player Controls",
                    subtitle:
                        "Adjust playback speed (0.5x-2.0x), aspect ratio fit, & floating mini-player.",
                  ),
                  _FeatureDivider(),
                  _FeatureTile(
                    icon: Icons.folder_copy_rounded,
                    iconColor: AppColors.secondary,
                    title: "Media Albums & Public Sharing",
                    subtitle:
                        "Organize saved video links into custom albums with public/private permissions.",
                  ),
                  _FeatureDivider(),
                  _FeatureTile(
                    icon: Icons.explicit_rounded,
                    iconColor: Colors.orangeAccent,
                    title: "Privacy & 18+ Content Protection",
                    subtitle:
                        "Original URL privacy protection and dual-mode 18+ content safety controls.",
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ── TECH STACK & ARCHITECTURE ───────────────────────────────────
            const _SectionTitle(
              title: "POWERED BY MODERN TECH STACK",
              icon: Icons.code_rounded,
            ),
            const SizedBox(height: 8),

            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: const [
                  _TechBadge(label: "Flutter 3.x", color: AppColors.secondary),
                  _TechBadge(label: "Firebase Auth", color: AppColors.warningYellow),
                  _TechBadge(label: "Cloud Firestore", color: AppColors.warning),
                  _TechBadge(label: "Provider Architecture", color: AppColors.primaryLight),
                  _TechBadge(label: "HTML5 Regex Extractor", color: AppColors.success),
                  _TechBadge(label: "Chewie & Video Player", color: AppColors.accentPink),
                  _TechBadge(label: "Live TV HLS Engine", color: AppColors.primaryAccent),
                  _TechBadge(label: "Cloudflare R2 Storage", color: Colors.cyan),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ── LEGAL & LICENSES ────────────────────────────────────────────
            const _SectionTitle(
              title: "LEGAL & COMPLIANCE",
              icon: Icons.gavel_rounded,
            ),
            const SizedBox(height: 8),

            Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Column(
                children: [
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: AppColors.secondary.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.description_outlined,
                          color: AppColors.secondary, size: 18),
                    ),
                    title: const Text(
                      "Terms of Service",
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: const Text(
                      "User obligations, content ownership & service conditions",
                      style: TextStyle(color: AppColors.textMuted, fontSize: 11),
                    ),
                    trailing:
                        const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted, size: 20),
                    onTap: () {
                      _showPolicyDialog(
                        context,
                        "Terms of Service",
                        "WELCOME TO LINKSTREAM PLAY\n\n"
                        "1. ACCEPTANCE OF TERMS\n"
                        "By downloading, installing, or using LinkStream Play, you agree to be bound by these Terms of Service. If you do not agree to these terms, please do not use the application.\n\n"
                        "2. PURPOSE & SERVICES\n"
                        "LinkStream Play is a personal utility application designed for organizing video bookmarks, creating media albums, managing live stream links, and playing user-provided media streams.\n\n"
                        "3. USER CONTENT RESPONSIBILITY\n"
                        "You are solely responsible for all URLs, video links, albums, and stream contents added, saved, or shared through your account. LinkStream Play does not host, index, store, or distribute copyrighted video media.\n\n"
                        "4. COPYRIGHT & ACCEPTABLE USE\n"
                        "You agree not to use LinkStream Play to save, stream, or distribute unauthorized copyrighted material, pirated content, or links that violate intellectual property rights. You must possess lawful authorization for any links added.\n\n"
                        "5. DISCLAIMER OF WARRANTIES\n"
                        "LinkStream Play is provided on an 'AS IS' and 'AS AVAILABLE' basis without warranties of any kind. We do not guarantee uninterrupted stream playback or third-party web content availability.\n\n"
                        "6. LIMITATION OF LIABILITY\n"
                        "To the maximum extent permitted by law, LinkStream Play developers shall not be liable for any indirect, incidental, or consequential damages resulting from your use of the application.",
                      );
                    },
                  ),
                  const Divider(color: AppColors.glassBorder, height: 1),
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.privacy_tip_outlined,
                          color: AppColors.success, size: 18),
                    ),
                    title: const Text(
                      "Privacy Policy",
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: const Text(
                      "Data collection, encryption & zero third-party tracking",
                      style: TextStyle(color: AppColors.textMuted, fontSize: 11),
                    ),
                    trailing:
                        const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted, size: 20),
                    onTap: () {
                      _showPolicyDialog(
                        context,
                        "Privacy Policy",
                        "PRIVACY POLICY FOR LINKSTREAM PLAY\n\n"
                        "1. INFORMATION WE COLLECT\n"
                        "We collect minimal information required to deliver core functionality, including your account email, saved video links, created album details, and user preferences.\n\n"
                        "2. HOW DATA IS USED\n"
                        "Your data is used solely to synchronize your personal bookmarks, albums, and settings across your signed-in devices using encrypted Firebase services.\n\n"
                        "3. DATA SECURITY & ENCRYPTION\n"
                        "All network communication and database data transmissions are encrypted using standard SSL/TLS protocols to safeguard your information.\n\n"
                        "4. THIRD-PARTY SHARING\n"
                        "We strictly respect your privacy. We NEVER sell, rent, trade, or share your personal data or saved link history with third-party advertisers or brokers.\n\n"
                        "5. USER DATA CONTROL & DELETION\n"
                        "You maintain full control over your data. You can delete individual links, clear watch history, or delete albums anytime directly inside the app.",
                      );
                    },
                  ),
                  const Divider(color: AppColors.glassBorder, height: 1),
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.copyright_rounded, color: Colors.amber, size: 18),
                    ),
                    title: const Text(
                      "DMCA & Copyright Guidelines",
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: const Text(
                      "Intellectual property rights & takedown procedure",
                      style: TextStyle(color: AppColors.textMuted, fontSize: 11),
                    ),
                    trailing:
                        const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted, size: 20),
                    onTap: () {
                      _showPolicyDialog(
                        context,
                        "DMCA & Copyright Policy",
                        "DMCA & INTELLECTUAL PROPERTY COMPLIANCE\n\n"
                        "LinkStream Play respects the intellectual property rights of creators and content owners.\n\n"
                        "• LinkStream Play does not host, stream, or re-transmit any media files directly from its servers.\n"
                        "• All links and stream URLs are user-generated bookmarks pointing to third-party web locations.\n"
                        "• If you believe a link added by a user infringes upon your copyright, please submit a notice to our support team for immediate removal of the public bookmark.",
                      );
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ── FOOTER COPYRIGHT ───────────────────────────────────────────
            Center(
              child: Column(
                children: const [
                  Text(
                    "Designed & Developed with ❤️ for LinkStream Play",
                    style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                  ),
                  SizedBox(height: 4),
                  Text(
                    "© 2026 LinkStream Play • All Rights Reserved",
                    style: TextStyle(color: AppColors.textMuted, fontSize: 10.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

// ── SUB-WIDGETS ─────────────────────────────────────────────────────────────
class _SectionTitle extends StatelessWidget {
  final String title;
  final IconData icon;

  const _SectionTitle({required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: AppColors.primaryLight, size: 16),
        const SizedBox(width: 6),
        Text(
          title,
          style: const TextStyle(
            color: AppColors.primaryLight,
            fontSize: 11.5,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.8,
          ),
        ),
      ],
    );
  }
}

class _FeatureTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;

  const _FeatureTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureDivider extends StatelessWidget {
  const _FeatureDivider();

  @override
  Widget build(BuildContext context) {
    return const Divider(color: AppColors.glassBorder, height: 10);
  }
}

class _TechBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _TechBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
