import 'package:showroom_sync/showroom_sync.dart';

/// Records in the exact shape the Windows PC publishes
/// (lib/app/features/sync/domain/cloud_records.dart).
abstract final class RecordSamples {
  static SyncRecord rec(String type, String uid, Map<String, Object?> data,
          {bool deleted = false, int seq = 0}) =>
      SyncRecord(type: type, uid: uid, branchId: 'branch-main', data: data, deleted: deleted, seq: seq);

  static SyncRecord settings() => rec('settings', 'settings-1', {
        'showroomName': 'Parity Motors',
        'showroomAddress': 'Shop 4, Lahore',
        'showroomPhone': '042-111',
        'ownerName': 'Parity Owner',
        'currencySymbol': 'Rs',
        'dateFormat': 'dd/MM/yyyy',
      });

  static SyncRecord bike(String uid,
          {String maker = 'Honda',
          String variant = 'CG125',
          String status = 'available',
          String condition = 'newBike',
          int purchase = 25000000,
          int price = 30000000,
          int fundedPartnership = 0}) =>
      rec('bike', uid, {
        'engineNumber': 'E-$uid',
        'chassisNumber': 'C-$uid',
        'maker': maker,
        'variant': variant,
        'color': 'Red',
        'modelYear': 2026,
        'registrationNumber': null,
        'status': status,
        'condition': condition,
        'purchasePricePaisa': purchase,
        'cashSalePricePaisa': price,
        'investmentAmountPaisa': purchase,
        'fundedByPersonalPaisa': 0,
        'fundedByPartnershipPaisa': fundedPartnership,
        'fundedByOtherPaisa': 0,
        'fundedByLoanPaisa': 0,
        'batchUid': null,
        'dateAdded': '2026-09-10T00:00:00.000',
        'dateSold': null,
        'notes': 'private note',
        'purchaserName': 'Seller Name',
        'purchaserPhone': '0301-0000000',
        'purchaserCnic': '35202-0000000-0',
        'isDealerPapersCollected': true,
        'dealerPapersPromisedDate': null,
        'isCustomerPapersDelivered': false,
        'customerPapersPromisedDate': null,
      });

  static SyncRecord customer(String uid,
          {String name = 'Ali Raza Khan',
          String phone = '0300-1234567',
          String cnic = '35202-1234567-1',
          String registered = '2026-10-05T12:00:00.000'}) =>
      rec('customer', uid, {
        'fullName': name,
        'fatherName': 'Raza Khan',
        'cnicNumber': cnic,
        'phoneNumber': phone,
        'alternativePhone': '0321-7654321',
        'address': 'House 1, Lahore',
        'dateRegistered': registered,
        'notes': 'private',
      });

  static SyncRecord contract(String uid,
          {int? number = 12,
          String bikeUid = 'bike-1',
          String customerUid = 'customer-1',
          int total = 20000000,
          int down = 5000000,
          int months = 6,
          int emi = 2500000,
          int paid = 5000000,
          String status = 'active',
          bool waived = false,
          String contractDate = '2026-10-05T12:00:00.000',
          String firstDueDate = '2026-11-05T12:00:00.000'}) =>
      rec('contract', uid, {
        if (number != null) 'number': number,
        'bikeUid': bikeUid,
        'customerUid': customerUid,
        'cashPricePaisa': 18000000,
        'markupType': 'fixed',
        'markupValue': 20000.0,
        'totalMarkupAmountPaisa': 2000000,
        'totalAmountPaisa': total,
        'downPaymentPaisa': down,
        'months': months,
        'monthlyEmiPaisa': emi,
        'contractDate': contractDate,
        'firstDueDate': firstDueDate,
        'dayOfMonth': 5,
        'nextDueDate': firstDueDate,
        'lastPaymentDate': null,
        'status': status,
        'totalPaidPaisa': paid,
        'paymentsMade': 0,
        'discountAmountPaisa': 0,
        'isWaived': waived,
        'notes': 'private',
      });

  static SyncRecord sale(String uid,
          {int? number = 34,
          String type = 'cash',
          String date = '2026-12-10T11:00:00.000',
          String bikeUid = 'bike-1',
          String? customerUid = 'customer-1',
          String? contractUid,
          int total = 30000000,
          int received = 29000000}) =>
      rec('sale', uid, {
        if (number != null) 'number': number,
        'saleType': type,
        'saleDate': date,
        'bikeUid': bikeUid,
        'customerUid': customerUid,
        'contractUid': contractUid,
        'totalAmountPaisa': total,
        'receivedAmountPaisa': received,
        'discountAmountPaisa': 0,
        'notes': null,
      });

  static SyncRecord payment(String uid, String contractUid,
          {int amount = 2500000, String date = '2026-11-05T10:00:00.000', bool down = false}) =>
      rec('payment', uid, {
        'contractUid': contractUid,
        'amountPaisa': amount,
        'paymentDate': date,
        'dueDate': null,
        'method': 'cash',
        'collectorName': 'Collector',
        'isDownPayment': down,
        'isLateFee': false,
        'receiptNumber': 'R-1',
        'notes': null,
      });

  static SyncRecord taxRecord(String uid, String saleUid,
          {int tax = 4640000, String? cancelledAt, String? reason}) =>
      rec('taxRecord', uid, {
        'saleUid': saleUid,
        'receiptNumber': 'PARITY-1',
        'issuedAt': '2026-12-10T11:00:00.000',
        'cancelledAt': cancelledAt,
        'cancelledBy': cancelledAt == null ? null : 'admin',
        'cancellationReason': reason,
        'strn': '3277876543210',
        'bike': 'Honda CG125',
        'customer': 'Ali Raza Khan, 35202-1234567-1',
        'installment': false,
        'priceMode': 'addOn',
        'netPaisa': 29000000,
        'grossPaisa': 29000000 + tax,
        'taxPaisa': tax,
        'upfrontPaisa': 29000000 + tax,
        'originalMonthlyPaisa': 0,
        'originalMonths': 0,
        'lines': [],
      });

  static SyncRecord expense(String uid, {int amount = 9000000}) => rec('expense', uid, {
        'category': 'Rent',
        'amountPaisa': amount,
        'date': '2026-12-03T00:00:00.000',
        'description': 'Shop rent',
      });

  static SyncRecord investment(String uid,
          {required String type,
          String category = 'partnership',
          int amount = 0,
          String? expenseUid,
          int personal = 0,
          int partnership = 0}) =>
      rec('investment', uid, {
        'type': type,
        'category': category,
        'amountPaisa': amount,
        'profitAmountPaisa': 0,
        'date': '2026-09-01T00:00:00.000',
        'description': 'row',
        'bikeUid': null,
        'purchaseBatchUid': null,
        'saleUid': null,
        'contractUid': null,
        'expenseUid': expenseUid,
        'returnPersonalPaisa': personal,
        'returnPartnershipPaisa': partnership,
        'returnOtherPaisa': 0,
        'returnLoanPaisa': 0,
      });
}
// Authored by: Moazzam Samoo
