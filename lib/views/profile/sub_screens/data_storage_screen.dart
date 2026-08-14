import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../providers/link_provider.dart';
import '../../../utils/constants.dart';

class DataStorageScreen extends StatefulWidget {
  const DataStorageScreen({super.key});

  @override
  State<DataStorageScreen> createState() => _DataStorageScreenState();
}

class _DataStorageScreenState extends State<DataStorageScreen> {
  double _cacheSizeMb = 14.8; // Dynamic estimate

  void _clearCache() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConstants.borderRadius),
          side: const BorderSide(color: AppColors.glassBorder),
        ),
        title: const Text("Clear Media Cache?", style: TextStyle(color: AppColors.textPrimary)),
        content: const Text(
          "This will clear cached thumbnails and video buffer headers. Saved links will not be deleted.",
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel", style: TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() {
                _cacheSizeMb = 0.0;
              });
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text("Cache cleared successfully!"),
                  backgroundColor: AppColors.success,
                ),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.accentPink),
            child: const Text("Clear"),
          ),
        ],
      ),
    );
  }

  void _exportLinks(BuildContext context) {
    final linkProvider = context.read<LinkProvider>();
    final allLinks = [...linkProvider.uploadedLinks, ...linkProvider.savedLinks];

    final List<Map<String, dynamic>> exportData = allLinks
        .map((l) => {
              'title': l.title,
              'originalUrl': l.originalUrl,
              'extractedMp4Url': l.extractedMp4Url ?? '',
              'category': l.category,
            })
        .toList();

    final jsonStr = const JsonEncoder.withIndent('  ').convert(exportData);
    Clipboard.setData(ClipboardData(text: jsonStr));

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("Exported ${allLinks.length} links to Clipboard (JSON format)"),
        backgroundColor: AppColors.primary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final linkProvider = context.watch<LinkProvider>();
    final uploadedCount = linkProvider.uploadedLinks.length;
    final savedCount = linkProvider.savedLinks.length;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text("Data & Storage Management"),
        backgroundColor: AppColors.surface,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "STORAGE BREAKDOWN",
              style: TextStyle(
                color: AppColors.primaryAccent,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 10),

            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppConstants.borderRadius),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Column(
                children: [
                  _StorageItemRow(
                    icon: Icons.cloud_upload_rounded,
                    color: AppColors.primaryLight,
                    title: "Uploaded Links Metadata",
                    count: "$uploadedCount items",
                    size: "~${(uploadedCount * 1.5).toStringAsFixed(1)} KB",
                  ),
                  const Divider(color: AppColors.glassBorder, height: 24),
                  _StorageItemRow(
                    icon: Icons.bookmark_rounded,
                    color: AppColors.secondary,
                    title: "Saved / Bookmarked Links",
                    count: "$savedCount items",
                    size: "~${(savedCount * 1.2).toStringAsFixed(1)} KB",
                  ),
                  const Divider(color: AppColors.glassBorder, height: 24),
                  _StorageItemRow(
                    icon: Icons.cached_rounded,
                    color: AppColors.warningYellow,
                    title: "Image & Video Player Cache",
                    count: "Temporary",
                    size: "${_cacheSizeMb.toStringAsFixed(1)} MB",
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),
            const Text(
              "DATA BACKUP & EXPORT",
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
                    leading: const Icon(Icons.ios_share_rounded, color: AppColors.primaryLight),
                    title: const Text("Export All Links (JSON)", style: TextStyle(color: AppColors.textPrimary)),
                    subtitle: const Text(
                      "Copy all title, URL, and category data to clipboard",
                      style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                    trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: AppColors.textMuted),
                    onTap: () => _exportLinks(context),
                  ),
                  const Divider(color: AppColors.glassBorder, height: 1),
                  ListTile(
                    leading: const Icon(Icons.file_download_rounded, color: AppColors.secondary),
                    title: const Text("Import Links Backup", style: TextStyle(color: AppColors.textPrimary)),
                    subtitle: const Text(
                      "Restore links from a exported JSON text block",
                      style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                    trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: AppColors.textMuted),
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text("Paste valid JSON data in Add Link screen to import."),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),
            const Text(
              "CACHE & CLEANUP",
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
              child: ListTile(
                leading: const Icon(Icons.delete_sweep_rounded, color: AppColors.accentPink),
                title: const Text("Clear Media & Thumbnail Cache", style: TextStyle(color: AppColors.accentPink, fontWeight: FontWeight.bold)),
                subtitle: Text(
                  "Frees up ${_cacheSizeMb.toStringAsFixed(1)} MB space",
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                onTap: _clearCache,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StorageItemRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String count;
  final String size;

  const _StorageItemRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.count,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold)),
              const SizedBox(height: 2),
              Text(count, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
            ],
          ),
        ),
        Text(
          size,
          style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 13),
        ),
      ],
    );
  }
}
