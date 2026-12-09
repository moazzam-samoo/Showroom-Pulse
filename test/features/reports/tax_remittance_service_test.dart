import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/core/services/isar_service.dart';
import 'package:tahir_showroom/app/data/models/sales_tax.dart';
import 'package:tahir_showroom/app/features/reports/domain/tax_remittance_service.dart';

import '../../helpers/test_env.dart';

/// Tax paid to the authority (Reports → Taxes). A remittance only lowers the
/// tax liability; it never touches cash, pools or sales.
void main() {
  late TestEnv env;
  late Isar isar;
  late TaxRemittanceService service;

  setUp(() async {
    env = await TestEnv.create();
    isar = Get.find<IsarService>().isar;
    service = TaxRemittanceService(isar);
  });
  tearDown(() => env.dispose());

  TaxRemittance remittance({int paisa = 100000, bool federal = true, String ref = 'PSID-1'}) => TaxRemittance()
    ..date = DateTime(2026, 12, 9)
    ..federal = federal
    ..amountPaisa = paisa
    ..reference = ref;

  Future<void> receipt({required int federalPaisa, int otherPaisa = 0, bool cancelled = false}) =>
      isar.writeTxn(() => isar.saleTaxRecords.put(SaleTaxRecord()
        ..saleId = 1
        ..receiptNumber = 'R-${DateTime.now().microsecondsSinceEpoch}'
        ..issuedAt = DateTime(2026, 12, 1)
        ..cancelledAt = cancelled ? DateTime(2026, 12, 2) : null
        ..lines = [
          SaleTaxLine()
            ..name = 'Sales tax'
            ..federal = true
            ..amountPaisa = federalPaisa,
          if (otherPaisa > 0)
            SaleTaxLine()
              ..name = 'Other'
              ..federal = false
              ..amountPaisa = otherPaisa,
        ]));

  test('a new remittance is saved', () async {
    await service.save(remittance());
    final all = await isar.taxRemittances.where().findAll();
    expect(all.single.amountPaisa, 100000);
    expect(all.single.reference, 'PSID-1');
  });

  test('an edit changes the same record and keeps its uid', () async {
    await service.save(remittance());
    final saved = (await isar.taxRemittances.where().findAll()).single;
    final uid = saved.uid;

    final edited = (await service.byId(saved.id))!
      ..amountPaisa = 250000
      ..reference = 'PSID-2'
      ..federal = false;
    await service.save(edited);

    final all = await isar.taxRemittances.where().findAll();
    expect(all, hasLength(1));
    expect((all.single.uid, all.single.amountPaisa, all.single.reference, all.single.federal),
        (uid, 250000, 'PSID-2', false));
  });

  test('delete removes it', () async {
    await service.save(remittance());
    final saved = (await isar.taxRemittances.where().findAll()).single;
    await service.delete(saved.id);
    expect(await isar.taxRemittances.count(), 0);
  });

  test('an empty reference or a zero amount is refused', () async {
    await expectLater(service.save(remittance(paisa: 0)), throwsArgumentError);
    await expectLater(service.save(remittance(ref: '  ')), throwsArgumentError);
    expect(await isar.taxRemittances.count(), 0);
  });

  test('liability: collections less cancellations and remittances, per classification', () async {
    await receipt(federalPaisa: 500000, otherPaisa: 20000);
    await receipt(federalPaisa: 100000, cancelled: true);
    await service.save(remittance(paisa: 150000));
    await service.save(remittance(paisa: 5000, federal: false, ref: 'O-1'));

    expect(await service.liability(federal: true), 500000 + 100000 - 100000 - 150000);
    expect(await service.liability(federal: false), 20000 - 5000);
  });

  test('while editing, the remittance itself is left out of the liability', () async {
    await receipt(federalPaisa: 500000);
    await service.save(remittance(paisa: 150000));
    final saved = (await isar.taxRemittances.where().findAll()).single;

    expect(await service.liability(federal: true, excludingId: saved.id), 500000);
  });
}
// Authored by: Moazzam Samoo
