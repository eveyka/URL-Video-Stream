import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../utils/constants.dart';

class SecurityScreen extends StatelessWidget {
  const SecurityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final isGuest = auth.isGuest;
    final user = auth.userModel;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text("Privacy & Security"),
        backgroundColor: AppColors.surface,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status Header Banner
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppColors.successGreen.withValues(alpha: 0.15),
                    AppColors.surface,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(AppConstants.borderRadius),
                border: Border.all(color: AppColors.successGreen.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: const BoxDecoration(
                      color: AppColors.successGreen,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.shield_rounded, color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Account Security Active",
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          "Your data is protected by Firestore Rules & Local Storage Keying",
                          style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),
            const Text(
              "ACTIVE SESSION DETAILS",
              style: TextStyle(
                color: AppColors.primaryAccent,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 10),

            Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppConstants.borderRadius),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.phonelink_setup_rounded, color: AppColors.secondary),
                    title: const Text("Current Session", style: TextStyle(color: AppColors.textPrimary)),
                    subtitle: const Text("Active on this Mobile Device", style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.successGreen.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        "ONLINE",
                        style: TextStyle(color: AppColors.successGreen, fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const Divider(color: AppColors.glassBorder, height: 1),
                  ListTile(
                    leading: const Icon(Icons.badge_rounded, color: AppColors.primaryLight),
                    title: const Text("Auth Provider", style: TextStyle(color: AppColors.textPrimary)),
                    subtitle: Text(
                      isGuest ? "Guest Anonymous Mode" : "Google OAuth 2.0 (${user.email})",
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),
            const Text(
              "DATA PRIVACY GUARANTEES",
              style: TextStyle(
                color: AppColors.primaryAccent,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 10),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppConstants.borderRadius),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Column(
                children: const [
                  _SecurityFeatureTile(
                    icon: Icons.lock_outline_rounded,
                    title: "User Data Isolation",
                    description: "Your saved links and history are tied strictly to your unique account ID.",
                  ),
                  SizedBox(height: 12),
                  _SecurityFeatureTile(
                    icon: Icons.no_encryption_outlined,
                    title: "No Third-Party Tracking",
                    description: "We do not sell or track your browsing URLs or direct media streams.",
                  ),
                  SizedBox(height: 12),
                  _SecurityFeatureTile(
                    icon: Icons.cloud_done_rounded,
                    title: "Secure Cloud Storage",
                    description: "Links are synced securely over HTTPS with SSL/TLS 1.3 encryption.",
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SecurityFeatureTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;

  const _SecurityFeatureTile({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.secondary, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 2),
              Text(description, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
            ],
          ),
        ),
      ],
    );
  }
}
