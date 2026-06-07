import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/services/model_download_service.dart';

void main() {
  group('ModelDownloadService.combinedPercent', () {
    test('uses byte totals when content-length is known', () {
      expect(
        ModelDownloadService.combinedPercent(
          bytesCompleted: 500,
          bytesInFlight: 250,
          totalBytes: 1000,
          assetCount: 2,
          completedAssetCount: 0,
        ),
        75,
      );
    });

    test('clamps to 100 when streams exceed expected total', () {
      expect(
        ModelDownloadService.combinedPercent(
          bytesCompleted: 900,
          bytesInFlight: 200,
          totalBytes: 1000,
          assetCount: 2,
          completedAssetCount: 1,
        ),
        100,
      );
    });

    test('falls back to asset count when totals are unknown', () {
      expect(
        ModelDownloadService.combinedPercent(
          bytesCompleted: 0,
          bytesInFlight: 1,
          totalBytes: 0,
          assetCount: 2,
          completedAssetCount: 1,
        ),
        75,
      );
    });
  });

  group('ModelDownloadService.resolveModelsDirectory', () {
    test('creates models folder under injected support directory', () async {
      final tempRoot = await Directory.systemTemp.createTemp('model_download_');
      addTearDown(() async {
        if (await tempRoot.exists()) {
          await tempRoot.delete(recursive: true);
        }
      });

      final service = ModelDownloadService(
        resolveStorageDirectory: () async => tempRoot,
      );

      final dir = await service.resolveModelsDirectory();
      expect(dir.path, tempRoot.path);
      expect(await dir.exists(), isTrue);
    });
  });
}
