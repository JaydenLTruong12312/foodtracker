import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/services/model_download_config.dart';

void main() {
  group('Google Drive config', () {
    test('parseGoogleDriveFileId extracts ID from share URL', () {
      const url =
          'https://drive.google.com/file/d/1abcXYZ-123_sample_id/view?usp=sharing';
      expect(parseGoogleDriveFileId(url), '1abcXYZ-123_sample_id');
    });

    test('parseGoogleDriveFileId accepts raw ID string', () {
      expect(
        parseGoogleDriveFileId('1abcXYZ-123_sample_id_abcdefghij'),
        '1abcXYZ-123_sample_id_abcdefghij',
      );
    });

    test('googleDriveExportUrl builds export endpoint', () {
      expect(
        googleDriveExportUrl('FILE123'),
        'https://drive.google.com/uc?export=download&id=FILE123',
      );
    });

    test('isGoogleDriveConfigured is false with placeholder IDs', () {
      expect(isGoogleDriveConfigured, isFalse);
    });
  });
}
