import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/services/model_download_service.dart';
import 'package:food_tracker/ui/editorial_navigation_hub.dart';
import 'package:food_tracker/ui/model_download_page.dart';

class _StubDownloadService extends ModelDownloadService {
  _StubDownloadService(this._handler);

  final Future<void> Function(void Function(int)? onProgress) _handler;

  @override
  Future<void> downloadModelAssets({
    void Function(int combinedPercent)? onProgress,
  }) {
    return _handler(onProgress);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ModelDownloadPage', () {
    testWidgets('shows serif headline and monospace progress label', (
      tester,
    ) async {
      final service = _StubDownloadService((onProgress) async {
        onProgress?.call(74);
        await Completer<void>().future;
      });

      await tester.pumpWidget(
        MaterialApp(
          home: ModelDownloadPage(downloadService: service),
        ),
      );

      expect(find.text('Downloading the brain.'), findsOneWidget);
      await tester.pump();
      expect(find.text('74% COMPLETED'), findsOneWidget);
    });

    testWidgets('shows retry link after download failure', (tester) async {
      final service = _StubDownloadService((_) async {
        throw ModelDownloadException('Dev server unreachable.');
      });

      await tester.pumpWidget(
        MaterialApp(
          home: ModelDownloadPage(downloadService: service),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Dev server unreachable.'), findsOneWidget);
      expect(find.text('RETRY'), findsOneWidget);
    });

    testWidgets('retry restarts download flow', (tester) async {
      var attempts = 0;

      final service = _StubDownloadService((onProgress) async {
        attempts++;
        if (attempts == 1) {
          throw ModelDownloadException('Temporary network fault.');
        }
        onProgress?.call(100);
      });

      await tester.pumpWidget(
        MaterialApp(
          home: ModelDownloadPage(downloadService: service),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('RETRY'), findsOneWidget);

      await tester.tap(find.text('RETRY'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(attempts, 2);
      expect(find.byType(ModelDownloadPage), findsNothing);
      expect(find.text('DISCOVER / CAPTURE'), findsOneWidget);
    });
  });
}
