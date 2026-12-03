import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:isar_community/isar.dart';
import 'package:path/path.dart' as p;

import '../../data/models/app_settings.dart';
import '../../data/models/bike.dart';
import '../../data/models/customer.dart';
import '../../data/models/installment_contract.dart';
import '../../data/models/sale.dart';
import '../../data/models/witness.dart';
import 'file_service.dart';

/// Repairs media references written by older versions:
///
/// - bike image / purchaser CNIC fields that hold absolute paths are reduced
///   to bare filenames (the files always live in Media/Bikes)
/// - logo / owner picture paths pointing at an old data folder are moved to
///   the same file name under the current Media folder
/// - witness CNIC photos that were never copied into the app (only the file
///   picker's source path was stored) are copied into Media/Customers/<cnic>/Witness
///
/// Idempotent and cheap, so it runs on every start.
class MediaPathRepair {
  final Isar isar;
  final FileService fileService;

  MediaPathRepair(this.isar, this.fileService);

  static bool _isPath(String? v) =>
      v != null && (p.isAbsolute(v) || v.contains(r'\') || v.contains('/'));

  static String _base(String v) => p.windows.basename(v);

  /// Returns the number of records changed.
  Future<int> run() async {
    var changed = 0;
    try {
      changed += await _repairBikes();
      changed += await _repairSettings();
      changed += await _repairWitnesses();
    } catch (e) {
      debugPrint('MediaPathRepair failed: $e');
    }
    if (changed > 0) debugPrint('MediaPathRepair: fixed $changed records');
    return changed;
  }

  Future<int> _repairBikes() async {
    final bikes = await isar.bikes.where().findAll();
    final dirty = <Bike>[];
    for (final b in bikes) {
      var touched = false;
      if (_isPath(b.imageFilename)) {
        b.imageFilename = _base(b.imageFilename!);
        touched = true;
      }
      if (_isPath(b.purchaserCnicFrontFilename)) {
        b.purchaserCnicFrontFilename = _base(b.purchaserCnicFrontFilename!);
        touched = true;
      }
      if (_isPath(b.purchaserCnicBackFilename)) {
        b.purchaserCnicBackFilename = _base(b.purchaserCnicBackFilename!);
        touched = true;
      }
      if (touched) dirty.add(b);
    }
    if (dirty.isNotEmpty) {
      await isar.writeTxn(() => isar.bikes.putAll(dirty));
    }
    return dirty.length;
  }

  String? _relocate(String? stored, String subfolder) {
    if (stored == null || stored.isEmpty) return null;
    if (File(stored).existsSync()) return null;
    final candidate = p.join(fileService.mediaPath, subfolder, _base(stored));
    return File(candidate).existsSync() ? candidate : null;
  }

  Future<int> _repairSettings() async {
    final all = await isar.appSettings.where().findAll();
    final dirty = <AppSettings>[];
    for (final s in all) {
      final logo = _relocate(s.showroomLogoPath, 'Settings');
      final pic = _relocate(s.ownerProfilePicPath, 'Profile');
      if (logo != null) s.showroomLogoPath = logo;
      if (pic != null) s.ownerProfilePicPath = pic;
      if (logo != null || pic != null) dirty.add(s);
    }
    if (dirty.isNotEmpty) {
      await isar.writeTxn(() => isar.appSettings.putAll(dirty));
    }
    return dirty.length;
  }

  Future<String?> _customerCnicFor(Witness w) async {
    int? customerId;
    if (w.contractId > 0) {
      customerId = (await isar.installmentContracts.get(w.contractId))?.customerId;
    } else if (w.contractId < 0) {
      customerId = (await isar.sales.get(-w.contractId))?.customerId;
    }
    if (customerId == null) return null;
    return (await isar.customers.get(customerId))?.cnicNumber;
  }

  Future<String?> _importWitnessFile(String stored, String cnic, Witness w, String side) async {
    final witnessDir = await fileService.getWitnessMediaPath(cnic);
    final source = File(stored);
    if (source.existsSync()) {
      final name = 'witness_w${w.id}_$side${p.extension(stored).isEmpty ? '.jpg' : p.extension(stored)}';
      await source.copy(p.join(witnessDir, name));
      return name;
    }
    final inMedia = File(p.join(witnessDir, _base(stored)));
    return inMedia.existsSync() ? _base(stored) : null;
  }

  Future<int> _repairWitnesses() async {
    final witnesses = await isar.witness.where().findAll();
    final dirty = <Witness>[];
    for (final w in witnesses) {
      if (!_isPath(w.cnicFrontFilename) && !_isPath(w.cnicBackFilename)) continue;
      final cnic = await _customerCnicFor(w);
      if (cnic == null) continue;
      var touched = false;
      if (_isPath(w.cnicFrontFilename)) {
        final name = await _importWitnessFile(w.cnicFrontFilename!, cnic, w, 'front');
        if (name != null) {
          w.cnicFrontFilename = name;
          touched = true;
        }
      }
      if (_isPath(w.cnicBackFilename)) {
        final name = await _importWitnessFile(w.cnicBackFilename!, cnic, w, 'back');
        if (name != null) {
          w.cnicBackFilename = name;
          touched = true;
        }
      }
      if (touched) dirty.add(w);
    }
    if (dirty.isNotEmpty) {
      await isar.writeTxn(() => isar.witness.putAll(dirty));
    }
    return dirty.length;
  }
}

// Authored by: Moazzam Samoo
