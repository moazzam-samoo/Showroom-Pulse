import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:get/get.dart';
import 'package:isar_community/isar.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tahir_showroom/app/data/models/sync_key.dart';
import 'package:tahir_showroom/app/core/services/file_service.dart';
import 'package:tahir_showroom/app/core/services/isar_service.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/customer.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';
import 'package:tahir_showroom/app/data/models/sale.dart';

bool _isarCoreReady = false;

/// Locates libisar.dll shipped by isar_community_flutter_libs via .dart_tool/package_config.json.
String _isarDllPath() {
  final config = jsonDecode(
    File('.dart_tool/package_config.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final pkg = (config['packages'] as List)
      .cast<Map<String, dynamic>>()
      .firstWhere((e) => e['name'] == 'isar_community_flutter_libs');
  final root = Uri.parse(pkg['rootUri'] as String);
  final rootPath = root.isAbsolute
      ? root.toFilePath()
      : p.normalize(p.join('.dart_tool', root.toFilePath()));
  return p.join(rootPath, 'windows', 'libisar.dll');
}

/// A fresh, isolated app environment: temp root folder, real Isar DB,
/// FileService + IsarService registered in GetX.
class TestEnv {
  final Directory root;
  final FileService fileService;
  final IsarService isarService;

  TestEnv._(this.root, this.fileService, this.isarService);

  Isar get isar => isarService.isar;

  static Future<TestEnv> create() async {
    if (!_isarCoreReady) {
      await Isar.initializeIsarCore(
        libraries: {Abi.windowsX64: _isarDllPath()},
      );
      _isarCoreReady = true;
    }
    SharedPreferences.setMockInitialValues({});
    Get.testMode = true;
    Get.reset();
    SyncKeys.branchId = ''; // no main branch leaks between tests

    final root = await Directory.systemTemp.createTemp('showroom_test_');
    final fs = await FileService().initWithRoot(root.path);
    Get.put<FileService>(fs);
    final isar = await IsarService().init();
    Get.put<IsarService>(isar);
    return TestEnv._(root, fs, isar);
  }

  Future<void> dispose() async {
    try {
      if (isarService.isar.isOpen) await isarService.isar.close();
    } catch (_) {}
    Get.reset();
    try {
      await root.delete(recursive: true);
    } catch (_) {}
  }

  // ---------- fixtures ----------

  Future<Bike> addBike({
    String engine = 'ENG1',
    String chassis = 'CH1',
    String maker = 'Honda',
    String hp = 'CG125',
    double purchase = 100000,
    double price = 150000,
    BikeStatusEnum status = BikeStatusEnum.available,
    BikeConditionEnum condition = BikeConditionEnum.newBike,
    String? imageFilename,
  }) async {
    final b = Bike()
      ..engineNumber = engine
      ..chassisNumber = chassis
      ..model = maker
      ..brand = hp
      ..color = 'Red'
      ..modelYear = 2025
      ..purchasePrice = purchase
      ..cashSalePrice = price
      ..status = status
      ..condition = condition
      ..imageFilename = imageFilename;
    await isar.writeTxn(() => isar.bikes.put(b));
    return b;
  }

  Future<Customer> addCustomer({
    String name = 'Ali Khan',
    String cnic = '35201-1234567-1',
  }) async {
    final c = Customer()
      ..fullName = name
      ..cnicNumber = cnic
      ..phoneNumber = '0300-1234567';
    await isar.writeTxn(() => isar.customers.put(c));
    return c;
  }

  /// Creates an installment sale + contract the same way NewSaleController does.
  Future<InstallmentContract> addContract({
    required Bike bike,
    required Customer customer,
    double total = 130000,
    double down = 10000,
    int months = 12,
    double emi = 10000,
    DateTime? contractDate,
    DateTime? firstDueDate,
    ContractStatusEnum status = ContractStatusEnum.active,
  }) async {
    final cDate = contractDate ?? DateTime(2026, 1, 10);
    final first = firstDueDate ?? DateTime(2026, 2, 10);
    final contract = InstallmentContract()
      ..bikeId = bike.id
      ..customerId = customer.id
      ..cashPrice = bike.cashSalePrice
      ..totalMarkupAmount = total - bike.cashSalePrice
      ..totalAmount = total
      ..downPayment = down
      ..months = months
      ..monthlyEMI = emi
      ..contractDate = cDate
      ..firstDueDate = first
      ..nextDueDate = first
      ..dayOfMonth = first.day
      ..totalPaid = down
      ..paymentsMade = 0
      ..status = status;
    await isar.writeTxn(() async {
      await isar.installmentContracts.put(contract);
      final sale = Sale()
        ..saleDate = cDate
        ..saleType = SaleType.installment
        ..bikeId = bike.id
        ..customerId = customer.id
        ..totalAmount = total
        ..receivedAmount = down
        ..installmentContractId = contract.id;
      await isar.sales.put(sale);
      bike.status = BikeStatusEnum.installment;
      await isar.bikes.put(bike);
    });
    return contract;
  }
}
