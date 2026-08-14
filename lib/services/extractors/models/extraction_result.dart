class ExtractionResult {
  final bool success;
  final String? extractedMp4Url;
  final Map<String, String>? qualities;
  final String title;
  final String? thumbnailUrl;
  final String? category;
  final String message;

  ExtractionResult({
    required this.success,
    this.extractedMp4Url,
    this.qualities,
    this.title = '',
    this.thumbnailUrl,
    this.category,
    this.message = '',
  });

  bool get hasDirectStream =>
      extractedMp4Url != null && extractedMp4Url!.isNotEmpty;
  bool get hasQualities => qualities != null && qualities!.isNotEmpty;
}
