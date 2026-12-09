import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;

import 'file_service.dart';
import 'isar_service.dart';

class CheckpointInfo {
  final String filePath;
  final DateTime date;
  final int sizeBytes;

  CheckpointInfo({
    required this.filePath,
    required this.date,
    required this.sizeBytes,
  });

  String get formattedDate => DateFormat('MMM dd, yyyy - hh:mm a').format(date);
  String get formattedSize => '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// CheckpointService — Creates and manages hidden database snapshots
class CheckpointService extends GetxService {
  final FileService _fileService;
  final IsarService _isarService;

  CheckpointService(this._fileService, this._isarService);

  String get _checkpointDir => _fileService.checkpointPath;
  static const int _maxCheckpoints = 2;
  static const int _daysBetweenCheckpoints = 7;

  /// Call on app startup to auto-save a snapshot if 7 days have passed
  Future<void> autoCheckpoint() async {
    try {
      final dir = Directory(_checkpointDir);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }

      final checkpoints = await _autoCheckpoints();
      
      bool shouldCreate = false;
      if (checkpoints.isEmpty) {
        shouldCreate = true;
      } else {
        // Check if oldest or newest? We check the newest to see if 7 days passed since last save
        final newest = checkpoints.first; // getCheckpoints returns sorted descending
        final daysSinceLast = DateTime.now().difference(newest.date).inDays;
        if (daysSinceLast >= _daysBetweenCheckpoints) {
          shouldCreate = true;
        }
      }

      if (shouldCreate) {
        debugPrint('CheckpointService: Creating new auto-checkpoint...');
        final dateStamp = DateFormat('yyyy-MM-dd_HHmm').format(DateTime.now());
        final snapshotPath = p.join(_checkpointDir, 'checkpoint_$dateStamp.isar');
        
        await _isarService.isar.copyToFile(snapshotPath);
        debugPrint('CheckpointService: Auto-checkpoint created at $snapshotPath');

        // Prune old checkpoints
        await _pruneCheckpoints();
      }
    } catch (e) {
      debugPrint('CheckpointService: Auto-checkpoint failed - $e');
    }
  }

  /// Kept apart from the weekly ones: the last [_maxBeforeUpdate] stay.
  static const int _maxBeforeUpdate = 2;

  /// The snapshot made before an app update (plan §5 step 4). Returns its
  /// path; throws when it could not be written or is empty, so the update
  /// does not start without it. It shows in the restore list like the others.
  Future<String> beforeUpdate(String version) async {
    final dir = Directory(_checkpointDir);
    if (!await dir.exists()) await dir.create(recursive: true);
    final safe = version.replaceAll(RegExp(r'[^0-9A-Za-z.]'), '_');
    final stamp = DateFormat('yyyy-MM-dd_HHmmss').format(DateTime.now());
    final path = p.join(_checkpointDir, 'before_update_${safe}_$stamp.isar');
    await _isarService.isar.copyToFile(path);
    final f = File(path);
    if (!await f.exists() || await f.length() == 0) {
      throw StateError('The backup file was not written.');
    }
    final old = (await getCheckpoints())
        .where((c) => p.basename(c.filePath).startsWith('before_update_'))
        .toList();
    for (final c in old.skip(_maxBeforeUpdate)) {
      try {
        await File(c.filePath).delete();
      } catch (_) {}
    }
    return path;
  }

  /// Get list of all available checkpoints, sorted newest first
  Future<List<CheckpointInfo>> getCheckpoints() async {
    final dir = Directory(_checkpointDir);
    if (!await dir.exists()) return [];

    final List<CheckpointInfo> checkpoints = [];
    final entities = dir.listSync();

    for (final entity in entities) {
      if (entity is File && entity.path.endsWith('.isar')) {
        final stat = await entity.stat();
        checkpoints.add(CheckpointInfo(
          filePath: entity.path,
          date: stat.modified,
          sizeBytes: stat.size,
        ));
      }
    }

    // Sort descending (newest first)
    checkpoints.sort((a, b) => b.date.compareTo(a.date));
    return checkpoints;
  }

  /// Weekly auto snapshots only (excludes pre_restore_/pre_rollback_ safety copies).
  Future<List<CheckpointInfo>> _autoCheckpoints() async =>
      (await getCheckpoints())
          .where((c) => p.basename(c.filePath).startsWith('checkpoint_'))
          .toList();

  /// Prune older checkpoints to keep only the most recent [_maxCheckpoints]
  Future<void> _pruneCheckpoints() async {
    final checkpoints = await _autoCheckpoints();
    if (checkpoints.length <= _maxCheckpoints) return;

    // Remove anything past the max count
    for (int i = _maxCheckpoints; i < checkpoints.length; i++) {
      final file = File(checkpoints[i].filePath);
      if (await file.exists()) {
        await file.delete();
        debugPrint('CheckpointService: Pruned old checkpoint ${file.path}');
      }
    }
  }

  /// Stage a checkpoint for restoration
  Future<bool> restoreFromCheckpoint(String checkpointPath) async {
    try {
      final sourceFile = File(checkpointPath);
      if (!await sourceFile.exists()) return false;

      // The live database stays open: the staged file is applied by
      // FileService.applyStagedRestore() on the next start.
      // 2. Prepare staging directory
      final stagingDir = Directory(_fileService.stagingPath);
      if (await stagingDir.exists()) {
        await stagingDir.delete(recursive: true);
      }
      await stagingDir.create(recursive: true);

      // 3. Copy checkpoint to RestoreStaging/database/default.isar
      final outputDir = Directory(p.join(stagingDir.path, 'database'));
      await outputDir.create(recursive: true);
      
      final outputPath = p.join(outputDir.path, 'default.isar');
      await sourceFile.copy(outputPath);

      // 4. NOTE: We do NOT extract media because checkpoints are DB only.
      // So Media directory stays completely untouched during checkpoint restore!

      debugPrint('CheckpointService: Checkpoint staged successfully. Restart required.');
      return true;
    } catch (e) {
      debugPrint('CheckpointService: Restore failed - $e');
      return false;
    }
  }
}
