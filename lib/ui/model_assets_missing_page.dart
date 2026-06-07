import 'package:flutter/material.dart';
import 'package:food_tracker/services/inference/local_model_discovery_service.dart';
import 'package:food_tracker/ui/meal_capture_theme.dart';

/// Editorial screen shown when GGUF / mmproj assets cannot be located.
class ModelAssetsMissingPage extends StatelessWidget {
  const ModelAssetsMissingPage({
    super.key,
    this.onRetry,
  });

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: MealCapturePalette.cream,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Models not found.',
                style: MealCaptureTypography.serifDisplay(size: 30),
              ),
              const SizedBox(height: 20),
              Text(
                'Side-load the offline vision weights before scanning.',
                style: MealCaptureTypography.statusSerif(
                  color: MealCapturePalette.mutedGrey,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Upload both GGUF files to Google Drive, share as '
                '"Anyone with the link", then paste the file IDs into '
                'model_download_config.dart — or download them to '
                'Downloads on this device.',
                style: MealCaptureTypography.statusSerif(
                  color: MealCapturePalette.mutedGrey,
                ),
              ),
              const SizedBox(height: 28),
              Expanded(
                child: SingleChildScrollView(
                  child: Text(
                    LocalModelDiscoveryService.sideloadInstructions,
                    style: MealCaptureTypography.detailMono(
                      color: MealCapturePalette.offBlack,
                    ),
                  ),
                ),
              ),
              if (onRetry != null)
                GestureDetector(
                  onTap: onRetry,
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 22),
                    color: MealCapturePalette.offBlack,
                    alignment: Alignment.center,
                    child: Text(
                      'CHECK AGAIN',
                      style: MealCaptureTypography.scanButtonLabel(),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Returns discovered paths or `null` when assets are unavailable.
Future<Map<String, String>?> discoverLocalModelAssets() {
  return LocalModelDiscoveryService.instance.locateModelAssets();
}
