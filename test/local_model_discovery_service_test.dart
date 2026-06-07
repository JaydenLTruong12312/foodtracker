import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/services/inference/local_model_discovery_service.dart';

void main() {
  const service = LocalModelDiscoveryService.instance;

  group('LocalModelDiscoveryService', () {
    late Directory tempRoot;

    setUp(() async {
      tempRoot = await Directory.systemTemp.createTemp('model_discovery_test_');
    });

    tearDown(() async {
      if (await tempRoot.exists()) {
        await tempRoot.delete(recursive: true);
      }
    });

    test('locateModelAssets returns paths when both files exist', () async {
      final gguf = File('${tempRoot.path}/qwen2-vl-2b-instruct-q4_k_m.gguf');
      final mmproj =
          File('${tempRoot.path}/qwen2-vl-2b-instruct-mmproj-f16.gguf');
      await gguf.writeAsBytes(List<int>.filled(128, 1));
      await mmproj.writeAsBytes(List<int>.filled(64, 2));

      final discovery = LocalModelDiscoveryService(
        searchRootsOverride: [tempRoot],
      );

      final located = await discovery.locateModelAssets();
      expect(located, isNotNull);
      expect(
        p.normalize(located![LocalModelDiscoveryService.ggufPathKey]!),
        p.normalize(gguf.path),
      );
      expect(
        p.normalize(located[LocalModelDiscoveryService.mmprojPathKey]!),
        p.normalize(mmproj.path),
      );
    });

    test('locateModelAssets returns null when mmproj is missing', () async {
      final gguf = File('${tempRoot.path}/qwen2-vl-2b-instruct-q4_k_m.gguf');
      await gguf.writeAsBytes(List<int>.filled(32, 1));

      final discovery = LocalModelDiscoveryService(
        searchRootsOverride: [tempRoot],
      );

      final located = await discovery.locateModelAssets();
      expect(located, isNull);
    });

    test('verifyFileIntegrity rejects empty files', () async {
      final empty = File('${tempRoot.path}/empty.gguf');
      await empty.writeAsBytes(const []);

      expect(service.verifyFileIntegrity(empty), isFalse);
    });

    test('verifyFileIntegrity accepts readable non-empty files', () async {
      final file = File('${tempRoot.path}/valid.gguf');
      await file.writeAsBytes(const [0x01, 0x02, 0x03]);

      expect(service.verifyFileIntegrity(file), isTrue);
    });
  });
}
