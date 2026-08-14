import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/link_provider.dart';
import '../../utils/constants.dart';
import '../../widgets/link_card.dart';
import '../../widgets/edit_link_dialog.dart';

class MyUploadsScreen extends StatelessWidget {
  const MyUploadsScreen({super.key});

  void _triggerExtract(BuildContext context, link) async {
    final provider = context.read<LinkProvider>();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Extracting direct MP4 stream..."),
        duration: Duration(seconds: 2),
      ),
    );
    final result = await provider.extractMp4ForLink(link);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message),
          backgroundColor:
              result.success ? AppColors.primary : AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _confirmDelete(BuildContext context, String id) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text("Delete Uploaded Link?"),
        content: const Text(
          "Are you sure you want to remove this link from your uploaded collection?",
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            child: const Text("Cancel"),
            onPressed: () => Navigator.pop(context),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
            ),
            child: const Text("Delete"),
            onPressed: () {
              context.read<LinkProvider>().deleteLink(id);
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final linkProvider = context.watch<LinkProvider>();
    final uploadedLinks = linkProvider.filteredUploadedLinks;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.cloud_upload_rounded, color: AppColors.primaryLight, size: 16),
            SizedBox(width: 8),
            Text("My Uploaded URLs"),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Uploaded Stats Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.file_upload_outlined,
                          color: AppColors.primaryLight, size: 15),
                      const SizedBox(width: 6),
                      Text(
                        "${uploadedLinks.length} Uploaded Links",
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      const Icon(Icons.flash_on_rounded,
                          color: AppColors.success, size: 18),
                      const SizedBox(width: 4),
                      Text(
                        "${uploadedLinks.where((l) => l.isExtracted).length} MP4s",
                        style: const TextStyle(
                          color: AppColors.success,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Links List
            Expanded(
              child: uploadedLinks.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Icon(Icons.cloud_off_rounded,
                                size: 56, color: AppColors.textMuted),
                            SizedBox(height: 12),
                            Text(
                              "No Uploads Yet",
                              style: TextStyle(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16),
                            ),
                            SizedBox(height: 6),
                            Text(
                              "Tap the '+' tab below to add your first video link!",
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: AppColors.textMuted, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(left: 16, right: 16, bottom: 90),
                      itemCount: uploadedLinks.length,
                      itemBuilder: (context, index) {
                        final item = uploadedLinks[index];
                        return LinkCard(
                          link: item,
                          isOwner: true,
                          onExtractTap: () => _triggerExtract(context, item),
                          onEditTap: () => showEditLinkDialog(context, item),
                          onDeleteTap: () => _confirmDelete(context, item.id),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
