import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../providers/app_lock_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../widgets/in_app_notification.dart';
import '../../auth/app_lock_screen.dart';

class AppLockSettingsScreen extends StatelessWidget {
  const AppLockSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final lockProvider = context.watch<AppLockProvider>();
    final colors = context.appColors;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        title: Text(
          "App Lock & Security",
          style: TextStyle(fontWeight: FontWeight.bold, color: colors.textPrimary),
        ),
        backgroundColor: colors.surface,
        iconTheme: IconThemeData(color: colors.textPrimary),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status Header Banner
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                  colors: lockProvider.isLockEnabled
                      ? [
                          const Color(0xFF059669).withValues(alpha: 0.25),
                          const Color(0xFF10B981).withValues(alpha: 0.1),
                        ]
                      : [
                          colors.surfaceLight.withValues(alpha: 0.35),
                          colors.surface.withValues(alpha: 0.2),
                        ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(
                  color: lockProvider.isLockEnabled
                      ? const Color(0xFF10B981).withValues(alpha: 0.4)
                      : colors.glassBorder,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: lockProvider.isLockEnabled
                          ? const Color(0xFF10B981).withValues(alpha: 0.2)
                          : colors.surfaceLight.withValues(alpha: 0.5),
                    ),
                    child: Icon(
                      lockProvider.isLockEnabled
                          ? Icons.security_rounded
                          : Icons.lock_open_rounded,
                      color: lockProvider.isLockEnabled
                          ? const Color(0xFF10B981)
                          : colors.textMuted,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          lockProvider.isLockEnabled
                              ? "App Lock Enabled"
                              : "App Lock Disabled",
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          lockProvider.isLockEnabled
                              ? "LinkStream is protected with 4-digit PIN security."
                              : "Enable App Lock to require PIN on app launch.",
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            Text(
              "SECURITY SETTINGS",
              style: TextStyle(
                color: colors.primaryAccent,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 10),

            // Settings Options List
            Container(
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.glassBorder),
              ),
              child: Column(
                children: [
                  SwitchListTile(
                    activeThumbColor: const Color(0xFF10B981),
                    value: lockProvider.isLockEnabled,
                    title: Text(
                      "Enable App Lock PIN",
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      "Require 4-digit PIN when opening app",
                      style: TextStyle(color: colors.textMuted, fontSize: 12),
                    ),
                    onChanged: (bool value) async {
                      if (value) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AppLockScreen(mode: AppLockMode.setup),
                          ),
                        );
                      } else {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AppLockScreen(mode: AppLockMode.disable),
                          ),
                        );
                      }
                    },
                  ),

                  if (lockProvider.isLockEnabled) ...[
                    Divider(color: colors.glassBorder, height: 1),

                    SwitchListTile(
                      activeThumbColor: const Color(0xFF10B981),
                      secondary: Icon(Icons.fingerprint_rounded, color: colors.primaryLight),
                      value: lockProvider.isBiometricEnabled,
                      title: Text(
                        "Unlock with Fingerprint",
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        lockProvider.canCheckBiometrics
                            ? "Use phone fingerprint sensor to unlock"
                            : "Fingerprint sensor not available on device",
                        style: TextStyle(color: colors.textMuted, fontSize: 12),
                      ),
                      onChanged: lockProvider.canCheckBiometrics
                          ? (bool value) async {
                              if (value) {
                                final verified = await lockProvider.authenticateWithBiometrics();
                                if (verified) {
                                  await lockProvider.setBiometricEnabled(true);
                                } else if (context.mounted) {
                                  InAppNotification.show(
                                    context,
                                    title: "Biometric Failed",
                                    message: "Fingerprint verification failed or canceled.",
                                    type: NotificationType.error,
                                  );
                                }
                              } else {
                                await lockProvider.setBiometricEnabled(false);
                              }
                            }
                          : null,
                    ),

                    Divider(color: colors.glassBorder, height: 1),

                    SwitchListTile(
                      activeThumbColor: const Color(0xFF10B981),
                      secondary: const Icon(Icons.visibility_off_rounded, color: Color(0xFF60A5FA)),
                      value: lockProvider.isBlackScreenOnMinimize,
                      title: Text(
                        "Black Screen on Minimize",
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        lockProvider.isBlackScreenOnMinimize
                            ? "Solid black screen in Recent Apps / App Switcher (Private)"
                            : "Normal app preview visible when minimized",
                        style: TextStyle(color: colors.textMuted, fontSize: 12),
                      ),
                      onChanged: (bool value) async {
                        await lockProvider.setBlackScreenOnMinimize(value);
                      },
                    ),

                    Divider(color: colors.glassBorder, height: 1),

                    ListTile(
                      leading: Icon(Icons.timer_rounded, color: colors.primaryLight),
                      title: Text(
                        "Auto-Lock Delay Timer",
                        style: TextStyle(color: colors.textPrimary, fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        lockProvider.lockDelayText,
                        style: TextStyle(color: colors.primaryAccent, fontSize: 12, fontWeight: FontWeight.w500),
                      ),
                      trailing: Icon(Icons.chevron_right_rounded, color: colors.textMuted),
                      onTap: () => _showLockDelayPicker(context, lockProvider),
                    ),

                    Divider(color: colors.glassBorder, height: 1),

                    ListTile(
                      leading: const Icon(Icons.password_rounded, color: Colors.amber),
                      title: Text(
                        "Change Security PIN",
                        style: TextStyle(color: colors.textPrimary, fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        "Set a new 4-digit security PIN",
                        style: TextStyle(color: colors.textMuted, fontSize: 12),
                      ),
                      trailing: Icon(Icons.chevron_right_rounded, color: colors.textMuted),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AppLockScreen(mode: AppLockMode.change),
                          ),
                        );
                      },
                    ),

                    Divider(color: colors.glassBorder, height: 1),

                    ListTile(
                      leading: const Icon(Icons.lock_rounded, color: Color(0xFFEC4899)),
                      title: Text(
                        "Lock App Now",
                        style: TextStyle(color: colors.textPrimary, fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        "Immediately lock screen to test unlock",
                        style: TextStyle(color: colors.textMuted, fontSize: 12),
                      ),
                      trailing: Icon(Icons.chevron_right_rounded, color: colors.textMuted),
                      onTap: () {
                        Navigator.pop(context);
                        lockProvider.lockApp();
                      },
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showLockDelayPicker(BuildContext context, AppLockProvider lockProvider) {
    final colors = context.appColors;
    final options = [
      {'label': '⚡ Instant (Immediately on minimize)', 'seconds': 0, 'desc': 'Locks instantly as soon as app goes to background'},
      {'label': '⏱️ 1 Second after minimize', 'seconds': 1, 'desc': 'Locks 1 second after minimizing'},
      {'label': '⏱️ 2 Seconds after minimize', 'seconds': 2, 'desc': 'Locks 2 seconds after minimizing'},
      {'label': '⏱️ 3 Seconds after minimize', 'seconds': 3, 'desc': 'Locks 3 seconds after minimizing'},
      {'label': '⏱️ 5 Seconds after minimize', 'seconds': 5, 'desc': 'Locks 5 seconds after minimizing'},
      {'label': '⏱️ 10 Seconds after minimize', 'seconds': 10, 'desc': 'Locks 10 seconds after minimizing'},
      {'label': '⏱️ 30 Seconds after minimize', 'seconds': 30, 'desc': 'Locks 30 seconds after minimizing'},
      {'label': '⏱️ 1 Minute after minimize', 'seconds': 60, 'desc': 'Locks 1 minute after minimizing'},
      {'label': '🚪 On App Complete Exit / Close Only', 'seconds': -1, 'desc': 'Minimizing does NOT lock. Only locks when app is completely closed'},
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 12.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.glassBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12.0),
                  child: Text(
                    "Auto-Lock Delay Timer",
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 4.0),
                  child: Text(
                    "Choose how quickly LinkStream locks after being minimized",
                    style: TextStyle(color: colors.textMuted, fontSize: 13),
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: options.length,
                    itemBuilder: (context, index) {
                      final item = options[index];
                      final seconds = item['seconds'] as int;
                      final isSelected = lockProvider.lockDelaySeconds == seconds;

                      return Container(
                        margin: const EdgeInsets.symmetric(vertical: 3.0),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFF10B981).withValues(alpha: 0.15)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFF10B981).withValues(alpha: 0.4)
                                : Colors.transparent,
                          ),
                        ),
                        child: ListTile(
                          title: Text(
                            item['label'] as String,
                            style: TextStyle(
                              color: isSelected ? const Color(0xFF10B981) : colors.textPrimary,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: Text(
                            item['desc'] as String,
                            style: TextStyle(color: colors.textMuted, fontSize: 11),
                          ),
                          trailing: isSelected
                              ? const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981))
                              : null,
                          onTap: () {
                            lockProvider.setLockDelaySeconds(seconds);
                            Navigator.pop(ctx);
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
