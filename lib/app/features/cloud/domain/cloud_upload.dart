import 'dart:io';

import 'package:isar_community/isar.dart';
import 'package:showroom_sync/showroom_sync.dart';
import 'package:tahir_showroom/app/features/investment/domain/investment_service.dart';
import 'package:tahir_showroom/app/features/sync/domain/publisher.dart';

import 'cloud_export.dart';
import 'cloud_totals.dart';

enum UploadStage { backup, uploading, checking, done }

/// The backup before the first upload could not be saved: nothing was sent.
class CloudBackupException implements Exception {
  const CloudBackupException();
  @override
  String toString() => 'The backup before the upload was not saved.';
}

class CloudUploadResult {
  const CloudUploadResult(this.run, [this.rows = const [], this.backupPath]);
  final PublishRun run;

  /// Where the backup made before the upload was saved.
  final String? backupPath;

  /// PC next to cloud; empty when the upload did not finish.
  final List<TotalsRow> rows;

  bool get allMatch => rows.isNotEmpty && rows.every((r) => r.matches);
}

/// Go Online step "Upload & check" (plan §4.6): publish everything this PC
/// has, read the whole cloud copy back and compare its totals with the
/// PC's. The PC data is only read, never changed, so a failure needs no
/// undo: the owner presses Retry.
class CloudUpload {
  CloudUpload(this.isar, this.investment, this.store,
      {required this.workspace, this.holdMarker, this.pageSize = 500, this.backup});

  final Isar isar;
  final InvestmentService investment;
  final SyncStore store;
  final String workspace;
  final File? holdMarker;
  final int pageSize;

  /// Saves a full backup of the PC and gives its path, or null when it
  /// failed (plan §12: backup, then upload). Runs before anything is sent.
  final Future<String?> Function()? backup;

  Future<CloudUploadResult> run({void Function(UploadStage)? onStage}) async {
    String? saved;
    final b = backup;
    if (b != null) {
      onStage?.call(UploadStage.backup);
      saved = await b();
      if (saved == null) throw const CloudBackupException();
    }
    onStage?.call(UploadStage.uploading);
    final run = await Publisher(isar, store, workspace: workspace, holdMarker: holdMarker).run();
    if (!run.synced) return CloudUploadResult(run, const [], saved);

    onStage?.call(UploadStage.checking);
    final List<SyncRecord> cloud;
    try {
      cloud = await CloudExport.readAll(store, workspace, pageSize: pageSize);
    } on SyncNetworkException {
      return CloudUploadResult(
          PublishRun(published: run.published, deleted: run.deleted, status: PublishStatus.offline), const [], saved);
    }
    final pc = await CloudTotals.ofPc(isar, investment);
    final rows = CloudTotals.compare(pc, CloudTotals.fromRecords(cloud));
    onStage?.call(UploadStage.done);
    return CloudUploadResult(run, rows, saved);
  }
}
// Authored by: Moazzam Samoo
