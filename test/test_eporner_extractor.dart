import 'package:flutter_test/flutter_test.dart';
import 'package:link_saver/services/extractors/site_extractors/eporner_extractor.dart';

void main() {
  test('Extract Eporner video stream and metadata', () async {
    const url = 'https://www.eporner.com/video-9xCnrF51SrO/';
    final uri = Uri.parse(url);
    final result = await EpornerExtractor.extract(url, uri);

    print('=== Eporner Test Result ===');
    print('Success: ${result.success}');
    print('Title: ${result.title}');
    print('Thumbnail: ${result.thumbnailUrl}');
    print('Video Stream: ${result.extractedMp4Url}');
    print('Category: ${result.category}');
    print('Message: ${result.message}');

    expect(result.success, true);
    expect(result.extractedMp4Url != null && result.extractedMp4Url!.isNotEmpty, true);
  });
}
