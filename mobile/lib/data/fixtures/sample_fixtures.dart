import 'package:showroom_domain/showroom_domain.dart';

import '../models/alert_record.dart';
import '../models/bike_record.dart';
import '../models/contract_record.dart';
import '../models/customer_record.dart';
import '../models/expense_record.dart';
import '../models/investment_record.dart';
import '../models/payment_record.dart';
import '../models/sale_record.dart';
import '../models/subscription_info.dart';
import '../models/tax_record.dart';
import 'fixture_clock.dart';
import 'fixture_ledger_builder.dart';

enum PairingCodeOutcome {
  valid,
  expired,
  alreadyUsed,
  phoneLimitReached,
  willDeny,
  invalid,
}

abstract final class SampleFixtures {
  static const String ownerEmail = 'owner@samplemotors.example.test';
  static const String ownerPassword = 'DemoPass123!';
  static const String unassignedEmail = 'unassigned@samplemotors.example.test';
  static const String pendingEmail = 'pending@samplemotors.example.test';
  static const String offlineEmail = 'offline@samplemotors.example.test';
  static const String demoEmail = 'demo@showroompulse.example.test';
  static const String defaultReturningPin = '1234';
  static const String defaultPhoneName = 'Owner Phone (Android)';
  static const String sampleQrPayload = 'showroompulse://pair?code=482910';

  static String? parsePairingQrCode(String payload) {
    final uri = Uri.tryParse(payload.trim());
    if (uri == null ||
        uri.scheme != 'showroompulse' ||
        uri.host != 'pair') {
      return null;
    }
    final code = uri.queryParameters['code']?.trim() ?? '';
    return RegExp(r'^\d{6}$').hasMatch(code) ? code : null;
  }

  static PairingCodeOutcome classifyPairingCode(
    String code, {
    required Set<String> usedCodes,
  }) {
    final trimmed = code.trim();
    if (trimmed.length != 6 || int.tryParse(trimmed) == null) {
      return PairingCodeOutcome.invalid;
    }
    if (usedCodes.contains(trimmed)) {
      return PairingCodeOutcome.alreadyUsed;
    }
    switch (trimmed) {
      case '482910':
        return PairingCodeOutcome.valid;
      case '111222':
        return PairingCodeOutcome.expired;
      case '222333':
        return PairingCodeOutcome.alreadyUsed;
      case '333444':
        return PairingCodeOutcome.phoneLimitReached;
      case '444555':
        return PairingCodeOutcome.willDeny;
      default:
        return PairingCodeOutcome.invalid;
    }
  }

  static SubscriptionInfo subscriptionPreset(CloudPlanKind kind) {
    switch (kind) {
      case CloudPlanKind.trial:
        return const SubscriptionInfo(
          kind: CloudPlanKind.trial,
          planName: 'Free trial',
          period: null,
          statusBadge: 'Free Trial',
          untilText: 'Free until 24 Dec 2026',
          daysLeft: 15,
          phonesUsed: 1,
          phonesLimit: 1,
          syncing: true,
          bannerText: 'Trial: 15 days left',
        );
      case CloudPlanKind.trialEnding:
        return const SubscriptionInfo(
          kind: CloudPlanKind.trialEnding,
          planName: 'Free trial',
          period: null,
          statusBadge: 'Trial Ending',
          untilText: 'Free until 12 Dec 2026',
          daysLeft: 3,
          phonesUsed: 1,
          phonesLimit: 1,
          syncing: true,
          bannerText: 'Trial: 3 days left',
        );
      case CloudPlanKind.unpaid:
        return const SubscriptionInfo(
          kind: CloudPlanKind.unpaid,
          planName: 'Free trial',
          period: null,
          statusBadge: 'Unpaid',
          untilText: 'Online copy deleted on 15 Dec 2026 if unpaid',
          daysLeft: 5,
          phonesUsed: 1,
          phonesLimit: 1,
          syncing: false,
          bannerText:
              'Updates have stopped. Renew within 5 days to keep your online copy.',
        );
      case CloudPlanKind.paymentPending:
        return const SubscriptionInfo(
          kind: CloudPlanKind.paymentPending,
          planName: 'Free trial',
          period: null,
          statusBadge: 'Payment Being Checked',
          untilText: 'Trial ended 09 Dec 2026',
          daysLeft: 0,
          phonesUsed: 1,
          phonesLimit: 1,
          syncing: false,
          bannerText:
              'Your payment is being checked. Updates will resume once it is confirmed.',
        );
      case CloudPlanKind.active:
        return const SubscriptionInfo(
          kind: CloudPlanKind.active,
          planName: 'Max',
          period: BillingPeriod.sixMonths,
          statusBadge: 'Cloud Active',
          untilText: 'Paid until 10 Jun 2027',
          daysLeft: 182,
          phonesUsed: 1,
          phonesLimit: 5,
          syncing: true,
        );
      case CloudPlanKind.grace:
        return const SubscriptionInfo(
          kind: CloudPlanKind.grace,
          planName: 'Max',
          period: BillingPeriod.sixMonths,
          statusBadge: 'Renewal Reminder',
          untilText: 'Ended 05 Dec 2026, updates until 19 Dec 2026',
          daysLeft: 9,
          phonesUsed: 1,
          phonesLimit: 5,
          syncing: true,
          bannerText:
              'Your Cloud plan ended on 05 Dec 2026. Updates continue for 9 more days.',
        );
      case CloudPlanKind.expired:
        return const SubscriptionInfo(
          kind: CloudPlanKind.expired,
          planName: 'Max',
          period: BillingPeriod.sixMonths,
          statusBadge: 'Plan Expired',
          untilText: 'Ended 20 Nov 2026',
          daysLeft: 0,
          phonesUsed: 1,
          phonesLimit: 5,
          syncing: false,
          bannerText:
              'Your Cloud plan ended on 20 Nov 2026. This phone shows the last saved information.',
        );
      case CloudPlanKind.deleted:
        return const SubscriptionInfo(
          kind: CloudPlanKind.deleted,
          planName: 'Max',
          period: BillingPeriod.sixMonths,
          statusBadge: 'Online Copy Deleted',
          untilText: 'Online copy deleted 08 Dec 2026',
          daysLeft: 0,
          phonesUsed: 0,
          phonesLimit: 5,
          syncing: false,
          bannerText:
              'The online copy was deleted on 08 Dec 2026. Go Online again on Windows.',
        );
    }
  }

  static WorkspaceDataset buildOwnerWorkspace() => _buildDataset(
        workspaceUid: 'ws-sample-motors',
        showroomName: 'Sample Motors',
        ownerName: 'Tahir Owner',
      );

  static WorkspaceDataset buildDemoWorkspace() => _buildDataset(
        workspaceUid: 'ws-demo-motors',
        showroomName: 'Showroom Pulse Demo',
        ownerName: 'Owner Demo',
      );

  static WorkspaceDataset _buildDataset({
    required String workspaceUid,
    required String showroomName,
    required String ownerName,
  }) {
    const branchUid = 'br-saddar-01';
    const branchName = 'Saddar';
    const branchCode = 'SDR';

    final customers = <CustomerRecord>[
      const CustomerRecord(
        uid: 'cust-ali',
        branchId: branchUid,
        fullName: 'Ali Demo',
        initials: 'AD',
        maskedPhone: '0300-••••-4821',
        maskedCnic: '41304-•••••••-1',
      ),
      const CustomerRecord(
        uid: 'cust-sara',
        branchId: branchUid,
        fullName: 'Sara Demo',
        initials: 'SD',
        maskedPhone: '0321-••••-9104',
        maskedCnic: '41304-•••••••-2',
      ),
      const CustomerRecord(
        uid: 'cust-bilal',
        branchId: branchUid,
        fullName: 'Bilal Demo',
        initials: 'BD',
        maskedPhone: '0333-••••-6510',
        maskedCnic: '41304-•••••••-3',
      ),
      const CustomerRecord(
        uid: 'cust-hina',
        branchId: branchUid,
        fullName: 'Hina Demo',
        initials: 'HD',
        maskedPhone: '0345-••••-2087',
        maskedCnic: '41304-•••••••-4',
      ),
      const CustomerRecord(
        uid: 'cust-usman',
        branchId: branchUid,
        fullName: 'Usman Demo',
        initials: 'UD',
        maskedPhone: '0312-••••-7743',
        maskedCnic: '41304-•••••••-5',
      ),
      const CustomerRecord(
        uid: 'cust-zainab',
        branchId: branchUid,
        fullName: 'Zainab Demo',
        initials: 'ZD',
        maskedPhone: '0301-••••-3398',
        maskedCnic: '41304-•••••••-6',
      ),
      const CustomerRecord(
        uid: 'cust-kamran',
        branchId: branchUid,
        fullName: 'Kamran Demo',
        initials: 'KD',
        maskedPhone: '0315-••••-9902',
        maskedCnic: '41304-•••••••-7',
      ),
    ];

    // Capital pool setup (Rs 29,00,000 injected)
    final injected = <InvestmentCategoryEnum, int>{
      InvestmentCategoryEnum.personalCapital: 150000000, // Rs 15,00,000
      InvestmentCategoryEnum.partnership: 80000000, // Rs 8,00,000
      InvestmentCategoryEnum.other: 20000000, // Rs 2,00,000
      InvestmentCategoryEnum.loan: 40000000, // Rs 4,00,000 (Borrowed Capital)
    };
    final poolAvailable = Map<InvestmentCategoryEnum, int>.from(injected);
    final allocatedByPool = <InvestmentCategoryEnum, int>{
      for (final c in CapitalPools.order) c: 0,
    };
    final returnedByPool = <InvestmentCategoryEnum, int>{
      for (final c in CapitalPools.order) c: 0,
    };
    final withdrawnByPool = <InvestmentCategoryEnum, int>{
      for (final c in CapitalPools.order) c: 0,
    };

    BikeRecord buyBike({
      required String uid,
      required String maker,
      required String variant,
      required int modelYear,
      required String color,
      required String engineNumber,
      required String chassisNumber,
      required BikeStatus status,
      required BikeCondition condition,
      required int purchaseCostPaisa,
      required int askingPricePaisa,
      required String papersSummary,
      String? registrationNumber,
    }) {
      final funded =
          FixtureLedgerBuilder.allocateFromPools(purchaseCostPaisa, poolAvailable);
      for (final e in funded.entries) {
        allocatedByPool[e.key] = (allocatedByPool[e.key] ?? 0) + e.value;
      }
      return BikeRecord(
        uid: uid,
        branchId: branchUid,
        maker: maker,
        variant: variant,
        modelYear: modelYear,
        color: color,
        engineNumber: engineNumber,
        chassisNumber: chassisNumber,
        status: status,
        condition: condition,
        purchasePricePaisa: purchaseCostPaisa,
        cashSalePricePaisa: askingPricePaisa,
        papersSummary: papersSummary,
        registrationNumber: registrationNumber,
        fundedBy: funded,
      );
    }

    final bikes = <BikeRecord>[
      // 5 Available
      buyBike(
        uid: 'bike-01',
        maker: 'Honda',
        variant: 'CG125',
        modelYear: 2026,
        color: 'Red',
        engineNumber: 'ENG-48291-PK',
        chassisNumber: 'CHS-993021-A',
        status: BikeStatus.available,
        condition: BikeCondition.newBike,
        purchaseCostPaisa: 8800000,
        askingPricePaisa: 10000000,
        papersSummary: 'Unregistered · Ready',
      ),
      buyBike(
        uid: 'bike-02',
        maker: 'Honda',
        variant: 'CD70',
        modelYear: 2026,
        color: 'Black',
        engineNumber: 'ENG-77104-PK',
        chassisNumber: 'CHS-882410-B',
        status: BikeStatus.available,
        condition: BikeCondition.newBike,
        purchaseCostPaisa: 14200000,
        askingPricePaisa: 15790000,
        papersSummary: 'Unregistered · Ready',
      ),
      buyBike(
        uid: 'bike-03',
        maker: 'Honda',
        variant: 'CG125 SE',
        modelYear: 2025,
        color: 'Black',
        engineNumber: 'ENG-31098-PK',
        chassisNumber: 'CHS-774129-C',
        status: BikeStatus.available,
        condition: BikeCondition.usedBike,
        purchaseCostPaisa: 21500000,
        askingPricePaisa: 24500000,
        registrationNumber: 'KMN-4821',
        papersSummary: 'Registered · Smart card on PC',
      ),
      buyBike(
        uid: 'bike-04',
        maker: 'Suzuki',
        variant: 'GD110S',
        modelYear: 2026,
        color: 'Silver',
        engineNumber: 'ENG-55219-PK',
        chassisNumber: 'CHS-663201-D',
        status: BikeStatus.available,
        condition: BikeCondition.newBike,
        purchaseCostPaisa: 31500000,
        askingPricePaisa: 35200000,
        papersSummary: 'Unregistered · Dealer papers due 15 Dec',
      ),
      buyBike(
        uid: 'bike-05',
        maker: 'Yamaha',
        variant: 'YBR125G',
        modelYear: 2024,
        color: 'Matte Gray',
        engineNumber: 'ENG-19402-PK',
        chassisNumber: 'CHS-551890-E',
        status: BikeStatus.available,
        condition: BikeCondition.usedBike,
        purchaseCostPaisa: 34000000,
        askingPricePaisa: 38500000,
        registrationNumber: 'KLP-9034',
        papersSummary: 'Registered · Transfer file ready',
      ),
      // 5 Installment
      buyBike(
        uid: 'bike-06',
        maker: 'Honda',
        variant: 'CG125',
        modelYear: 2026,
        color: 'Red',
        engineNumber: 'ENG-60112-PK',
        chassisNumber: 'CHS-601120-F',
        status: BikeStatus.installment,
        condition: BikeCondition.newBike,
        purchaseCostPaisa: 8800000,
        askingPricePaisa: 10000000,
        papersSummary: 'Unregistered · Held under contract #SP-409',
      ),
      buyBike(
        uid: 'bike-07',
        maker: 'Honda',
        variant: 'CD70',
        modelYear: 2026,
        color: 'Red',
        engineNumber: 'ENG-60218-PK',
        chassisNumber: 'CHS-602180-G',
        status: BikeStatus.installment,
        condition: BikeCondition.newBike,
        purchaseCostPaisa: 8500000,
        askingPricePaisa: 10000000,
        papersSummary: 'Unregistered · Held under contract #SP-392',
      ),
      buyBike(
        uid: 'bike-08',
        maker: 'Suzuki',
        variant: 'GD110S',
        modelYear: 2026,
        color: 'Blue',
        engineNumber: 'ENG-60341-PK',
        chassisNumber: 'CHS-603410-H',
        status: BikeStatus.installment,
        condition: BikeCondition.newBike,
        purchaseCostPaisa: 16000000,
        askingPricePaisa: 18000000,
        papersSummary: 'Unregistered · Held under contract #SP-401',
      ),
      buyBike(
        uid: 'bike-09',
        maker: 'Honda',
        variant: 'CG125 SE',
        modelYear: 2025,
        color: 'Black',
        engineNumber: 'ENG-60490-PK',
        chassisNumber: 'CHS-604900-J',
        status: BikeStatus.installment,
        condition: BikeCondition.usedBike,
        purchaseCostPaisa: 15500000,
        askingPricePaisa: 17500000,
        registrationNumber: 'KMR-2190',
        papersSummary: 'Registered · Held under contract #SP-398',
      ),
      buyBike(
        uid: 'bike-10',
        maker: 'Honda',
        variant: 'CD70 Dream',
        modelYear: 2026,
        color: 'Silver',
        engineNumber: 'ENG-60577-PK',
        chassisNumber: 'CHS-605770-K',
        status: BikeStatus.installment,
        condition: BikeCondition.newBike,
        purchaseCostPaisa: 12000000,
        askingPricePaisa: 14000000,
        papersSummary: 'Unregistered · Held under contract #SP-395',
      ),
      // 4 Sold
      buyBike(
        uid: 'bike-11',
        maker: 'Honda',
        variant: 'CD70',
        modelYear: 2026,
        color: 'Red',
        engineNumber: 'ENG-70111-PK',
        chassisNumber: 'CHS-701110-L',
        status: BikeStatus.sold,
        condition: BikeCondition.newBike,
        purchaseCostPaisa: 10200000,
        askingPricePaisa: 11800000,
        papersSummary: 'Unregistered · Delivered to buyer',
      ),
      buyBike(
        uid: 'bike-12',
        maker: 'Suzuki',
        variant: 'GS150',
        modelYear: 2026,
        color: 'Black',
        engineNumber: 'ENG-70222-PK',
        chassisNumber: 'CHS-702220-M',
        status: BikeStatus.sold,
        condition: BikeCondition.newBike,
        purchaseCostPaisa: 16800000,
        askingPricePaisa: 19200000,
        papersSummary: 'Unregistered · Delivered to buyer',
      ),
      buyBike(
        uid: 'bike-13',
        maker: 'Honda',
        variant: 'Pridor',
        modelYear: 2025,
        color: 'Red',
        engineNumber: 'ENG-70333-PK',
        chassisNumber: 'CHS-703330-N',
        status: BikeStatus.sold,
        condition: BikeCondition.usedBike,
        purchaseCostPaisa: 14500000,
        askingPricePaisa: 16500000,
        registrationNumber: 'KJH-7102',
        papersSummary: 'Registered · Delivered to buyer',
      ),
      buyBike(
        uid: 'bike-14',
        maker: 'Yamaha',
        variant: 'YBR125',
        modelYear: 2025,
        color: 'Blue',
        engineNumber: 'ENG-70444-PK',
        chassisNumber: 'CHS-704440-P',
        status: BikeStatus.sold,
        condition: BikeCondition.usedBike,
        purchaseCostPaisa: 20000000,
        askingPricePaisa: 21000000,
        registrationNumber: 'KTR-5581',
        papersSummary: 'Registered · Contract completed & delivered',
      ),
    ];

    final taxReceipts = <TaxReceiptRecord>[];
    int quoteTaxForNewSale({
      required String receiptUid,
      required String receiptNumber,
      required String saleUid,
      required DateTime date,
      required int netPricePaisa,
      required bool installment,
    }) {
      final quote = FixtureLedgerBuilder.quoteNewBikeTax(
        netPricePaisa: netPricePaisa,
        installment: installment,
        refNumber: receiptNumber,
      );
      taxReceipts.add(
        TaxReceiptRecord(
          uid: receiptUid,
          receiptNumber: receiptNumber,
          saleUid: saleUid,
          date: date,
          netPaisa: quote.netPaisa,
          taxPaisa: quote.taxPaisa,
          grossPaisa: quote.grossPaisa,
        ),
      );
      return quote.taxPaisa;
    }

    // Tax quotes for the 4 new-bike installments + 2 new-bike cash sales + 1 cancelled
    final tax409 = quoteTaxForNewSale(
      receiptUid: 'tax-rec-01',
      receiptNumber: 'TAX-001',
      saleUid: 'sale-409',
      date: DateTime(2026, 11, 10, 11, 30),
      netPricePaisa: 10000000,
      installment: true,
    );
    final tax392 = quoteTaxForNewSale(
      receiptUid: 'tax-rec-02',
      receiptNumber: 'TAX-002',
      saleUid: 'sale-392',
      date: DateTime(2026, 8, 8, 12, 0),
      netPricePaisa: 10000000,
      installment: true,
    );
    final tax401 = quoteTaxForNewSale(
      receiptUid: 'tax-rec-03',
      receiptNumber: 'TAX-003',
      saleUid: 'sale-401',
      date: DateTime(2026, 10, 14, 15, 20),
      netPricePaisa: 18000000,
      installment: true,
    );
    final tax395 = quoteTaxForNewSale(
      receiptUid: 'tax-rec-04',
      receiptNumber: 'TAX-004',
      saleUid: 'sale-395',
      date: DateTime(2026, 9, 6, 14, 15),
      netPricePaisa: 14000000,
      installment: true,
    );
    final tax412 = quoteTaxForNewSale(
      receiptUid: 'tax-rec-05',
      receiptNumber: 'TAX-005',
      saleUid: 'sale-412',
      date: DateTime(2026, 12, 10, 13, 45),
      netPricePaisa: 11800000,
      installment: false,
    );
    final tax413 = quoteTaxForNewSale(
      receiptUid: 'tax-rec-06',
      receiptNumber: 'TAX-006',
      saleUid: 'sale-413',
      date: DateTime(2026, 12, 10, 15, 20),
      netPricePaisa: 19200000,
      installment: false,
    );
    // 1 cancelled tax receipt (sale undone on Windows PC)
    taxReceipts.add(
      TaxReceiptRecord(
        uid: 'tax-rec-07',
        receiptNumber: 'TAX-007',
        saleUid: 'sale-cancelled-07',
        date: DateTime(2026, 12, 3, 12, 10),
        netPaisa: 10000000,
        taxPaisa: 1800000,
        grossPaisa: 11800000,
        cancelledAt: DateTime(2026, 12, 3, 15, 0),
        cancelReason: 'Sale reversed on Windows PC',
      ),
    );

    final taxRemittances = <TaxRemittanceRecord>[
      TaxRemittanceRecord(
        uid: 'rem-01',
        date: DateTime(2026, 11, 30),
        federal: true,
        amountPaisa: 4000000, // Rs 40,000
        reference: 'CPR-2026-11-009',
      ),
    ];

    final contracts = <ContractRecord>[
      FixtureLedgerBuilder.buildContract(
        uid: 'ctr-409',
        branchId: branchUid,
        contractNumber: '#SP-409',
        bikeUid: 'bike-06',
        customerUid: 'cust-ali',
        contractDate: DateTime(2026, 11, 10),
        firstDueDate: DateTime(2026, 12, 10),
        cashPricePaisa: 10000000,
        markupPaisa: 1000000,
        downPaymentPaisa: 2000000,
        months: 6,
        installmentsPaidCount: 0,
        taxPaisa: tax409,
      ),
      FixtureLedgerBuilder.buildContract(
        uid: 'ctr-392',
        branchId: branchUid,
        contractNumber: '#SP-392',
        bikeUid: 'bike-07',
        customerUid: 'cust-sara',
        contractDate: DateTime(2026, 8, 8),
        firstDueDate: DateTime(2026, 9, 8),
        cashPricePaisa: 10000000,
        markupPaisa: 1000000,
        downPaymentPaisa: 2000000,
        months: 6,
        installmentsPaidCount: 3,
        taxPaisa: tax392,
      ),
      FixtureLedgerBuilder.buildContract(
        uid: 'ctr-401',
        branchId: branchUid,
        contractNumber: '#SP-401',
        bikeUid: 'bike-08',
        customerUid: 'cust-bilal',
        contractDate: DateTime(2026, 10, 14),
        firstDueDate: DateTime(2026, 11, 14),
        cashPricePaisa: 18000000,
        markupPaisa: 2000000,
        downPaymentPaisa: 5000000,
        months: 6,
        installmentsPaidCount: 1,
        taxPaisa: tax401,
      ),
      FixtureLedgerBuilder.buildContract(
        uid: 'ctr-398',
        branchId: branchUid,
        contractNumber: '#SP-398',
        bikeUid: 'bike-09',
        customerUid: 'cust-zainab',
        contractDate: DateTime(2026, 9, 22),
        firstDueDate: DateTime(2026, 10, 22),
        cashPricePaisa: 17500000,
        markupPaisa: 2500000,
        downPaymentPaisa: 6000000,
        months: 7,
        installmentsPaidCount: 2,
        taxPaisa: 0,
      ),
      FixtureLedgerBuilder.buildContract(
        uid: 'ctr-395',
        branchId: branchUid,
        contractNumber: '#SP-395',
        bikeUid: 'bike-10',
        customerUid: 'cust-kamran',
        contractDate: DateTime(2026, 9, 6),
        firstDueDate: DateTime(2026, 10, 6),
        cashPricePaisa: 14000000,
        markupPaisa: 1600000,
        downPaymentPaisa: 3600000,
        months: 6,
        installmentsPaidCount: 2,
        taxPaisa: tax395,
      ),
      FixtureLedgerBuilder.buildContract(
        uid: 'ctr-350',
        branchId: branchUid,
        contractNumber: '#SP-350',
        bikeUid: 'bike-14',
        customerUid: 'cust-hina',
        contractDate: DateTime(2026, 5, 25),
        firstDueDate: DateTime(2026, 6, 25),
        cashPricePaisa: 21000000,
        markupPaisa: 3000000,
        downPaymentPaisa: 6000000,
        months: 6,
        installmentsPaidCount: 6,
        taxPaisa: 0,
      ),
    ];

    final payments = <PaymentRecord>[
      // #SP-409 Ali Demo (down payment only)
      PaymentRecord(
        uid: 'pay-409-0',
        contractUid: 'ctr-409',
        amountPaisa: 2000000,
        paymentDate: DateTime(2026, 11, 10),
        method: 'Cash',
        isDownPayment: true,
        taxIncludedPaisa: tax409,
      ),
      // #SP-392 Sara Demo (down + 3 EMIs)
      PaymentRecord(
        uid: 'pay-392-0',
        contractUid: 'ctr-392',
        amountPaisa: 2000000,
        paymentDate: DateTime(2026, 8, 8),
        method: 'Cash',
        isDownPayment: true,
        taxIncludedPaisa: tax392,
      ),
      PaymentRecord(
        uid: 'pay-392-1',
        contractUid: 'ctr-392',
        amountPaisa: 1500000,
        paymentDate: DateTime(2026, 9, 8),
        method: 'Cash',
        isDownPayment: false,
      ),
      PaymentRecord(
        uid: 'pay-392-2',
        contractUid: 'ctr-392',
        amountPaisa: 1500000,
        paymentDate: DateTime(2026, 10, 8),
        method: 'Bank Transfer',
        isDownPayment: false,
      ),
      PaymentRecord(
        uid: 'pay-392-3',
        contractUid: 'ctr-392',
        amountPaisa: 1500000,
        paymentDate: DateTime(2026, 11, 9),
        method: 'Cash',
        isDownPayment: false,
      ),
      // #SP-401 Bilal Demo (down + 1 EMI)
      PaymentRecord(
        uid: 'pay-401-0',
        contractUid: 'ctr-401',
        amountPaisa: 5000000,
        paymentDate: DateTime(2026, 10, 14),
        method: 'Cash',
        isDownPayment: true,
        taxIncludedPaisa: tax401,
      ),
      PaymentRecord(
        uid: 'pay-401-1',
        contractUid: 'ctr-401',
        amountPaisa: 2500000,
        paymentDate: DateTime(2026, 11, 14),
        method: 'Bank Transfer',
        isDownPayment: false,
      ),
      // #SP-398 Zainab Demo (down + 2 EMIs)
      PaymentRecord(
        uid: 'pay-398-0',
        contractUid: 'ctr-398',
        amountPaisa: 6000000,
        paymentDate: DateTime(2026, 9, 22),
        method: 'Cash',
        isDownPayment: true,
      ),
      PaymentRecord(
        uid: 'pay-398-1',
        contractUid: 'ctr-398',
        amountPaisa: 2000000,
        paymentDate: DateTime(2026, 10, 22),
        method: 'Cash',
        isDownPayment: false,
      ),
      PaymentRecord(
        uid: 'pay-398-2',
        contractUid: 'ctr-398',
        amountPaisa: 2000000,
        paymentDate: DateTime(2026, 11, 22),
        method: 'Cash',
        isDownPayment: false,
      ),
      // #SP-395 Kamran Demo (down + 2 EMIs)
      PaymentRecord(
        uid: 'pay-395-0',
        contractUid: 'ctr-395',
        amountPaisa: 3600000,
        paymentDate: DateTime(2026, 9, 6),
        method: 'Cash',
        isDownPayment: true,
        taxIncludedPaisa: tax395,
      ),
      PaymentRecord(
        uid: 'pay-395-1',
        contractUid: 'ctr-395',
        amountPaisa: 2000000,
        paymentDate: DateTime(2026, 10, 6),
        method: 'Cash',
        isDownPayment: false,
      ),
      PaymentRecord(
        uid: 'pay-395-2',
        contractUid: 'ctr-395',
        amountPaisa: 2000000,
        paymentDate: DateTime(2026, 11, 6),
        method: 'Cash',
        isDownPayment: false,
      ),
      // #SP-350 Hina Demo (completed installment: down + 6 EMIs)
      PaymentRecord(
        uid: 'pay-350-0',
        contractUid: 'ctr-350',
        amountPaisa: 6000000,
        paymentDate: DateTime(2026, 5, 25),
        method: 'Cash',
        isDownPayment: true,
      ),
      for (var m = 1; m <= 6; m++)
        PaymentRecord(
          uid: 'pay-350-$m',
          contractUid: 'ctr-350',
          amountPaisa: 3000000,
          paymentDate: m == 6 ? DateTime(2026, 12, 2) : DateTime(2026, 5 + m, 25),
          method: 'Cash',
          isDownPayment: false,
        ),
    ];

    final sales = <SaleRecord>[
      SaleRecord(
        uid: 'sale-412',
        branchId: branchUid,
        invoiceNumber: '#SP-412',
        saleType: SaleType.cash,
        saleDate: DateTime(2026, 12, 10, 13, 45),
        bikeUid: 'bike-11',
        customerUid: 'cust-hina',
        netAmountPaisa: 11800000,
        receivedPaisa: 11800000,
        taxPaisa: tax412,
        profitPaisa: 1600000,
      ),
      SaleRecord(
        uid: 'sale-413',
        branchId: branchUid,
        invoiceNumber: '#SP-413',
        saleType: SaleType.cash,
        saleDate: DateTime(2026, 12, 10, 15, 20),
        bikeUid: 'bike-12',
        customerUid: 'cust-usman',
        netAmountPaisa: 19200000,
        receivedPaisa: 19200000,
        taxPaisa: tax413,
        profitPaisa: 2400000,
      ),
      SaleRecord(
        uid: 'sale-405',
        branchId: branchUid,
        invoiceNumber: '#SP-405',
        saleType: SaleType.cash,
        saleDate: DateTime(2026, 12, 4, 16, 10),
        bikeUid: 'bike-13',
        customerUid: 'cust-usman',
        netAmountPaisa: 16500000,
        receivedPaisa: 16500000,
        taxPaisa: 0,
        profitPaisa: 2000000,
      ),
      SaleRecord(
        uid: 'sale-350',
        branchId: branchUid,
        invoiceNumber: '#SP-350',
        saleType: SaleType.installment,
        saleDate: DateTime(2026, 12, 2, 17, 0), // completed date for Dec profit
        bikeUid: 'bike-14',
        customerUid: 'cust-hina',
        netAmountPaisa: 24000000,
        receivedPaisa: 24000000,
        taxPaisa: 0,
        profitPaisa: 4000000,
        contractUid: 'ctr-350',
      ),
      SaleRecord(
        uid: 'sale-409',
        branchId: branchUid,
        invoiceNumber: '#SP-409',
        saleType: SaleType.installment,
        saleDate: DateTime(2026, 11, 10, 11, 30),
        bikeUid: 'bike-06',
        customerUid: 'cust-ali',
        netAmountPaisa: 11000000,
        receivedPaisa: 2000000,
        taxPaisa: tax409,
        profitPaisa: 0,
        contractUid: 'ctr-409',
      ),
    ];

    // Record returns for installment contracts + cash sales back to funding pools
    final bikeById = {for (final b in bikes) b.uid: b};
    for (final c in contracts) {
      final bike = bikeById[c.bikeUid]!;
      FixtureLedgerBuilder.returnToPools(
        c.totalPaidPaisa,
        bike.fundedBy,
        bike.purchasePricePaisa,
        returnedByPool,
        poolAvailable,
      );
    }
    for (final s in sales.where((s) => s.saleType == SaleType.cash)) {
      final bike = bikeById[s.bikeUid]!;
      FixtureLedgerBuilder.returnToPools(
        s.receivedPaisa,
        bike.fundedBy,
        bike.purchasePricePaisa,
        returnedByPool,
        poolAvailable,
      );
    }

    // Withdraw expenses via CapitalPools.split (Dec Rs 47,000 + Nov Rs 8,000)
    ExpenseRecord spendExpense({
      required String uid,
      required String category,
      required String description,
      required int amountPaisa,
      required DateTime date,
    }) {
      final split =
          FixtureLedgerBuilder.allocateFromPools(amountPaisa, poolAvailable);
      for (final e in split.entries) {
        withdrawnByPool[e.key] = (withdrawnByPool[e.key] ?? 0) + e.value;
      }
      return ExpenseRecord(
        uid: uid,
        branchId: branchUid,
        category: category,
        description: description,
        amountPaisa: amountPaisa,
        date: date,
        withdrawnFrom: split,
      );
    }

    final expenses = <ExpenseRecord>[
      spendExpense(
        uid: 'exp-01',
        category: 'Showroom Rent',
        description: 'Saddar showroom December rent',
        amountPaisa: 3500000, // Rs 35,000
        date: DateTime(2026, 12, 1),
      ),
      spendExpense(
        uid: 'exp-02',
        category: 'Utilities',
        description: 'Electricity & internet',
        amountPaisa: 1200000, // Rs 12,000
        date: DateTime(2026, 12, 5),
      ),
      spendExpense(
        uid: 'exp-03',
        category: 'Maintenance',
        description: 'Workshop & showroom upkeep',
        amountPaisa: 800000, // Rs 8,000
        date: DateTime(2026, 11, 20),
      ),
    ];

    final poolSummaries = <PoolSummary>[
      PoolSummary(
        category: InvestmentCategoryEnum.personalCapital,
        label: 'Personal',
        subtitle: 'Owner equity · Saddar',
        injectedPaisa: injected[InvestmentCategoryEnum.personalCapital]!,
        withdrawnPaisa: withdrawnByPool[InvestmentCategoryEnum.personalCapital]!,
        allocatedPaisa: allocatedByPool[InvestmentCategoryEnum.personalCapital]!,
        returnedPaisa: returnedByPool[InvestmentCategoryEnum.personalCapital]!,
      ),
      PoolSummary(
        category: InvestmentCategoryEnum.partnership,
        label: 'Partnership',
        subtitle: 'Partner equity · Saddar',
        injectedPaisa: injected[InvestmentCategoryEnum.partnership]!,
        withdrawnPaisa: withdrawnByPool[InvestmentCategoryEnum.partnership]!,
        allocatedPaisa: allocatedByPool[InvestmentCategoryEnum.partnership]!,
        returnedPaisa: returnedByPool[InvestmentCategoryEnum.partnership]!,
      ),
      PoolSummary(
        category: InvestmentCategoryEnum.other,
        label: 'Other',
        subtitle: 'Reserve capital · Saddar',
        injectedPaisa: injected[InvestmentCategoryEnum.other]!,
        withdrawnPaisa: withdrawnByPool[InvestmentCategoryEnum.other]!,
        allocatedPaisa: allocatedByPool[InvestmentCategoryEnum.other]!,
        returnedPaisa: returnedByPool[InvestmentCategoryEnum.other]!,
      ),
      PoolSummary(
        category: InvestmentCategoryEnum.loan,
        label: 'Borrowed Capital',
        subtitle: 'Short-term facility',
        injectedPaisa: injected[InvestmentCategoryEnum.loan]!,
        withdrawnPaisa: withdrawnByPool[InvestmentCategoryEnum.loan]!,
        allocatedPaisa: allocatedByPool[InvestmentCategoryEnum.loan]!,
        returnedPaisa: returnedByPool[InvestmentCategoryEnum.loan]!,
      ),
    ];

    final alerts = <AlertRecord>[
      AlertRecord(
        id: 'alert-ali-due',
        kind: AlertKind.dueEmi,
        title: 'Due EMI · Ali Demo',
        subtitle: 'Honda CG125 · Contract #SP-409 · 9:30 AM',
        date: DateTime(2026, 12, 10, 9, 30),
        isTodayGroup: true,
        amountPaisa: 1500000,
        contractUid: 'ctr-409',
      ),
      AlertRecord(
        id: 'alert-sara-overdue',
        kind: AlertKind.overdueEmi,
        title: 'Overdue EMI · Sara Demo',
        subtitle: 'Honda CD70 · 2 days overdue · Saddar',
        date: DateTime(2026, 12, 10, 9, 0),
        isTodayGroup: true,
        amountPaisa: 1500000,
        contractUid: 'ctr-392',
      ),
      AlertRecord(
        id: 'alert-kamran-overdue',
        kind: AlertKind.overdueEmi,
        title: 'Overdue EMI · Kamran Demo',
        subtitle: 'Honda CD70 Dream · 4 days overdue · Saddar',
        date: DateTime(2026, 12, 10, 8, 45),
        isTodayGroup: true,
        amountPaisa: 2000000,
        contractUid: 'ctr-395',
      ),
      AlertRecord(
        id: 'alert-sync-earlier',
        kind: AlertKind.systemSync,
        title: 'Showroom backup completed',
        subtitle: 'Resolved · 09 Dec 2026',
        date: DateTime(2026, 12, 9, 21, 0),
        isTodayGroup: false,
      ),
    ];

    return WorkspaceDataset(
      workspaceUid: workspaceUid,
      showroomName: showroomName,
      branchUid: branchUid,
      branchName: branchName,
      branchCode: branchCode,
      ownerName: ownerName,
      lastSyncedAt: FixtureClock.now,
      customers: customers,
      bikes: bikes,
      contracts: contracts,
      payments: payments,
      sales: sales,
      expenses: expenses,
      poolSummaries: poolSummaries,
      taxReceipts: taxReceipts,
      taxRemittances: taxRemittances,
      alerts: alerts,
    );
  }
}
// Authored by: Moazzam Samoo
