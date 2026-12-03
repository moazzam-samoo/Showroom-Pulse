import 'dart:io';

import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:isar_community/isar.dart';
import 'package:path/path.dart' as p;

import '../../data/models/app_settings.dart';
import 'file_service.dart';
import 'isar_service.dart';

/// Where every generated PDF / ZIP is saved.
///
/// One place for all reports, statements and exports: the folder chosen in
/// Settings ("PDF download location"), or Documents when none is set, each
/// with a "Showroom Pulse PDFs" sub-folder. File names carry date AND time,
/// so a second report on the same day does not overwrite the first.
class PdfOutput {
  PdfOutput._();

  static const folderName = 'Showroom Pulse PDFs';

  static Future<String> outputDir() async {
    final isar = Get.find<IsarService>().isar;
    final settings = await isar.appSettings.where().findFirst();
    final base = (settings?.pdfDownloadLocation?.isNotEmpty ?? false)
        ? settings!.pdfDownloadLocation!
        : Get.find<FileService>().documentsPath;
    final dir = Directory(p.join(base, folderName));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir.path;
  }

  /// `<dir>/<baseName>_<yyyy-MM-dd_HHmmss>[ (n)].<ext>` that does not exist yet.
  static String uniquePath(String dir, String baseName, {String ext = '.pdf'}) {
    final stamp = DateFormat('yyyy-MM-dd_HHmmss').format(DateTime.now());
    var candidate = p.join(dir, '${baseName}_$stamp$ext');
    var n = 2;
    while (File(candidate).existsSync()) {
      candidate = p.join(dir, '${baseName}_$stamp ($n)$ext');
      n++;
    }
    return candidate;
  }
}

// Authored by: Moazzam Samoo
