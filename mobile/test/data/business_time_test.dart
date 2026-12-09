import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/data/app_clock.dart';
import 'package:showroom_pulse_mobile/data/fixtures/sample_fixtures.dart';
import 'package:showroom_pulse_mobile/data/models/sale_record.dart';

/// Business time is Pakistan time whatever zone the phone is set to, and
/// "now" follows the server clock when the phone's clock is wrong.
void main() {
  test('today and this month are Pakistan dates on a phone set to another zone', () {
    // 23:30 in Lahore on 31 Dec is 18:30 UTC: a phone set to UTC still says
    // 31 Dec, and the sale counts in December.
    final clock = SystemClock(utcNow: () => DateTime.utc(2026, 12, 31, 18, 30));
    expect(clock.now(), DateTime(2026, 12, 31, 23, 30));
    expect(clock.today(), DateTime(2026, 12, 31));

    final late = SystemClock(utcNow: () => DateTime.utc(2026, 12, 31, 19, 30));
    expect(late.today(), DateTime(2027, 1, 1), reason: '00:30 on 1 Jan in Lahore');

    // A sale the PC wrote at 23:30 local time on the 31st.
    final saleDate = BusinessTime.parse('2026-12-31T23:30:00.000');
    expect(saleDate, DateTime(2026, 12, 31, 23, 30));
    final ds = SampleFixtures.buildOwnerWorkspace().withClock(clock);
    final base = ds.sales.first;
    final withSale = ds.copyWith(sales: [
      SaleRecord(
        uid: 'late-sale',
        branchId: base.branchId,
        invoiceNumber: '#99',
        saleType: SaleType.cash,
        saleDate: saleDate!,
        bikeUid: base.bikeUid,
        customerUid: base.customerUid,
        netAmountPaisa: 100000,
        receivedPaisa: 100000,
        taxPaisa: 0,
        profitPaisa: 0,
      ),
    ]);
    expect(withSale.todaySales.map((s) => s.uid), ['late-sale']);
    expect(withSale.thisMonthSales.map((s) => s.uid), contains('late-sale'));
  });

  test('a UTC time from Firestore shows as Pakistan time', () {
    expect(BusinessTime.wallTime(DateTime.utc(2026, 12, 7, 10)), DateTime(2026, 12, 7, 15));
    expect(BusinessTime.parse('2026-12-07T10:00:00Z'), DateTime(2026, 12, 7, 15));
  });

  test('AppClock uses the server Date offset', () {
    // The phone's clock is 2 days behind.
    final real = DateTime.utc(2026, 12, 10, 5);
    final clock = SystemClock(utcNow: () => real.subtract(const Duration(days: 2)));
    expect(clock.today(), DateTime(2026, 12, 8));
    clock.serverDate(real);
    expect(clock.today(), DateTime(2026, 12, 10));
    expect(clock.now(), DateTime(2026, 12, 10, 10));
  });
}
// Authored by: Moazzam Samoo
