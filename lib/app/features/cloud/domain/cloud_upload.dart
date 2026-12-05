import 'dart:io';

import 'package:isar_community/isar.dart';
import 'package:showroom_sync/showroom_sync.dart';
import 'package:tahir_showroom/app/features/investment/domain/investment_service.dart';
import 'package:tahir_showroom/app/features/sync/domain/publisher.dart';

import 'cloud_totals.dart';

enum UploadStage { uploading, checking, done }

class CloudUploadResult {
  const CloudUploadResult(this.run, [this.rows = const []]);
  final PublishRun run;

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
      {required this.workspace, this.holdMarker, this.pageSize = 500});

  final Isar isar;
  final InvestmentService investment;
  final SyncStore store;
  final String workspace;
  final File? holdMarker;
  final int pageSize;

  Future<CloudUploadResult> run({void Function(UploadStage)? onStage}) async {
    onStage?.call(UploadStage.uploading);
    final run = await Publisher(isar, store, workspace: workspace, holdMarker: holdMarker).run();
    if (!run.synced) return CloudUploadResult(run);

    onStage?.call(UploadStage.checking);
    final List<SyncRecord> cloud;
    try {
      cloud = await _readAll();
    } on SyncNetworkException {
      return CloudUploadResult(PublishRun(
          published: run.published, deleted: run.deleted, status: PublishStatus.offline));
    }
    final pc = await CloudTotals.ofPc(isar, investment);
    final rows = CloudTotals.compare(pc, CloudTotals.fromRecords(cloud));
    onStage?.call(UploadStage.done);
    return CloudUploadResult(run, rows);
  }

  /// Every record in the cloud, the latest version of each.
  Future<List<SyncRecord>> _readAll() async {
    final latest = <String, SyncRecord>{};
    var after = 0;
    while (true) {
      final page = await store.changesAfter(workspace, after, limit: pageSize);
      if (page.isEmpty) break;
      for (final r in page) {
        latest['${r.type}/${r.uid}'] = r;
        if (r.seq > after) after = r.seq;
      }
      // A short page does not mean the end (a store may filter); only an
      // empty one does.
    }
    return latest.values.toList();
  }
}
// Authored by: Moazzam Samoo
