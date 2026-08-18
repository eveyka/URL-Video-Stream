import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../providers/app_lock_provider.dart';
import '../../../utils/constants.dart';
import '../../auth/app_lock_screen.dart';

class AppLockSettingsScreen extends StatelessWidget {
  const AppLockSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final lockProvider = context.watch<AppLockProvider>();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          "App Lock & Security",
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: AppColors.surface,
        iconTheme: const IconThemeData(color: Colors.white),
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
                          AppColors.surfaceLight.withValues(alpha: 0.25),
                          AppColors.surface.withValues(alpha: 0.1),
                        ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(
                  color: lockProvider.isLockEnabled
                      ? const Color(0xFF10B981).withValues(alpha: 0.4)
                      : Colors.white12,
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
                          : Colors.white10,
                    ),
                    child: Icon(
                      lockProvider.isLockEnabled
                          ? Icons.security_rounded
                          : Icons.lock_open_rounded,
                      color: lockProvider.isLockEnabled
                          ? const Color(0xFF10B981)
                          : Colors.white60,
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
                          style: const TextStyle(
                            color: Colors.white,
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
                            color: Colors.white.withValues(alpha: 0.7),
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
                color: AppColors.primaryAccent,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 10),

            // Settings Options List
            Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                children: [
                  // 1. Enable / Disable Switch
                  SwitchListTile(
                    activeThumbColor: const Color(0xFF10B981),
                    value: lockProvider.isLockEnabled,
                    title: const Text(
                      "Enable App Lock PIN",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: const Text(
                      "Require 4-digit PIN when opening app",
                      style: TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                    onChanged: (bool value) async {
                      if (value) {
                        // Open setup PIN screen
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AppLockScreen(mode: AppLockMode.setup),
                          ),
                        );
                      } else {
                        // Open disable PIN verification screen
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
                    const Divider(color: Colors.white10, height: 1),

                    // 2. Fingerprint / Biometric Option
                    SwitchListTile(
                      activeThumbColor: const Color(0xFF10B981),
                      secondary: Icon(Icons.fingerprint_rounded, color: AppColors.primaryLight),
                      value: lockProvider.isBiometricEnabled,
                      title: const Text(
                        "Unlock with Fingerprint",
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        lockProvider.canCheckBiometrics
                            ? "Use phone fingerprint sensor to unlock"
                            : "Fingerprint sensor not available on device",
                        style: const TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                      onChanged: lockProvider.canCheckBiometrics
                          ? (bool value) async {
                              if (value) {
                                final verified = await lockProvider.authenticateWithBiometrics();
                                if (verified) {
                                  await lockProvider.setBiometricEnabled(true);
                                } else if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text("Fingerprint verification failed or canceled."),
                                      backgroundColor: Colors.redAccent,
                                    ),
                                  );
                                }
                              } else {
                                await lockProvider.setBiometricEnabled(false);
                              }
                            }
                          : null,
                    ),

                    const Divider(color: Colors.white10, height: 1),

                    // 3. Black Screen on Minimize (Recent Apps Privacy)
                    SwitchListTile(
                      activeThumbColor: const Color(0xFF10B981),
                      secondary: const Icon(Icons.visibility_off_rounded, color: Color(0xFF60A5FA)),
                      value: lockProvider.isBlackScreenOnMinimize,
                      title: const Text(
                        "Black Screen on Minimize",
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        lockProvider.isBlackScreenOnMinimize
                            ? "Solid black screen in Recent Apps / App Switcher (Private)"
                            : "Normal app preview visible when minimized",
                        style: const TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                      onChanged: (bool value) async {
                        await lockProvider.setBlackScreenOnMinimize(value);
                      },
                    ),

                    const Divider(color: Colors.white10, height: 1),

                    // 4. Auto-Lock Delay Timer Option
                    ListTile(
                      leading: Icon(Icons.timer_rounded, color: AppColors.primaryLight),
                      title: const Text(
                        "Auto-Lock Delay Timer",
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        lockProvider.lockDelayText,
                        style: TextStyle(color: AppColors.primaryAccent, fontSize: 12, fontWeight: FontWeight.w500),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white54),
                      onTap: () => _showLockDelayPicker(context, lockProvider),
                    ),

                    const Divider(color: Colors.white10, height: 1),

                    // 5. Change PIN Option
                    ListTile(
                      leading: const Icon(Icons.password_rounded, color: Colors.amber),
                      title: const Text(
                        "Change Security PIN",
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        "Set a new 4-digit security PIN",
                        style: TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white54),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AppLockScreen(mode: AppLockMode.change),
                          ),
                        );
                      },
                    ),

                    const Divider(color: Colors.white10, height: 1),

                    // 5. Lock App Now (Test Lock)
                    ListTile(
                      leading: const Icon(Icons.lock_rounded, color: Color(0xFFEC4899)),
                      title: const Text(
                        "Lock App Now",
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        "Immediately lock screen to test unlock",
                        style: TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white54),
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
      backgroundColor: AppColors.surface,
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
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12.0),
                  child: Text(
                    "Auto-Lock Delay Timer",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12.0, vertical: 4.0),
                  child: Text(
                    "Choose how quickly LinkStream locks after being minimized",
                    style: TextStyle(color: Colors.white54, fontSize: 13),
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
                              color: isSelected ? const Color(0xFF10B981) : Colors.white,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: Text(
                            item['desc'] as String,
                            style: const TextStyle(color: Colors.white54, fontSize: 11),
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