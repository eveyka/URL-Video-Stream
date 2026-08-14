import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/link_provider.dart';
import '../../providers/theme_provider.dart';
import '../../utils/constants.dart';
import '../auth/login_screen.dart';

// Sub-screen Imports
import '../../widgets/edit_profile_dialog.dart';
import 'sub_screens/account_details_screen.dart';
import 'sub_screens/extracted_links_screen.dart';
import 'sub_screens/data_storage_screen.dart';
import 'sub_screens/playback_settings_screen.dart';
import 'sub_screens/appearance_settings_screen.dart';
import 'sub_screens/app_lock_settings_screen.dart';
import 'sub_screens/security_screen.dart';
import 'sub_screens/help_faq_screen.dart';
import 'sub_screens/feedback_screen.dart';
import 'sub_screens/about_app_screen.dart';
import '../home/history_screen.dart';
import '../admin/admin_panel_screen.dart';
import '../wallet/wallet_screen.dart';
import '../../providers/wallet_provider.dart';
import '../../providers/album_provider.dart';
import '../../services/playback_settings_service.dart';
import '../main_layout_screen.dart' show scrollBarVisible;

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final ScrollController _scrollController = ScrollController();
  bool _headerVisible = true;
  double _lastScrollOffset = 0;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    final offset = _scrollController.offset;
    final delta = offset - _lastScrollOffset;
    _lastScrollOffset = offset;

    // Hide header when scrolling down, show when scrolling up
    if (delta > 4 && _headerVisible && offset > 40) {
      setState(() => _headerVisible = false);
      scrollBarVisible.value = false;
    } else if (delta < -4 && !_headerVisible) {
      setState(() => _headerVisible = true);
      scrollBarVisible.value = true;
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _handleLogout(BuildContext context) async {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.glassBorder),
        ),
        title: const Text(
          "Sign Out?",
          style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
        ),
        content: const Text(
          "Are you sure you want to sign out of your account?",
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel", style: TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final auth = context.read<AuthProvider>();
              await auth.signOut();
              if (context.mounted) {
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (context) => const LoginScreen()),
                  (route) => false,
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accentPink,
              foregroundColor: Colors.white,
            ),
            child: const Text("Sign Out"),
          ),
        ],
      ),
    );
  }

  void _navigateTo(BuildContext context, Widget screen) {
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => screen,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: animation,
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 140),
        reverseTransitionDuration: const Duration(milliseconds: 120),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final authUser = context.watch<AuthProvider>().userModel;
    final isGuest = context.watch<AuthProvider>().isGuest;
    final uploadedLinks = context.watch<LinkProvider>().uploadedLinks;
    final savedLinks = context.watch<LinkProvider>().savedLinks;
    final watchHistoryLinks = context.watch<LinkProvider>().watchHistoryLinks;

    final extractedCount = uploadedLinks.where((l) => l.isExtracted).length +
        savedLinks.where((l) => l.isExtracted).length;

    return Scaffold(
      backgroundColor: theme.backgroundColor,
      body: SafeArea(
        child: Stack(
          children: [
            // Scrollable Profile Content View
            SingleChildScrollView(
              controller: _scrollController,
              padding: const EdgeInsets.only(
                top: 70, // Offset for top floating header
                left: 16,
                right: 16,
                bottom: 100, // Offset for bottom navigation bar
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 6),

                  // 1. HERO USER PROFILE CARD (Glassmorphic Gradient Box)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          AppColors.surface,
                          AppColors.surfaceLight.withValues(alpha: 0.7),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppColors.glassBorder),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        // Avatar with Edit Badge
                        Stack(
                          alignment: Alignment.bottomRight,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(3.5),
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: [AppColors.primary, AppColors.primaryLight],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                              ),
                              child: CircleAvatar(
                                radius: 40,
                                backgroundColor: AppColors.surface,
                                backgroundImage: authUser.photoUrl.isNotEmpty
                                    ? NetworkImage(authUser.photoUrl)
                                    : null,
                                child: authUser.photoUrl.isEmpty
                                    ? Text(
                                        authUser.displayName.isNotEmpty
                                            ? authUser.displayName[0].toUpperCase()
                                            : "U",
                                        style: const TextStyle(
                                          fontSize: 32,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      )
                                    : null,
                              ),
                            ),
                            GestureDetector(
                              onTap: () => showEditProfileDialog(context),
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryLight,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: AppColors.surface, width: 2.5),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.primary.withValues(alpha: 0.4),
                                      blurRadius: 6,
                                    ),
                                  ],
                                ),
                                child: const Icon(Icons.edit_rounded, size: 14, color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Display Name
                        Text(
                          authUser.displayName.isNotEmpty ? authUser.displayName : "User",
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.2,
                          ),
                        ),
                        const SizedBox(height: 3),

                        // Email
                        Text(
                          authUser.email.isNotEmpty ? authUser.email : "guest@linksaver.app",
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Account Type Badge
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                          decoration: BoxDecoration(
                            color: isGuest
                                ? AppColors.warningYellow.withValues(alpha: 0.15)
                                : AppColors.secondary.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isGuest
                                  ? AppColors.warningYellow.withValues(alpha: 0.5)
                                  : AppColors.secondary.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isGuest ? Icons.error_outline_rounded : Icons.verified_rounded,
                                size: 13,
                                color: isGuest ? AppColors.warningYellow : AppColors.secondary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                isGuest ? "GUEST DEMO ACCOUNT" : "GOOGLE AUTH VERIFIED",
                                style: TextStyle(
                                  color: isGuest ? AppColors.warningYellow : AppColors.secondary,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // 2. STATISTICS GRID (3 Quick Metric Cards)
                  Row(
                    children: [
                      _StatBox(
                        label: "History",
                        value: "${watchHistoryLinks.length}",
                        icon: Icons.history_rounded,
                        color: AppColors.primary,
                        onTap: () => _navigateTo(context, const HistoryScreen()),
                      ),
                      const SizedBox(width: 10),
                      _StatBox(
                        label: "Saved Links",
                        value: "${savedLinks.length}",
                        icon: Icons.bookmark_rounded,
                        color: AppColors.secondary,
                        onTap: () => _navigateTo(context, const ExtractedLinksScreen(mode: 'Saved')),
                      ),
                      const SizedBox(width: 10),
                      _StatBox(
                        label: "Recent Added",
                        value: "$extractedCount",
                        icon: Icons.video_library_rounded,
                        color: AppColors.primaryLight,
                        onTap: () => _navigateTo(context, const ExtractedLinksScreen(mode: 'All')),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // 3. WALLET & EARNINGS QUICK TILE
                  _WalletQuickTile(
                    onTap: () => _navigateTo(context, const WalletScreen()),
                  ),

                  // ADMIN PANEL TILE (Only for Admin Uploader)
                  if (authUser.email.toLowerCase() == 'jupiterbania009@gmail.com') ...[
                    const SizedBox(height: 20),
                    const _SectionHeader(
                      title: "ADMINISTRATION & SYSTEM CONTROL",
                      icon: Icons.shield_rounded,
                    ),
                    const SizedBox(height: 8),
                    _MenuContainer(
                      children: [
                        Builder(
                          builder: (context) {
                            final walletProvider = context.watch<WalletProvider>();
                            final pendingPayouts = walletProvider.allAdminWithdrawals
                                .where((w) => w.status == 'pending')
                                .length;
                            final badgeText = pendingPayouts > 0 ? "🔴 $pendingPayouts PAYOUTS" : "ADMIN";
                            final badgeColor = pendingPayouts > 0 ? Colors.redAccent : Colors.amber;

                            return _MenuItemTile(
                              icon: Icons.admin_panel_settings_rounded,
                              iconColor: Colors.amber,
                              title: "Admin Control Panel",
                              subtitle: "Manage Cloud Storage, system users, links & albums",
                              badgeText: badgeText,
                              badgeColor: badgeColor,
                              onTap: () => _navigateTo(context, const AdminPanelScreen()),
                            );
                          },
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 22),

                  // 4. CATEGORY: ACCOUNT & SECURITY
                  const _SectionHeader(
                    title: "ACCOUNT & SECURITY",
                    icon: Icons.lock_person_rounded,
                  ),
                  const SizedBox(height: 8),
                  _MenuContainer(
                    children: [
                      _MenuItemTile(
                        icon: Icons.person_outline_rounded,
                        iconColor: AppColors.primaryLight,
                        title: "Account Information",
                        subtitle: "View profile details, UID & update display name",
                        onTap: () => _navigateTo(context, const AccountDetailsScreen()),
                      ),
                      const _MenuDivider(),
                      _MenuItemTile(
                        icon: Icons.security_rounded,
                        iconColor: AppColors.secondary,
                        title: "Privacy & Security",
                        subtitle: "Encryption status, security rules & active session",
                        onTap: () => _navigateTo(context, const SecurityScreen()),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // 5. CATEGORY: CONTENT & STORAGE
                  const _SectionHeader(
                    title: "CONTENT & STORAGE",
                    icon: Icons.folder_special_rounded,
                  ),
                  const SizedBox(height: 8),
                  _MenuContainer(
                    children: [
                      _MenuItemTile(
                        icon: Icons.video_library_rounded,
                        iconColor: AppColors.primaryLight,
                        title: "My Recent Added",
                        subtitle: "$extractedCount user added video streams",
                        badgeText: extractedCount > 0 ? "$extractedCount Videos" : null,
                        badgeColor: AppColors.primaryLight,
                        onTap: () => _navigateTo(context, const ExtractedLinksScreen()),
                      ),
                      const _MenuDivider(),
                      _MenuItemTile(
                        icon: Icons.history_rounded,
                        iconColor: AppColors.primary,
                        title: "Watch History",
                        subtitle: "View & manage recently watched video links",
                        onTap: () => _navigateTo(context, const HistoryScreen()),
                      ),
                      const _MenuDivider(),
                      _MenuItemTile(
                        icon: Icons.sd_storage_rounded,
                        iconColor: AppColors.warningYellow,
                        title: "Data & Storage Management",
                        subtitle: "Export saved links (JSON), cache cleanup & backup",
                        onTap: () => _navigateTo(context, const DataStorageScreen()),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // 6. CATEGORY: APP PREFERENCES
                  const _SectionHeader(
                    title: "APP PREFERENCES",
                    icon: Icons.tune_rounded,
                  ),
                  const SizedBox(height: 8),

                  // Dedicated 18+ Adult Content Protection & Filter Card
                  const _AdultContentSafetyCard(),

                  const SizedBox(height: 10),

                  _MenuContainer(
                    children: [
                      _MenuItemTile(
                        icon: Icons.play_circle_fill_rounded,
                        iconColor: AppColors.primaryAccent,
                        title: "Playback & Engine Settings",
                        subtitle: "Default audio language, MP4 scraper & resolution",
                        onTap: () => _navigateTo(context, const PlaybackSettingsScreen()),
                      ),
                      const _MenuDivider(),
                      _MenuItemTile(
                        icon: Icons.palette_outlined,
                        iconColor: AppColors.secondary,
                        title: "Appearance & Theme",
                        subtitle: "Dark modes, accent highlight presets & UI speed",
                        onTap: () => _navigateTo(context, const AppearanceSettingsScreen()),
                      ),
                      const _MenuDivider(),
                      _MenuItemTile(
                        icon: Icons.lock_outline_rounded,
                        iconColor: const Color(0xFF10B981),
                        title: "App Lock & Security",
                        subtitle: "Protect app with 4-digit PIN security lock",
                        onTap: () => _navigateTo(context, const AppLockSettingsScreen()),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // 7. CATEGORY: HELP & ABOUT
                  const _SectionHeader(
                    title: "HELP & ABOUT",
                    icon: Icons.help_outline_rounded,
                  ),
                  const SizedBox(height: 8),
                  _MenuContainer(
                    children: [
                      _MenuItemTile(
                        icon: Icons.quiz_outlined,
                        iconColor: AppColors.secondary,
                        title: "Help & FAQs",
                        subtitle: "Common questions about link saving & video extraction",
                        onTap: () => _navigateTo(context, const HelpFaqScreen()),
                      ),
                      const _MenuDivider(),
                      _MenuItemTile(
                        icon: Icons.rate_review_outlined,
                        iconColor: AppColors.primaryLight,
                        title: "Send Feedback & Issue Report",
                        subtitle: "Report bugs, feature requests or scraper errors",
                        onTap: () => _navigateTo(context, const FeedbackScreen()),
                      ),
                      const _MenuDivider(),
                      _MenuItemTile(
                        icon: Icons.info_outline_rounded,
                        iconColor: AppColors.textSecondary,
                        title: "About LinkStream Play",
                        subtitle: "App version 1.0.0, tech stack & terms",
                        onTap: () => _navigateTo(context, const AboutAppScreen()),
                      ),
                    ],
                  ),

                  const SizedBox(height: 26),

                  // 8. SIGN OUT BUTTON (Outline Pink Card)
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => _handleLogout(context),
                      icon: const Icon(Icons.logout_rounded, size: 18),
                      label: const Text(
                        "Sign Out of Account",
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accentPink.withValues(alpha: 0.12),
                        foregroundColor: AppColors.accentPink,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: const BorderSide(color: AppColors.accentPink, width: 1.2),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),
                ],
              ),
            ),

            // TOP FLOATING GLASS HEADER BAR (Hides on Scroll Down, Shows on Scroll Up)
            AnimatedPositioned(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
              top: _headerVisible ? 8 : -100,
              left: 14,
              right: 14,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: AppColors.surface.withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AppColors.primaryLight.withValues(alpha: 0.35),
                        width: 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.3),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            gradient: AppColors.primaryGradient,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.person_rounded, color: Colors.white, size: 15),
                        ),
                        const SizedBox(width: 10),
                        const Text(
                          "Profile Dashboard",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            letterSpacing: 0.3,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const Spacer(),
                        GestureDetector(
                          onTap: () => _handleLogout(context),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.accentPink.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(14),
                              border:
                                  Border.all(color: AppColors.accentPink.withValues(alpha: 0.4)),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.logout_rounded, color: AppColors.accentPink, size: 13),
                                SizedBox(width: 4),
                                Text(
                                  "Sign Out",
                                  style: TextStyle(
                                    color: AppColors.accentPink,
                                    fontSize: 11.5,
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
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── CUSTOM SECTION HEADER ───────────────────────────────────────────────────
class _SectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;

  const _SectionHeader({
    required this.title,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Row(
        children: [
          Icon(icon, size: 14, color: AppColors.primaryLight),
          const SizedBox(width: 6),
          Text(
            title,
            style: const TextStyle(
              color: AppColors.primaryLight,
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}

// ── MENU CONTAINER TILE CARD GROUP ──────────────────────────────────────────
class _MenuContainer extends StatelessWidget {
  final List<Widget> children;

  const _MenuContainer({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.glassBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(children: children),
    );
  }
}

class _MenuDivider extends StatelessWidget {
  const _MenuDivider();

  @override
  Widget build(BuildContext context) {
    return const Divider(color: AppColors.glassBorder, height: 1, indent: 14, endIndent: 14);
  }
}

// ── MENU ITEM TILE ──────────────────────────────────────────────────────────
class _MenuItemTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String? badgeText;
  final Color? badgeColor;
  final VoidCallback onTap;

  const _MenuItemTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    this.badgeText,
    this.badgeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        splashColor: iconColor.withValues(alpha: 0.12),
        highlightColor: iconColor.withValues(alpha: 0.06),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 20),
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
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (badgeText != null) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                  decoration: BoxDecoration(
                    color: (badgeColor ?? AppColors.primaryLight).withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: (badgeColor ?? AppColors.primaryLight).withValues(alpha: 0.5)),
                  ),
                  child: Text(
                    badgeText!,
                    style: TextStyle(
                      color: badgeColor ?? AppColors.primaryLight,
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 6),
              const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

// ── MENU SWITCH TILE ────────────────────────────────────────────────────────
class _MenuSwitchTile extends StatefulWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final bool initialValue;
  final ValueChanged<bool> onChanged;

  const _MenuSwitchTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.initialValue,
    required this.onChanged,
  });

  @override
  State<_MenuSwitchTile> createState() => _MenuSwitchTileState();
}

class _MenuSwitchTileState extends State<_MenuSwitchTile> {
  late bool _value;

  @override
  void initState() {
    super.initState();
    _value = widget.initialValue;
  }

  @override
  void didUpdateWidget(covariant _MenuSwitchTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialValue != widget.initialValue) {
      _value = widget.initialValue;
    }
  }

  void _toggle() {
    final newValue = !_value;
    setState(() => _value = newValue);
    widget.onChanged(newValue);
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _toggle,
        borderRadius: BorderRadius.circular(16),
        splashColor: widget.iconColor.withValues(alpha: 0.12),
        highlightColor: widget.iconColor.withValues(alpha: 0.06),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: widget.iconColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(widget.icon, color: widget.iconColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.subtitle,
                      style: TextStyle(
                        color: _value ? AppColors.textMuted : Colors.amber.shade300,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _value,
                activeThumbColor: widget.iconColor,
                onChanged: (val) {
                  setState(() => _value = val);
                  widget.onChanged(val);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── STATISTIC BOX CARD ──────────────────────────────────────────────────────
class _StatBox extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _StatBox({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: color.withValues(alpha: 0.35),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.18),
                blurRadius: 14,
                spreadRadius: 0,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(height: 6),
              Text(
                value,
                style: TextStyle(
                  color: color,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── WALLET BANNER TILE ──────────────────────────────────────────────────────
class _WalletQuickTile extends StatelessWidget {
  final VoidCallback onTap;

  const _WalletQuickTile({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final walletProvider = context.watch<WalletProvider>();
    final balance = walletProvider.balance;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF6D28D9), Color(0xFF4F46E5)],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF6D28D9).withValues(alpha: 0.35),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.account_balance_wallet_rounded,
                      color: Colors.white, size: 22),
                ),
                const SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "My Wallet & Earnings",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "Balance: ₹${balance.toStringAsFixed(2)}",
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.amber,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: Colors.amber.withValues(alpha: 0.3),
                    blurRadius: 6,
                  ),
                ],
              ),
              child: const Row(
                children: [
                  Text(
                    "Wallet",
                    style: TextStyle(
                      color: Colors.black,
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(Icons.chevron_right_rounded, color: Colors.black, size: 16),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── DEDICATED 18+ ADULT CONTENT SAFETY CARD ────────────────────────────────
class _AdultContentSafetyCard extends StatefulWidget {
  const _AdultContentSafetyCard();

  @override
  State<_AdultContentSafetyCard> createState() => _AdultContentSafetyCardState();
}

class _AdultContentSafetyCardState extends State<_AdultContentSafetyCard> {
  late bool _filterPublicFeed;
  late bool _hideAllApp;

  @override
  void initState() {
    super.initState();
    _filterPublicFeed = PlaybackSettingsService.filterPublicFeed18Plus;
    _hideAllApp = PlaybackSettingsService.hideAllApp18Plus;
  }

  void _notifyFeed() {
    if (context.mounted) {
      context.read<LinkProvider>().notifyFeedUpdate();
      context.read<AlbumProvider>().notifyFeedUpdate();
      (context as Element).markNeedsBuild();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.glassBorder,
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.shield_rounded,
                    color: Colors.amber,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "18+ Adult Content Settings",
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        "Manage 18+ content filtering options",
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const Divider(color: AppColors.glassBorder, height: 1),

          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                // Option 1: Hide from Public Feed
                InkWell(
                  onTap: () async {
                    final newVal = !_filterPublicFeed;
                    setState(() => _filterPublicFeed = newVal);
                    await PlaybackSettingsService.setFilterPublicFeed18Plus(newVal);
                    _notifyFeed();
                  },
                  borderRadius: BorderRadius.circular(14),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: _filterPublicFeed
                          ? AppColors.primary.withValues(alpha: 0.12)
                          : AppColors.surfaceLight.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _filterPublicFeed
                            ? AppColors.primaryLight.withValues(alpha: 0.5)
                            : AppColors.glassBorder,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _filterPublicFeed ? Icons.public_off_rounded : Icons.public_rounded,
                          size: 22,
                          color: _filterPublicFeed ? AppColors.primaryLight : AppColors.textMuted,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Hide from Public Feed",
                                style: TextStyle(
                                  color: _filterPublicFeed
                                      ? AppColors.textPrimary
                                      : AppColors.textSecondary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                "Hide adult links & albums from Public Feed.",
                                style: TextStyle(
                                  color: AppColors.textMuted,
                                  fontSize: 11,
                                  height: 1.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: _filterPublicFeed,
                          activeThumbColor: AppColors.primaryLight,
                          onChanged: (val) async {
                            setState(() => _filterPublicFeed = val);
                            await PlaybackSettingsService.setFilterPublicFeed18Plus(val);
                            _notifyFeed();
                          },
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 10),

                // Option 2: Hide from Everywhere
                InkWell(
                  onTap: () async {
                    final newVal = !_hideAllApp;
                    setState(() => _hideAllApp = newVal);
                    await PlaybackSettingsService.setHideAllApp18Plus(newVal);
                    _notifyFeed();
                  },
                  borderRadius: BorderRadius.circular(14),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: _hideAllApp
                          ? AppColors.danger.withValues(alpha: 0.12)
                          : AppColors.surfaceLight.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _hideAllApp
                            ? AppColors.danger.withValues(alpha: 0.5)
                            : AppColors.glassBorder,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.block_rounded,
                          size: 22,
                          color: _hideAllApp ? AppColors.danger : AppColors.textMuted,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Hide from Everywhere",
                                style: TextStyle(
                                  color: _hideAllApp
                                      ? AppColors.textPrimary
                                      : AppColors.textSecondary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                "Hide adult content everywhere across Saved, History & Feed.",
                                style: TextStyle(
                                  color: AppColors.textMuted,
                                  fontSize: 11,
                                  height: 1.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: _hideAllApp,
                          activeThumbColor: AppColors.danger,
                          onChanged: (val) async {
                            setState(() => _hideAllApp = val);
                            await PlaybackSettingsService.setHideAllApp18Plus(val);
                            _notifyFeed();
                          },
                        ),
                      ],
                    ),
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
