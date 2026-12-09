import 'dart:io';

import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/core/services/file_service.dart';
import 'package:tahir_showroom/app/features/investment/domain/investment_service.dart';
import 'package:tahir_showroom/app/core/services/isar_service.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/investment.dart';
import 'package:tahir_showroom/app/data/models/sale.dart';
import 'package:tahir_showroom/app/data/models/customer.dart';
import 'package:get/get.dart';
import 'package:tahir_showroom/app/core/license/signed_license.dart';

/// A bike with the same engine or chassis number is already in the system.
class DuplicateBikeException implements Exception {
  final String message;
  DuplicateBikeException(this.message);
  @override
  String toString() => message;
}

class InventoryService {
  final IsarService _isarService = Get.find<IsarService>();

  InvestmentService get _invest =>
      Get.isRegistered<InvestmentService>() ? Get.find<InvestmentService>() : InvestmentService();

  /// Throws [DuplicateBikeException] if another bike already has this engine
  /// or chassis number.
  Future<void> ensureUniqueIdentifiers(String engine, String chassis) async {
    final isar = _isarService.isar;
    if (await isar.bikes.filter().engineNumberEqualTo(engine).findFirst() != null) {
      throw DuplicateBikeException('Bike with Engine No. $engine already exists');
    }
    if (await isar.bikes.filter().chassisNumberEqualTo(chassis).findFirst() != null) {
      throw DuplicateBikeException('Bike with Chassis No. $chassis already exists');
    }
  }

  /// Adds a single bike with its photos and, when [investmentAmount] > 0,
  /// pays for it from the capital pools. In this order:
  /// 1. duplicate engine/chassis check — before any file is written, because
  ///    photos are named after the engine number and would overwrite the
  ///    existing bike's photos;
  /// 2. photos copied into Media/Bikes (slow, so outside the transaction);
  /// 3. one write transaction: cash check, pool funding, bike and purchase
  ///    record (so two purchases cannot spend the same cash, and the bike
  ///    never exists without its purchase record).
  /// If step 3 fails, the photos written in step 2 are removed again.
  Future<Bike> addBikeWithMedia(
    Bike bike, {
    File? imageFile,
    File? cnicFrontFile,
    File? cnicBackFile,
    double investmentAmount = 0,
  }) async {
    SignedLicense.ensureWritable();
    final isar = _isarService.isar;
    final files = Get.find<FileService>();
    final engine = bike.engineNumber.trim();
    final chassis = bike.chassisNumber.trim();
    bike
      ..engineNumber = engine
      ..chassisNumber = chassis;

    await ensureUniqueIdentifiers(engine, chassis);

    final written = <String>[];
    try {
      if (imageFile != null) {
        bike.imageFilename = await files.saveBikeImage(imageFile, engine);
        written.add(bike.imageFilename!);
      }
      if (cnicFrontFile != null) {
        bike.purchaserCnicFrontFilename = await files.saveBikePurchaserCnic(cnicFrontFile, engine, 'front');
        written.add(bike.purchaserCnicFrontFilename!);
      }
      if (cnicBackFile != null) {
        bike.purchaserCnicBackFilename = await files.saveBikePurchaserCnic(cnicBackFile, engine, 'back');
        written.add(bike.purchaserCnicBackFilename!);
      }

      bike.investmentAmount = investmentAmount;
      await isar.writeTxn(() async {
        // re-check inside the transaction (another add may have just won)
        await ensureUniqueIdentifiers(engine, chassis);
        if (investmentAmount > 0) {
          await _invest.ensureCash(investmentAmount);
          final pools = {for (final p in await _invest.getCategoryFinancials()) p.category: p.available};
          final split = InvestmentService.splitAcrossPools(investmentAmount, pools);
          bike
            ..fundedByPersonal = split.personal
            ..fundedByPartnership = split.partnership
            ..fundedByOther = split.other
            ..fundedByLoan = split.loan;
        }
        await isar.bikes.put(bike);
        if (investmentAmount > 0) {
          await isar.investments.put(Investment()
            ..amount = investmentAmount
            ..date = DateTime.now()
            ..type = InvestmentTypeEnum.bikePurchase
            ..category = InvestmentCategoryEnum.other
            ..bikeId = bike.id
            ..description = 'Investment allocated to bike ID: ${bike.id}');
        }
      });
    } catch (_) {
      for (final name in written) {
        try {
          await File(files.getBikeImagePath(name)).delete();
        } catch (_) {}
      }
      rethrow;
    }
    return bike;
  }

  /// Get all bikes from the database
  Future<List<Bike>> getAllBikes() async {
    final isar = _isarService.isar;
    return await isar.bikes.where().findAll();
  }

  /// Get available bikes only
  Future<List<Bike>> getAvailableBikes() async {
    final isar = _isarService.isar;
    return await isar.bikes
        .filter()
        .statusEqualTo(BikeStatusEnum.available)
        .findAll();
  }

  /// Add a new bike to inventory
  Future<int> addBike(Bike bike) async {
    SignedLicense.ensureWritable();
    final isar = _isarService.isar;
    
    await ensureUniqueIdentifiers(bike.engineNumber, bike.chassisNumber);

    await isar.writeTxn(() async {
      await isar.bikes.put(bike);
    });

    return bike.id;
  }

  /// Update an existing bike
  Future<void> updateBike(Bike bike) async {
    SignedLicense.ensureWritable();
    final isar = _isarService.isar;
    await isar.writeTxn(() async {
      await isar.bikes.put(bike);
    });
  }

  /// Delete a bike. Only bikes still in stock can be deleted; a sold bike
  /// must have its sale deleted first (which frees it).
  Future<void> deleteBike(Id id) async {
    SignedLicense.ensureWritable();
    final isar = _isarService.isar;
    final bike = await isar.bikes.get(id);
    if (bike != null && bike.status != BikeStatusEnum.available) {
      throw StateError('This bike has been sold. Delete the sale first.');
    }
    await isar.writeTxn(() async {
      await isar.bikes.delete(id);
    });
  }

  /// Get Sale record for a specific bike
  Future<Sale?> getSaleByBikeId(int bikeId) async {
    final isar = _isarService.isar;
    return await isar.sales.filter().bikeIdEqualTo(bikeId).findFirst();
  }

  /// Get Customer record by ID
  Future<Customer?> getCustomerById(int customerId) async {
    final isar = _isarService.isar;
    return await isar.customers.get(customerId);
  }
}
