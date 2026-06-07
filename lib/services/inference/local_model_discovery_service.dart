import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Discovers side-loaded GGUF + mmproj assets across Android storage sandboxes.
class LocalModelDiscoveryService {
  const LocalModelDiscoveryService({
    List<Directory>? searchRootsOverride,
  }) : _searchRootsOverride = searchRootsOverride;

  static const LocalModelDiscoveryService instance =
      LocalModelDiscoveryService();

  final List<Directory>? _searchRootsOverride;

  static const String _logName = 'LocalModelDiscoveryService';

  /// Map key for the quantized base model path.
  static const String ggufPathKey = 'gguf';

  /// Map key for the multimodal projector path.
  static const String mmprojPathKey = 'mmproj';

  static const String qwenBasePattern = 'qwen2-vl-2b-instruct';

  /// Human-readable sideload guidance for missing-asset screens.
  static const String sideloadInstructions = '''
Place both model files on your device, then restart the app.

Option A — ADB push to Downloads:
  adb push qwen2-vl-2b-instruct-q4_k_m.gguf /sdcard/Download/
  adb push qwen2-vl-2b-instruct-mmproj-f16.gguf /sdcard/Download/

Option B — App documents models folder:
  adb push qwen2-vl-2b-instruct-q4_k_m.gguf /sdcard/Android/data/com.foodtracker.food_tracker/files/models/
  adb push qwen2-vl-2b-instruct-mmproj-f16.gguf /sdcard/Android/data/com.foodtracker.food_tracker/files/models/

Required files:
  • Base model: *.gguf containing "$qwenBasePattern"
  • Projector: *mmproj* (.gguf or .mmproj)
''';

  /// Scans standard sandbox locations for GGUF + mmproj pairs.
  ///
  /// Returns `{ gguf: path, mmproj: path }` when both assets pass integrity
  /// checks; otherwise `null`.
  Future<Map<String, String>?> locateModelAssets() async {
    final roots = _searchRootsOverride ?? await _candidateSearchRoots();
    File? ggufFile;
    File? mmprojFile;

    for (final root in roots) {
      if (!await root.exists()) {
        continue;
      }

      final discovered = await _scanTree(root);
      ggufFile ??= discovered.gguf;
      mmprojFile ??= discovered.mmproj;

      if (ggufFile != null && mmprojFile != null) {
        break;
      }
    }

    if (ggufFile == null || mmprojFile == null) {
      _log(
        'Model assets incomplete '
        '(gguf=${ggufFile != null}, mmproj=${mmprojFile != null}).',
        level: 900,
      );
      return null;
    }

    if (!verifyFileIntegrity(ggufFile) || !verifyFileIntegrity(mmprojFile)) {
      _log('Model assets failed integrity verification.', level: 900);
      return null;
    }

    _log('Located gguf="${ggufFile.path}" mmproj="${mmprojFile.path}".');
    return {
      ggufPathKey: ggufFile.absolute.path,
      mmprojPathKey: mmprojFile.absolute.path,
    };
  }

  /// Confirms [targetFile] exists, is non-empty, and readable by the runtime.
  bool verifyFileIntegrity(File targetFile) {
    try {
      if (!targetFile.existsSync()) {
        return false;
      }

      if (targetFile.lengthSync() <= 0) {
        return false;
      }

      final handle = targetFile.openSync(mode: FileMode.read);
      try {
        final read = handle.readSync(1);
        if (read.isEmpty) {
          return false;
        }
      } finally {
        handle.closeSync();
      }

      return true;
    } catch (error) {
      _log('Integrity check failed for "${targetFile.path}": $error', level: 900);
      return false;
    }
  }

  Future<List<Directory>> _candidateSearchRoots() async {
    final roots = <Directory>[];

    void addPath(String? path) {
      if (path == null || path.isEmpty) {
        return;
      }
      roots.add(Directory(path));
    }

    try {
      final documents = await getApplicationDocumentsDirectory();
      addPath(documents.path);
      addPath(p.join(documents.path, 'models'));
    } catch (error) {
      _log('Documents directory unavailable: $error', level: 900);
    }

    try {
      final support = await getApplicationSupportDirectory();
      addPath(support.path);
      addPath(p.join(support.path, 'models'));
    } catch (_) {}

    try {
      final downloads = await getDownloadsDirectory();
      addPath(downloads?.path);
    } catch (_) {}

    if (Platform.isAndroid) {
      const androidCandidates = [
        '/storage/emulated/0/Download',
        '/sdcard/Download',
        '/storage/emulated/0/Documents',
        '/sdcard/Documents',
      ];
      for (final path in androidCandidates) {
        addPath(path);
      }

      try {
        final external = await getExternalStorageDirectory();
        addPath(external?.path);
        if (external != null) {
          addPath(p.join(external.path, 'models'));
        }
      } catch (_) {}
    }

    final seen = <String>{};
    return roots.where((dir) => seen.add(dir.path)).toList(growable: false);
  }

  Future<_DiscoveredPair> _scanTree(Directory root) async {
    File? bestGguf;
    File? bestMmproj;

    await for (final entity in root.list(recursive: true, followLinks: false)) {
      if (entity is! File) {
        continue;
      }

      final name = p.basename(entity.path).toLowerCase();

      if (_isGgufCandidate(name) && _scoreGguf(name) >= 0) {
        bestGguf = _pickBetterGguf(bestGguf, entity, name);
      }

      if (_isMmprojCandidate(name)) {
        bestMmproj = _pickBetterMmproj(bestMmproj, entity, name);
      }
    }

    return _DiscoveredPair(gguf: bestGguf, mmproj: bestMmproj);
  }

  bool _isGgufCandidate(String lowerName) {
    return lowerName.endsWith('.gguf');
  }

  bool _isMmprojCandidate(String lowerName) {
    return lowerName.contains('mmproj') &&
        (lowerName.endsWith('.gguf') || lowerName.endsWith('.mmproj'));
  }

  int _scoreGguf(String lowerName) {
    if (lowerName.contains(qwenBasePattern)) {
      return 100;
    }
    return 10;
  }

  File _pickBetterGguf(File? current, File candidate, String lowerName) {
    if (current == null) {
      return candidate;
    }

    final currentScore = _scoreGguf(p.basename(current.path).toLowerCase());
    final candidateScore = _scoreGguf(lowerName);
    if (candidateScore > currentScore) {
      return candidate;
    }
    if (candidateScore == currentScore &&
        candidate.lengthSync() > current.lengthSync()) {
      return candidate;
    }
    return current;
  }

  File _pickBetterMmproj(File? current, File candidate, String lowerName) {
    if (current == null) {
      return candidate;
    }

    final currentName = p.basename(current.path).toLowerCase();
    final currentHasQwen = currentName.contains(qwenBasePattern);
    final candidateHasQwen = lowerName.contains(qwenBasePattern);

    if (candidateHasQwen && !currentHasQwen) {
      return candidate;
    }
    if (candidate.lengthSync() > current.lengthSync()) {
      return candidate;
    }
    return current;
  }

  void _log(String message, {int level = 800}) {
    developer.log(message, name: _logName, level: level);
    if (kDebugMode) {
      debugPrint('[$_logName] $message');
    }
  }
}

class _DiscoveredPair {
  const _DiscoveredPair({this.gguf, this.mmproj});

  final File? gguf;
  final File? mmproj;
}
