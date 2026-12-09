import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/core/services/notification_service.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';
import 'package:tahir_showroom/app/data/models/notification_alert.dart';

import '../helpers/test_env.dart';

void main() {
  late TestEnv env;

  setUp(() async => env = await TestEnv.create());
  tearDown(() => env.dispose());

  Future<InstallmentContract> contract(String key, DateTime firstDue,
      {ContractStatusEnum status = ContractStatusEnum.active}) async {
    final bike = await env.addBike(engine: key, chassis: 'C$key');
    final cust = await env.addCustomer(name: 'Cust $key', cnic: 'cnic$key');
    return env.addContract(bike: bike, customer: cust, firstDueDate: firstDue, status: status);
  }

  test('overdue alert shows every missed installment, not one EMI', () async {
    await contract('A', DateTime(2026, 1, 10), status: ContractStatusEnum.overdue);

    final alerts = await NotificationService().computeAlerts(now: DateTime(2026, 3, 15));

    final a = alerts.single;
    expect(a.severity, AlertSeverity.critical);
    expect(a.daysUntilDue, lessThan(0));
    expect(a.amountDue, 30000); // Jan, Feb, Mar
  });

  test('due soon (within 3 days) is a warning; later dues and finished contracts are ignored', () async {
    await contract('B', DateTime(2026, 3, 17));
    await contract('C', DateTime(2026, 4, 30));
    await contract('D', DateTime(2026, 3, 16), status: ContractStatusEnum.completed);

    final alerts = await NotificationService().computeAlerts(now: DateTime(2026, 3, 15));

    expect(alerts.single.customerName, 'Cust B');
    expect(alerts.single.severity, AlertSeverity.warning);
    expect(alerts.single.amountDue, 10000);
  });

  test('critical alerts are listed first', () async {
    await contract('W', DateTime(2026, 3, 17));
    await contract('X', DateTime(2026, 3, 15));

    final alerts = await NotificationService().computeAlerts(now: DateTime(2026, 3, 15));

    expect(alerts.map((a) => a.customerName), ['Cust X', 'Cust W']);
    expect(alerts.first.severityLabel, 'DUE TODAY');
  });
}
