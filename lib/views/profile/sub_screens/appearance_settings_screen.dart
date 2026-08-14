import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../providers/theme_provider.dart';

class AppearanceSettingsScreen extends StatelessWidget {
  const AppearanceSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final selectedThemeIndex = themeProvider.selectedThemeIndex;
    final selectedColorIndex = themeProvider.selectedColorIndex;
    final enableAnimations = themeProvider.enableAnimations;
    final cornerRadius = themeProvider.cornerRadius;
    final currentPrimaryLight = themeProvider.primaryLightColor;
    final bg = themeProvider.backgroundColor;
    final surface = themeProvider.surfaceColor;
    final border = themeProvider.glassBorderColor;
    final txtPrimary = themeProvider.textPrimaryColor;
    final txtMuted = themeProvider.textMutedColor;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text(
          "Appearance & Theme",
          style: TextStyle(color: txtPrimary),
        ),
        backgroundColor: surface,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Live Preview Card
            Text(
              "LIVE PREVIEW",
              style: TextStyle(
                color: currentPrimaryLight,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 10),

            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(cornerRadius),
                border: Border.all(color: border, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: currentPrimaryLight.withValues(alpha: 0.15),
                    blurRadius: 15,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: currentPrimaryLight.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(cornerRadius > 10 ? 10 : cornerRadius),
                    ),
                    child: Icon(Icons.palette_rounded, color: currentPrimaryLight, size: 26),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Custom Theme Applied",
                          style: TextStyle(
                            color: txtPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "This is how your cards & surfaces look throughout the entire application.",
                          style: TextStyle(color: txtMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 28),
            Text(
              "COLOR SCHEME & THEME PRESET",
              style: TextStyle(
                color: currentPrimaryLight,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 10),

            Column(
              children: List.generate(ThemeProvider.themes.length, (index) {
                final theme = ThemeProvider.themes[index];
                final isSelected = selectedThemeIndex == index;
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(cornerRadius),
                    border: Border.all(
                      color: isSelected ? currentPrimaryLight : border,
                      width: isSelected ? 2.0 : 1.0,
                    ),
                  ),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: theme.background,
                      radius: 14,
                      child: isSelected
                          ? Icon(Icons.check_rounded, size: 14, color: theme.name.contains("Light") ? Colors.black : Colors.white)
                          : null,
                    ),
                    title: Text(
                      theme.name,
                      style: TextStyle(
                        color: txtPrimary,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    subtitle: Text(
                      theme.desc,
                      style: TextStyle(color: txtMuted, fontSize: 12),
                    ),
                    onTap: () {
                      context.read<ThemeProvider>().setThemeIndex(index);
                      ScaffoldMessenger.of(context).hideCurrentSnackBar();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text("Applied '${theme.name}' theme"),
                          duration: const Duration(seconds: 1),
                          behavior: SnackBarBehavior.floating,
                          backgroundColor: currentPrimaryLight,
                        ),
                      );
                    },
                  ),
                );
              }),
            ),

            const SizedBox(height: 24),
            Text(
              "ACCENT HIGHLIGHT COLOR",
              style: TextStyle(
                color: currentPrimaryLight,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 12),

            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: List.generate(ThemeProvider.colorPresets.length, (index) {
                final item = ThemeProvider.colorPresets[index];
                final color = item.primaryLight;
                final isSelected = selectedColorIndex == index;
                return GestureDetector(
                  onTap: () {
                    context.read<ThemeProvider>().setColorIndex(index);
                    ScaffoldMessenger.of(context).hideCurrentSnackBar();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text("Accent color set to '${item.name}'"),
                        duration: const Duration(seconds: 1),
                        behavior: SnackBarBehavior.floating,
                        backgroundColor: color,
                      ),
                    );
                  },
                  child: Column(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          boxShadow: isSelected
                              ? [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 10, spreadRadius: 2)]
                              : [],
                          border: Border.all(
                            color: isSelected ? Colors.white : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                        child: isSelected ? const Icon(Icons.check_rounded, color: Colors.white, size: 22) : null,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.name,
                        style: TextStyle(
                          color: isSelected ? txtPrimary : txtMuted,
                          fontSize: 11,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),

            const SizedBox(height: 28),
            Text(
              "CARD CORNER RADIUS (${cornerRadius.toInt()}px)",
              style: TextStyle(
                color: currentPrimaryLight,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 10),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(cornerRadius),
                border: Border.all(color: border),
              ),
              child: Column(
                children: [
                  SliderTheme(
                    data: SliderThemeData(
                      activeTrackColor: currentPrimaryLight,
                      thumbColor: currentPrimaryLight,
                      inactiveTrackColor: currentPrimaryLight.withValues(alpha: 0.2),
                    ),
                    child: Slider(
                      value: cornerRadius,
                      min: 4,
                      max: 24,
                      divisions: 10,
                      label: "${cornerRadius.toInt()}px",
                      onChanged: (val) => context.read<ThemeProvider>().setCornerRadius(val),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("Sharp (4px)", style: TextStyle(color: txtMuted, fontSize: 11)),
                      Text("Standard (14px)", style: TextStyle(color: txtMuted, fontSize: 11)),
                      Text("Ultra Rounded (24px)", style: TextStyle(color: txtMuted, fontSize: 11)),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 28),
            Text(
              "VISUAL EFFECTS & ANIMATIONS",
              style: TextStyle(
                color: currentPrimaryLight,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 10),

            Container(
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(cornerRadius),
                border: Border.all(color: border),
              ),
              child: SwitchListTile(
                activeTrackColor: currentPrimaryLight,
                value: enableAnimations,
                onChanged: (val) => context.read<ThemeProvider>().setEnableAnimations(val),
                title: Text("UI Micro-Animations", style: TextStyle(color: txtPrimary)),
                subtitle: Text(
                  "Smooth transition effects and card scale responsiveness",
                  style: TextStyle(color: txtMuted, fontSize: 12),
                ),
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }
}

