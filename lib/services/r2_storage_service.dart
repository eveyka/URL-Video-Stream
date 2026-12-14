import 'package:flutter/foundation.dart';
import 'cloudflare_api_service.dart';

class R2ConfigModel {
  final String publicDomain;
  final bool isEnabled;
  final bool bucketBound;

  R2ConfigModel({
    this.publicDomain = '',
    this.isEnabled = true,
    this.bucketBound = true,
  });

  Map<String, dynamic> toMap() {
    return {
      'publicDomain': publicDomain,
      'isEnabled': isEnabled,
    };
  }

  factory R2ConfigModel.fromMap(Map<String, dynamic>? map) {
    if (map == null) return R2ConfigModel();
    return R2ConfigModel(
      publicDomain: map['publicDomain']?.toString() ?? '',
      isEnabled: map['isEnabled'] != false,
      bucketBound: map['bucketBound'] != false,
    );
  }

  bool get isValid => isEnabled && bucketBound;
}

class R2StorageService {
  static final CloudflareApiService _api = CloudflareApiService.instance;

  /// Get non-secret R2 configuration status from Worker API
  static Future<R2ConfigModel> getConfig() async {
    try {
      final res = await _api.fetchPublicConfig();
      final r2Map = res['r2'] as Map?;
      if (r2Map != null) {
        return R2ConfigModel.fromMap(Map<String, dynamic>.from(r2Map));
      }
    } catch (e) {
      debugPrint('R2StorageService.getConfig error: $e');
    }
    return R2ConfigModel();
  }

  /// Save non-secret R2 configuration via Admin API (bucket secrets stay on Worker)
  static Future<void> saveConfig(R2ConfigModel config) async {
    await _api.saveAdminConfig(r2: config.toMap());
  }

  /// Upload image/thumbnail bytes via authenticated Worker endpoint (no client R2 secrets)
  static Future<String?> uploadImage({
    required Uint8List bytes,
    required String fileName,
    String folder = 'albums',
  }) async {
    try {
      final cleanFileName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final url = await _api.uploadToR2(
        bytes: bytes,
        fileName: cleanFileName,
        folder: folder,
        contentType: _guessContentType(cleanFileName),
      );
      if (url != null) {
        debugPrint('R2 Upload Success: $url');
      }
      return url;
    } catch (e) {
      debugPrint('R2 Upload Exception: $e');
      return null;
    }
  }

  static String _guessContentType(String fileName) {
    final ext = fileName.toLowerCase();
    if (ext.endsWith('.png')) return 'image/png';
    if (ext.endsWith('.jpg') || ext.endsWith('.jpeg')) return 'image/jpeg';
    if (ext.endsWith('.webp')) return 'image/webp';
    if (ext.endsWith('.gif')) return 'image/gif';
    return 'application/octet-stream';
  }
}
