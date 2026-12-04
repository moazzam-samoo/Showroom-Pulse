import 'package:get/get.dart';
import 'package:isar_community/isar.dart';

import '../../data/models/isar_schemas.dart';
import '../license/signed_license.dart';
import 'file_service.dart';

/// IsarService - Handles Isar database operations
///
/// Database is stored in Documents/ShowroomPulse/Database/
class IsarService extends GetxService {
  late Isar _isar;
  
  Isar get isar => _isar;

  /// Allows BackupService to inject a new Isar instance after import
  void setIsar(Isar isar) {
    _isar = isar;
  }

  /// Initialize the Isar database
  Future<IsarService> init() async {
    final fileService = Get.find<FileService>();
    
    _isar = await Isar.open(
      allSchemas,
      directory: fileService.databasePath,
      name: 'default',
    );
    
    return this;
  }

  /// Close the database
  Future<void> close() async {
    await _isar.close();
  }

  /// Factory reset: deletes all data. Refused on a read-only license. The
  /// cloud publish is held, so an empty PC never wipes the online copy.
  Future<void> clearAllData() async {
    SignedLicense.ensureWritable();
    await Get.find<FileService>().cloudPublishHoldMarker.writeAsString('factory reset', flush: true);
    await _isar.writeTxn(() async {
      await _isar.clear();
    });
  }
}

// Authored by: Moazzam Samoo
