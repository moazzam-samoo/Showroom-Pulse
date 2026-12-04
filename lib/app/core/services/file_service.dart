import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// FileService - Handles Windows file system operations
///
/// Creates and manages the ShowroomPulse directory structure in Documents:
/// ShowroomPulse/
/// ├── Database/
/// └── Media/
///     ├── Bikes/
///     └── Customers/
class FileService extends GetxService {
  late String _rootPath;
  late String _documentsPath;
  
  String get rootPath => _rootPath;
  String get documentsPath => _documentsPath;
  String get databasePath => p.join(_rootPath, 'Database');
  String get checkpointPath => p.join(_rootPath, 'Checkpoints');
  String get stagingPath => p.join(_rootPath, 'RestoreStaging');
  File get receiptSeriesResetMarker => File(p.join(_rootPath, 'reset_tax_receipt_series'));

  /// Present after a backup restore, checkpoint restore or factory reset:
  /// the cloud publisher sends nothing until the owner releases it.
  File get cloudPublishHoldMarker => File(p.join(_rootPath, 'cloud_publish_hold'));
  String get mediaPath => p.join(_rootPath, 'Media');
  String get bikesMediaPath => p.join(mediaPath, 'Bikes');
  String get customersMediaPath => p.join(mediaPath, 'Customers');
  String get profileMediaPath => p.join(mediaPath, 'Profile');
 
  /// Initialize the file service and create directory structure
  Future<FileService> init() async {
    // Get Documents directory
    final documentsDir = await getApplicationDocumentsDirectory();
    _documentsPath = documentsDir.path;
    _rootPath = await _resolveRootPath(_documentsPath);

    // Create directory structure
    await _createDirectoryStructure();

    // A checkpoint rollback staged before the last restart is applied here,
    // before IsarService opens the database.
    await applyStagedRestore();

    return this;
  }

  /// Initialize against an explicit root folder (used by tests and tools).
  Future<FileService> initWithRoot(String rootPath) async {
    _documentsPath = rootPath;
    _rootPath = rootPath;
    await _createDirectoryStructure();
    return this;
  }

  /// Resolves the app's root data folder, migrating from the legacy
  /// "TahirShowroom" folder name to "ShowroomPulse" on first launch after
  /// the rebrand. The migration is a same-volume directory rename (atomic,
  /// instant regardless of database size). If it fails for any reason
  /// (e.g. a locked file), we fall back to the legacy folder rather than
  /// risk ever orphaning existing customer/sales data.
  Future<String> _resolveRootPath(String documentsPath) async {
    final newRoot = p.join(documentsPath, 'ShowroomPulse');
    final legacyRoot = p.join(documentsPath, 'TahirShowroom');

    if (await Directory(newRoot).exists()) {
      return newRoot;
    }

    final legacyDir = Directory(legacyRoot);
    if (await legacyDir.exists()) {
      try {
        await legacyDir.rename(newRoot);
        debugPrint('FileService: Migrated data folder TahirShowroom -> ShowroomPulse');
        return newRoot;
      } catch (e) {
        debugPrint('FileService: Migration to ShowroomPulse failed, staying on legacy folder — $e');
        return legacyRoot;
      }
    }

    return newRoot;
  }

  /// Applies a checkpoint staged by CheckpointService.restoreFromCheckpoint.
  /// Must run before the database is opened.
  Future<void> applyStagedRestore() async {
    final staged = File(p.join(stagingPath, 'database', 'default.isar'));
    if (!await staged.exists()) return;
    try {
      await Directory(databasePath).create(recursive: true);
      final live = File(p.join(databasePath, 'default.isar'));
      if (await live.exists()) {
        // keep the replaced DB as a safety copy
        await Directory(checkpointPath).create(recursive: true);
        final stamp = DateTime.now().millisecondsSinceEpoch;
        await live.copy(p.join(checkpointPath, 'pre_rollback_$stamp.isar'));
      }
      final lock = File(p.join(databasePath, 'default.isar.lock'));
      if (await lock.exists()) await lock.delete();
      await receiptSeriesResetMarker.writeAsString('checkpoint restore', flush: true);
      await cloudPublishHoldMarker.writeAsString('checkpoint restore', flush: true);
      await staged.copy(live.path);
      await Directory(stagingPath).delete(recursive: true);
      debugPrint('FileService: applied staged checkpoint restore');
    } catch (e) {
      debugPrint('FileService: failed to apply staged restore — $e');
    }
  }

  /// Creates the required directory structure if it doesn't exist
  Future<void> _createDirectoryStructure() async {
    final directories = [
      _rootPath,
      databasePath,
      checkpointPath,
      mediaPath,
      bikesMediaPath,
      customersMediaPath,
    ];

    for (final dir in directories) {
      final directory = Directory(dir);
      if (!await directory.exists()) {
        await directory.create(recursive: true);
      }
    }
  }

  /// Get the path for a customer's media folder (created by CNIC)
  Future<String> getCustomerMediaPath(String cnic) async {
    // Sanitize CNIC for folder name (remove special characters)
    final sanitizedCnic = cnic.replaceAll(RegExp(r'[^a-zA-Z0-9-]'), '');
    final customerPath = p.join(customersMediaPath, sanitizedCnic);
    
    final directory = Directory(customerPath);
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    
    return customerPath;
  }

  /// Get the path for a customer's witness folder
  Future<String> getWitnessMediaPath(String customerCnic) async {
    final customerPath = await getCustomerMediaPath(customerCnic);
    final witnessPath = p.join(customerPath, 'Witness');
    
    final directory = Directory(witnessPath);
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    
    return witnessPath;
  }

  /// Compress and resize an image before storage
  /// Returns the compressed file, or original on failure
  Future<File> _compressImage(
    File sourceFile, {
    int maxWidth = 1200,
    int quality = 75,
  }) async {
    try {
      final bytes = await sourceFile.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return sourceFile;

      img.Image resized = decoded;
      if (decoded.width > maxWidth) {
        resized = img.copyResize(decoded, width: maxWidth);
      }

      final compressed = img.encodeJpg(resized, quality: quality);
      final tempPath = '${sourceFile.path}_compressed.jpg';
      final tempFile = File(tempPath);
      await tempFile.writeAsBytes(compressed);

      final originalSize = await sourceFile.length();
      final compressedSize = await tempFile.length();
      debugPrint(
        'FileService: Compressed image '
        '${(originalSize / 1024).toStringAsFixed(0)} KB → '
        '${(compressedSize / 1024).toStringAsFixed(0)} KB '
        '(${(100 - compressedSize * 100 / originalSize).toStringAsFixed(0)}% reduction)',
      );

      return tempFile;
    } catch (e) {
      debugPrint('FileService: Image compression failed, using original — $e');
      return sourceFile;
    }
  }

  /// Clean up temporary compressed files
  Future<void> _cleanupTemp(File compressedFile, File originalFile) async {
    if (compressedFile.path != originalFile.path) {
      try {
        await compressedFile.delete();
      } catch (_) {}
    }
  }

  /// Save a bike image to Media/Bikes/[engineNumber].jpg
  Future<String> saveBikeImage(File sourceFile, String engineNumber) async {
    final compressed = await _compressImage(sourceFile);
    const filename = '.jpg';
    final destFilename = 'bike_$engineNumber$filename';
    final destPath = p.join(bikesMediaPath, destFilename);
    
    await compressed.copy(destPath);
    await _cleanupTemp(compressed, sourceFile);
    
    return destFilename;
  }

  /// Save a bike purchaser's CNIC image (front or back)
  Future<String> saveBikePurchaserCnic(File sourceFile, String engineNumber, String side) async {
    final compressed = await _compressImage(sourceFile);
    final filename = 'purchaser_cnic_${side}_$engineNumber.jpg';
    final destPath = p.join(bikesMediaPath, filename);
    
    await compressed.copy(destPath);
    await _cleanupTemp(compressed, sourceFile);
    
    return filename;
  }

  /// Save a customer image (profile, cnic_front, cnic_back)
  Future<String> saveCustomerImage(
    File sourceFile,
    String cnic,
    String imageType, {
    String? tag,
  }) async {
    final customerPath = await getCustomerMediaPath(cnic);
    final compressed = await _compressImage(sourceFile);
    final filename = tag == null ? '$imageType.jpg' : '${imageType}_$tag.jpg';
    final destPath = p.join(customerPath, filename);
    
    await compressed.copy(destPath);
    await _cleanupTemp(compressed, sourceFile);
    
    return filename;
  }

  /// Save a witness CNIC image (side = 'front' | 'back') into
  /// Media/Customers/<cnic>/Witness/. [tag] keeps files of different sales
  /// to the same customer apart.
  Future<String> saveWitnessImage(
    File sourceFile,
    String customerCnic,
    int witnessIndex, {
    String side = 'front',
    String? tag,
  }) async {
    final witnessPath = await getWitnessMediaPath(customerCnic);
    final compressed = await _compressImage(sourceFile);
    final unique = tag ?? DateTime.now().millisecondsSinceEpoch.toString();
    final filename = 'witness_${unique}_${witnessIndex}_$side.jpg';
    final destPath = p.join(witnessPath, filename);
    
    await compressed.copy(destPath);
    await _cleanupTemp(compressed, sourceFile);
    
    return filename;
  }



  /// Get the Settings media folder (creating it if needed)
  Future<Directory> _getSettingsMediaDir() async {
    final path = p.join(mediaPath, 'Settings');
    final directory = Directory(path);
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    return directory;
  }

  /// Save showroom logo. Uses a unique, timestamped filename per upload
  /// (instead of a fixed name) so Flutter's image cache always treats a
  /// re-uploaded logo as a new image — a fixed filename gets silently
  /// served from cache after being overwritten until the app restarts.
  /// Pass [previousPath] to clean up the old logo file after a successful save.
  Future<String?> saveShowroomLogo(File sourceFile, {String? previousPath}) async {
    try {
      final settingsDir = await _getSettingsMediaDir();
      final ext = p.extension(sourceFile.path).isNotEmpty
          ? p.extension(sourceFile.path)
          : '.jpg';
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final logoPath = p.join(settingsDir.path, 'logo_$timestamp$ext');

      final savedFile = await sourceFile.copy(logoPath);

      if (previousPath != null && previousPath != savedFile.path) {
        final oldFile = File(previousPath);
        if (await oldFile.exists()) {
          try {
            await oldFile.delete();
          } catch (_) {}
        }
      }

      return savedFile.path;
    } catch (e) {
      debugPrint('Error saving showroom logo: $e');
      return null;
    }
  }

  /// Get the Profile media folder (creating it if needed)
  Future<Directory> _getProfileMediaDir() async {
    final directory = Directory(profileMediaPath);
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    return directory;
  }

  /// Save the owner's profile picture. Uses a unique, timestamped filename
  /// per upload for the same reason as [saveShowroomLogo]. Pass
  /// [previousPath] to clean up the old picture after a successful save.
  Future<String?> saveOwnerProfilePicture(File sourceFile, {String? previousPath}) async {
    try {
      final profileDir = await _getProfileMediaDir();
      final ext = p.extension(sourceFile.path).isNotEmpty
          ? p.extension(sourceFile.path)
          : '.jpg';
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final destPath = p.join(profileDir.path, 'profile_$timestamp$ext');

      final savedFile = await sourceFile.copy(destPath);

      if (previousPath != null && previousPath != savedFile.path) {
        final oldFile = File(previousPath);
        if (await oldFile.exists()) {
          try {
            await oldFile.delete();
          } catch (_) {}
        }
      }

      return savedFile.path;
    } catch (e) {
      debugPrint('Error saving owner profile picture: $e');
      return null;
    }
  }

  // --- Supplier Media ---

  String get suppliersMediaPath => p.join(mediaPath, 'Suppliers');

  /// Get (and create) the path for a supplier's media folder
  /// Folder name for a supplier: the name reduced to [a-zA-Z0-9-]. A name
  /// with no such characters (e.g. written in Urdu) used to become "" — i.e.
  /// the Suppliers folder itself — so it gets a stable hash-based name.
  String supplierFolderName(String supplierName) {
    final sanitized = supplierName.replaceAll(RegExp(r'[^a-zA-Z0-9-]'), '');
    if (sanitized.isNotEmpty) return sanitized;
    final hash = sha1.convert(utf8.encode(supplierName.trim())).toString();
    return 'supplier-${hash.substring(0, 10)}';
  }

  /// Older versions stored files of such suppliers directly in Suppliers/.
  String _supplierFileWithLegacyFallback(String supplierName, String sub, String filename) {
    final current = p.join(suppliersMediaPath, supplierFolderName(supplierName), sub, filename);
    if (File(current).existsSync()) return current;
    final legacy = p.join(suppliersMediaPath, sub, filename);
    return File(legacy).existsSync() ? legacy : current;
  }

  Future<String> getSupplierBasePath(String supplierName) async {
    final path = p.join(suppliersMediaPath, supplierFolderName(supplierName));
    
    if (!await Directory(path).exists()) {
      await Directory(path).create(recursive: true);
    }
    return path;
  }

  /// Deletes a supplier's media folder. Pass [stillUsedByOthers] when
  /// another supplier with the same folder name still exists.
  Future<void> deleteSupplierDirectory(String supplierName, {bool stillUsedByOthers = false}) async {
    if (stillUsedByOthers) return;
    final path = p.join(suppliersMediaPath, supplierFolderName(supplierName));
    if (p.equals(path, suppliersMediaPath)) return; // never the root
    final directory = Directory(path);
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  }

  Future<void> renameSupplierDirectory(String oldName, String newName) async {
    final oldFolder = supplierFolderName(oldName);
    final newFolder = supplierFolderName(newName);
    if (oldFolder == newFolder) return; // No change in folder name

    final oldDir = Directory(p.join(suppliersMediaPath, oldFolder));
    final newPath = p.join(suppliersMediaPath, newFolder);
    if (await Directory(newPath).exists()) {
      // Another supplier already uses that folder: do not merge or crash.
      debugPrint('FileService: supplier folder $newFolder exists, keeping $oldFolder');
      return;
    }
    if (await oldDir.exists()) {
      await oldDir.rename(newPath);
    }
  }

  /// Save supplier profile picture
  /// Path: Media/Suppliers/{Name}/Profile/profile.jpg
  Future<String> saveSupplierProfile(File sourceFile, String supplierName) async {
    final basePath = await getSupplierBasePath(supplierName);
    final profilePath = p.join(basePath, 'Profile');
    
    if (!await Directory(profilePath).exists()) {
      await Directory(profilePath).create(recursive: true);
    }

    final compressed = await _compressImage(sourceFile);
    const filename = 'profile.jpg';
    final destPath = p.join(profilePath, filename);
    
    await compressed.copy(destPath);
    await _cleanupTemp(compressed, sourceFile);
    return filename;
  }

  /// Save supplier CNIC picture
  /// Path: Media/Suppliers/{Name}/CNIC/cnic.jpg
  Future<String> saveSupplierCnic(File sourceFile, String supplierName) async {
    final basePath = await getSupplierBasePath(supplierName);
    final cnicPath = p.join(basePath, 'CNIC');
    
    if (!await Directory(cnicPath).exists()) {
      await Directory(cnicPath).create(recursive: true);
    }

    final compressed = await _compressImage(sourceFile);
    const filename = 'cnic.jpg';
    final destPath = p.join(cnicPath, filename);
    
    await compressed.copy(destPath);
    await _cleanupTemp(compressed, sourceFile);
    return filename;
  }

  /// Save purchase batch invoice image
  /// Path: Media/Suppliers/{Name}/{YYYY-MM-DD}/inv_{batchId}.jpg
  Future<String> saveInvoiceImage(File sourceFile, String supplierName, String batchId, {DateTime? date}) async {
    final basePath = await getSupplierBasePath(supplierName);
    
    // Date folder = the batch purchase date (that is what lookups use)
    final dateFolder = _dateFolder(date ?? DateTime.now());
    final invoicePath = p.join(basePath, dateFolder);

    if (!await Directory(invoicePath).exists()) {
      await Directory(invoicePath).create(recursive: true);
    }

    final compressed = await _compressImage(sourceFile);
    final filename = 'inv_$batchId.jpg';
    // Store relative path from Supplier Base for easier retrieval or just use logic?
    // User asked for "one dated folder of sales that have receipt".
    // We will return the relative path from the Supplier Base so we can find it later easily,
    // OR we just store the filename and reconstructed the path if we have the date?
    // PurchaseBatch model has `billImageFilename`.
    // It has `purchaseDate`.
    // So we can reconstruct `Suppliers/{Name}/{Date}/Filename`.
    
    final destPath = p.join(invoicePath, filename);
    await compressed.copy(destPath);
    await _cleanupTemp(compressed, sourceFile);
    return filename;
  }

  // --- Retrievers ---

  Future<String> getSupplierProfilePath(String supplierName, String filename) async {
    final basePath = await getSupplierBasePath(supplierName);
    return p.join(basePath, 'Profile', filename);
  }

  Future<String> getSupplierCnicPath(String supplierName, String filename) async {
    final basePath = await getSupplierBasePath(supplierName);
    return p.join(basePath, 'CNIC', filename);
  }

  Future<String> getInvoiceImagePath(String supplierName, DateTime date, String filename) async {
    final basePath = await getSupplierBasePath(supplierName);
    final dateFolder = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    return p.join(basePath, dateFolder, filename);
  }

  /// Check if a file exists
  Future<bool> fileExists(String path) async {
    return await File(path).exists();
  }

  /// Delete a file
  Future<void> deleteFile(String path) async {
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  }

  /// Rename a batch directory when the date changes
  Future<void> renameBatchDirectory(String supplierName, DateTime oldDate, DateTime newDate) async {
    final basePath = await getSupplierBasePath(supplierName);
    final oldFolderName = '${oldDate.year}-${oldDate.month.toString().padLeft(2, '0')}-${oldDate.day.toString().padLeft(2, '0')}';
    final newFolderName = '${newDate.year}-${newDate.month.toString().padLeft(2, '0')}-${newDate.day.toString().padLeft(2, '0')}';

    final oldPath = p.join(basePath, oldFolderName);
    final newPath = p.join(basePath, newFolderName);

    if (oldPath != newPath && await Directory(oldPath).exists()) {
       await Directory(oldPath).rename(newPath);
    }
  }

  String _sanitizeCnic(String cnic) => cnic.replaceAll(RegExp(r'[^a-zA-Z0-9-]'), '');

  String _dateFolder(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Moves a customer's photo folder when their CNIC is edited. Throws
  /// [StateError] if the new CNIC already has a folder with files in it.
  Future<void> moveCustomerMedia(String oldCnic, String newCnic) async {
    final from = Directory(p.join(customersMediaPath, _sanitizeCnic(oldCnic)));
    final to = Directory(p.join(customersMediaPath, _sanitizeCnic(newCnic)));
    if (from.path == to.path || !await from.exists()) return;
    if (await to.exists()) {
      if (to.listSync().isNotEmpty) {
        throw StateError('Media folder for CNIC $newCnic already exists');
      }
      await to.delete();
    }
    await from.rename(to.path);
  }

  /// Deletes only this batch's invoice (other batches of the same supplier
  /// and day share the date folder).
  Future<void> deleteBatchInvoice(String supplierName, DateTime date, String filename) async {
    final file = File(await getInvoiceImagePath(supplierName, date, filename));
    if (await file.exists()) await file.delete();
    final folder = file.parent;
    if (await folder.exists() && folder.listSync().isEmpty) await folder.delete();
  }

  /// Moves a batch invoice to another supplier and/or date folder.
  Future<void> moveInvoice({
    required String fromSupplier,
    required DateTime fromDate,
    required String toSupplier,
    required DateTime toDate,
    required String filename,
  }) async {
    final from = File(await getInvoiceImagePath(fromSupplier, fromDate, filename));
    if (!await from.exists()) return;
    final to = File(await getInvoiceImagePath(toSupplier, toDate, filename));
    if (from.path == to.path) return;
    await to.parent.create(recursive: true);
    await from.copy(to.path);
    await from.delete();
    final oldFolder = from.parent;
    if (await oldFolder.exists() && oldFolder.listSync().isEmpty) await oldFolder.delete();
  }

  /// Moves only this batch's invoice to the folder of its new date.
  Future<void> moveBatchInvoice(String supplierName, DateTime oldDate, DateTime newDate, String filename) async {
    final from = File(await getInvoiceImagePath(supplierName, oldDate, filename));
    if (!await from.exists()) return;
    final to = File(await getInvoiceImagePath(supplierName, newDate, filename));
    if (from.path == to.path) return;
    await to.parent.create(recursive: true);
    await from.rename(to.path);
    final oldFolder = from.parent;
    if (await oldFolder.exists() && oldFolder.listSync().isEmpty) await oldFolder.delete();
  }

  /// Delete a batch directory
  Future<void> deleteBatchDirectory(String supplierName, DateTime date) async {
    final basePath = await getSupplierBasePath(supplierName);
    final folderName = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final path = p.join(basePath, folderName);

    if (await Directory(path).exists()) {
      await Directory(path).delete(recursive: true);
    }
  }

  /// Resolves a stored media reference inside [dir].
  ///
  /// The DB should hold bare filenames, but older versions stored absolute
  /// paths (which break after the data folder is renamed or restored on
  /// another PC). An absolute path that still exists is used as-is;
  /// otherwise its file name is looked up in [dir].
  String resolveMediaIn(String dir, String stored) {
    final looksLikePath =
        p.isAbsolute(stored) || stored.contains(r'\') || stored.contains('/');
    if (looksLikePath) {
      if (File(stored).existsSync()) return stored;
      return p.join(dir, p.windows.basename(stored));
    }
    return p.join(dir, stored);
  }

  /// Full path for a stored bike media reference (image or purchaser CNIC),
  /// or null when nothing is stored. Use this in widgets.
  static String? bikeMedia(String? stored) {
    if (stored == null || stored.isEmpty) return null;
    return Get.find<FileService>().getBikeImagePath(stored);
  }

  /// Get full path to a bike image from its stored filename
  String getBikeImagePath(String filename) {
    return resolveMediaIn(bikesMediaPath, filename);
  }

  /// Alias for consistency in the UI
  String getBikeImagePathSync(String filename) => getBikeImagePath(filename);

  /// Get full path to a customer profile image from filename and CNIC
  String getCustomerProfileImagePath(String filename, String cnic) {
    final sanitizedCnic = cnic.replaceAll(RegExp(r'[^a-zA-Z0-9-]'), '');
    return resolveMediaIn(p.join(customersMediaPath, sanitizedCnic), filename);
  }

  /// Get full path to a witness CNIC image from filename and customer CNIC
  String getWitnessCnicImagePath(String filename, String customerCnic) {
    final sanitizedCnic = customerCnic.replaceAll(RegExp(r'[^a-zA-Z0-9-]'), '');
    return resolveMediaIn(p.join(customersMediaPath, sanitizedCnic, 'Witness'), filename);
  }

  /// Get full path to a supplier profile image synchronously
  String getSupplierProfileImagePathSync(String filename, String supplierName) =>
      _supplierFileWithLegacyFallback(supplierName, 'Profile', filename);

  /// Get full path to a supplier CNIC image synchronously
  String getSupplierCnicImagePathSync(String filename, String supplierName) =>
      _supplierFileWithLegacyFallback(supplierName, 'CNIC', filename);

  /// Batch compress all existing historical media files
  Future<void> compressHistoricalMedia({
    void Function(int total, int processed)? onProgress,
  }) async {
    final mediaDirectory = Directory(mediaPath);
    if (!await mediaDirectory.exists()) return;

    final files = mediaDirectory.listSync(recursive: true).whereType<File>().toList();
    // Filter for common image extensions
    // Only JPEG photos wider than the target size. PNG/WebP (e.g. the logo)
    // keep their format and transparency, and already-small JPEGs are not
    // re-encoded again on every run (each re-encode loses quality).
    final imageFiles = <File>[];
    for (final f in files) {
      final ext = p.extension(f.path).toLowerCase();
      if (f.path.endsWith('_compressed.jpg')) continue;
      if (ext != '.jpg' && ext != '.jpeg') continue;
      try {
        final decoded = img.decodeImage(await f.readAsBytes());
        if (decoded != null && decoded.width > 1200) imageFiles.add(f);
      } catch (_) {}
    }

    int processed = 0;
    // Call progress immediately with 0 processed if there are files
    if (onProgress != null && imageFiles.isNotEmpty) {
      onProgress(imageFiles.length, 0);
    }

    for (final file in imageFiles) {
      final compressedFile = await _compressImage(file);
      
      if (compressedFile.path != file.path) {
        try {
          await file.delete();
          await compressedFile.rename(file.path);
        } catch (e) {
          debugPrint('FileService: Failed to replace original image: $e');
        }
      }
      
      processed++;
      if (onProgress != null) onProgress(imageFiles.length, processed);
    }
  }

  /// Pick an image from gallery/filesystem
  Future<File?> pickImage() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.image,
      );

      if (result != null && result.files.single.path != null) {
        return File(result.files.single.path!);
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
    }
    return null;
  }
}

// Authored by: Moazzam Samoo
