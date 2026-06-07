import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:food_tracker/services/model_download_service.dart';
import 'package:food_tracker/ui/editorial_navigation_hub.dart';
import 'package:food_tracker/ui/meal_capture_theme.dart';

/// Editorial dev-server download surface for offline VLM weights.
class ModelDownloadPage extends StatefulWidget {
  const ModelDownloadPage({
    super.key,
    ModelDownloadService? downloadService,
  }) : _downloadService = downloadService;

  final ModelDownloadService? _downloadService;

  @override
  State<ModelDownloadPage> createState() => _ModelDownloadPageState();
}

class _ModelDownloadPageState extends State<ModelDownloadPage> {
  static const Duration _crossFadeDuration = Duration(milliseconds: 480);

  late final ModelDownloadService _downloadService;
  final ValueNotifier<String> _progressLabel =
      ValueNotifier<String>('0% COMPLETED');

  _DownloadViewPhase _phase = _DownloadViewPhase.downloading;
  String? _errorMessage;
  int _downloadGeneration = 0;

  @override
  void initState() {
    super.initState();
    _downloadService = widget._downloadService ?? ModelDownloadService();
    _startDownload();
  }

  @override
  void dispose() {
    _progressLabel.dispose();
    super.dispose();
  }

  Future<void> _startDownload() async {
    final generation = ++_downloadGeneration;

    setState(() {
      _phase = _DownloadViewPhase.downloading;
      _errorMessage = null;
    });
    _progressLabel.value = '0% COMPLETED';

    try {
      await _downloadService.downloadModelAssets(
        onProgress: (percent) {
          if (generation != _downloadGeneration) {
            return;
          }
          _progressLabel.value = '$percent% COMPLETED';
        },
      );

      if (!mounted || generation != _downloadGeneration) {
        return;
      }

      try {
        HapticFeedback.lightImpact();
      } catch (_) {
        // Haptics are unavailable on some platforms and in widget tests.
      }

      if (!mounted) {
        return;
      }

      _navigateToHub();
    } on ModelDownloadException catch (error) {
      if (!mounted || generation != _downloadGeneration) {
        return;
      }

      setState(() {
        _phase = _DownloadViewPhase.error;
        _errorMessage = error.message;
      });
    } catch (_) {
      if (!mounted || generation != _downloadGeneration) {
        return;
      }

      setState(() {
        _phase = _DownloadViewPhase.error;
        _errorMessage =
            'Unable to download model weights. Check your network and retry.';
      });
    }
  }

  void _navigateToHub() {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: _crossFadeDuration,
        reverseTransitionDuration: _crossFadeDuration,
        pageBuilder: (context, animation, secondaryAnimation) {
          return const EditorialNavigationHub();
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            ),
            child: child,
          );
        },
      ),
    );
  }

  void _retry() {
    if (_phase == _DownloadViewPhase.downloading) {
      return;
    }

    _startDownload();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: MealCapturePalette.cream,
      child: SafeArea(
        child: AnimatedSwitcher(
          duration: _crossFadeDuration,
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: _phase == _DownloadViewPhase.error
              ? _DownloadErrorView(
                  key: const ValueKey('download-error'),
                  message: _errorMessage ??
                      'Could not reach the dev server on your local network.',
                  onRetry: _retry,
                )
              : _DownloadingView(
                  key: const ValueKey('download-active'),
                  progressLabel: _progressLabel,
                ),
        ),
      ),
    );
  }
}

enum _DownloadViewPhase { downloading, error }

class _DownloadingView extends StatelessWidget {
  const _DownloadingView({
    super.key,
    required this.progressLabel,
  });

  final ValueNotifier<String> progressLabel;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              'Downloading the brain.',
              textAlign: TextAlign.center,
              style: MealCaptureTypography.serifDisplay(size: 32),
            ),
            const SizedBox(height: 28),
            ValueListenableBuilder<String>(
              valueListenable: progressLabel,
              builder: (context, label, _) {
                return AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  child: Text(
                    label,
                    key: ValueKey<String>(label),
                    textAlign: TextAlign.center,
                    style: MealCaptureTypography.downloadProgressMetric(),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _DownloadErrorView extends StatelessWidget {
  const _DownloadErrorView({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: MealCaptureTypography.statusSerif(
                color: MealCapturePalette.mutedGrey,
              ),
            ),
            const SizedBox(height: 36),
            GestureDetector(
              onTap: onRetry,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'RETRY',
                  style: MealCaptureTypography.textLink(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
