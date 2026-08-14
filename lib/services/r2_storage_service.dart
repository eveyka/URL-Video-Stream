import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

class R2ConfigModel {
  final String accountId;
  final String accessKeyId;
  final String secretAccessKey;
  final String bucketName;
  final String publicDomain;
  final bool isEnabled;

  R2ConfigModel({
    this.accountId = '',
    this.accessKeyId = '',
    this.secretAccessKey = '',
    this.bucketName = '',
    this.publicDomain = '',
    this.isEnabled = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'accountId': accountId,
      'accessKeyId': accessKeyId,
      'secretAccessKey': secretAccessKey,
      'bucketName': bucketName,
      'publicDomain': publicDomain,
      'isEnabled': isEnabled,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  factory R2ConfigModel.fromMap(Map<String, dynamic>? map) {
    if (map == null) return R2ConfigModel();
    return R2ConfigModel(
      accountId: map['accountId'] ?? '',
      accessKeyId: map['accessKeyId'] ?? '',
      secretAccessKey: map['secretAccessKey'] ?? '',
      bucketName: map['bucketName'] ?? '',
      publicDomain: map['publicDomain'] ?? '',
      isEnabled: map['isEnabled'] ?? false,
    );
  }

  bool get isValid =>
      accountId.isNotEmpty &&
      accessKeyId.isNotEmpty &&
      secretAccessKey.isNotEmpty &&
      bucketName.isNotEmpty;
}

class R2StorageService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static const String _configDocPath = 'admin_settings/r2_config';

  /// Get current R2 configuration from Firestore
  static Future<R2ConfigModel> getConfig() async {
    try {
      final doc = await _db.doc(_configDocPath).get();
      if (doc.exists && doc.data() != null) {
        return R2ConfigModel.fromMap(doc.data()!);
      }
    } catch (e) {
      debugPrint('R2StorageService.getConfig error: $e');
    }
    return R2ConfigModel();
  }

  /// Save / Update R2 configuration in Firestore
  static Future<void> saveConfig(R2ConfigModel config) async {
    await _db.doc(_configDocPath).set(config.toMap(), SetOptions(merge: true));
  }

  /// Upload image bytes to Cloudflare R2 bucket using SigV4 S3 authorization
  static Future<String?> uploadImage({
    required Uint8List bytes,
    required String fileName,
    String folder = 'albums',
  }) async {
    final config = await getConfig();

    if (!config.isValid) {
      debugPrint('R2 config is incomplete. Please configure R2 in Admin Panel.');
      return null;
    }

    try {
      final cleanFileName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final objectKey = '$folder/${DateTime.now().millisecondsSinceEpoch}_$cleanFileName';

      final host = '${config.accountId}.r2.cloudflarestorage.com';
      final endpointUri = Uri.parse('https://$host/${config.bucketName}/$objectKey');

      final now = DateTime.now().toUtc();
      final amzDate = DateFormat("yyyyMMdd'T'HHmmss'Z'").format(now);
      final dateStamp = DateFormat('yyyyMMdd').format(now);
      final region = 'auto';
      final service = 's3';

      final payloadHash = sha256.convert(bytes).toString();

      final canonicalHeaders =
          'host:$host\nx-amz-content-sha256:$payloadHash\nx-amz-date:$amzDate\n';
      const signedHeaders = 'host;x-amz-content-sha256;x-amz-date';

      final canonicalRequest = [
        'PUT',
        '/${config.bucketName}/$objectKey',
        '',
        canonicalHeaders,
        signedHeaders,
        payloadHash,
      ].join('\n');

      final credentialScope = '$dateStamp/$region/$service/aws4_request';
      final stringToSign = [
        'AWS4-HMAC-SHA256',
        amzDate,
        credentialScope,
        sha256.convert(utf8.encode(canonicalRequest)).toString(),
      ].join('\n');

      final kDate = _hmacSha256(utf8.encode('AWS4${config.secretAccessKey}'), dateStamp);
      final kRegion = _hmacSha256(kDate, region);
      final kService = _hmacSha256(kRegion, service);
      final kSigning = _hmacSha256(kService, 'aws4_request');

      final signature =
          _hmacSha256(kSigning, stringToSign).map((b) => b.toRadixString(16).padLeft(2, '0')).join();

      final authorization =
          'AWS4-HMAC-SHA256 Credential=${config.accessKeyId}/$credentialScope, SignedHeaders=$signedHeaders, Signature=$signature';

      final response = await http.put(
        endpointUri,
        headers: {
          'Host': host,
          'x-amz-date': amzDate,
          'x-amz-content-sha256': payloadHash,
          'Authorization': authorization,
          'Content-Type': _guessContentType(fileName),
        },
        body: bytes,
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        String baseUrl = config.publicDomain.trim();
        if (baseUrl.endsWith('/')) {
          baseUrl = baseUrl.substring(0, baseUrl.length - 1);
        }
        if (baseUrl.isEmpty) {
          baseUrl = 'https://$host/${config.bucketName}';
        }
        final finalUrl = '$baseUrl/$objectKey';
        debugPrint('R2 Upload Success: $finalUrl');
        return finalUrl;
      } else {
        debugPrint('R2 Upload Failed [${response.statusCode}]: ${response.body}');
        return null;
      }
    } catch (e) {
      debugPrint('R2 Upload Exception: $e');
      return null;
    }
  }

  static List<int> _hmacSha256(List<int> key, String data) {
    final hmac = Hmac(sha256, key);
    return hmac.convert(utf8.encode(data)).bytes;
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
