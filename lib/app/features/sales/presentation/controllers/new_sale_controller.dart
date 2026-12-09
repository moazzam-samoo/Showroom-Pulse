import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/customer.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';
import 'package:tahir_showroom/app/data/models/sale.dart';
import 'package:tahir_showroom/app/data/models/sales_tax.dart';
import 'package:tahir_showroom/app/features/sales/domain/sale_guard.dart';
import 'package:tahir_showroom/app/features/sales/domain/sale_service.dart';
import 'package:tahir_showroom/app/features/sales/domain/sales_tax_service.dart';
import 'package:path/path.dart' as path_util;
import 'package:tahir_showroom/app/core/services/isar_service.dart';
import 'package:tahir_showroom/app/core/utils/installment_calculator.dart';
import 'package:tahir_showroom/app/features/sales/presentation/controllers/sales_controller.dart';
import 'package:tahir_showroom/app/features/dashboard/presentation/controllers/dashboard_controller.dart';
import 'package:tahir_showroom/app/features/investment/domain/investment_service.dart';
import 'package:tahir_showroom/app/features/investment/presentation/controllers/investment_controller.dart';
import 'package:tahir_showroom/app/core/services/file_service.dart';
import 'package:tahir_showroom/app/core/constants/app_colors.dart';
import 'package:tahir_showroom/app/features/customers/data/repositories/customer_repository.dart';
import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/core/utils/form_navigation_manager.dart';
import 'package:tahir_showroom/app/features/settings/data/repositories/settings_repository.dart';
import 'package:tahir_showroom/app/core/services/report_pdf_service.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:intl/intl.dart';
import 'package:tahir_showroom/app/core/widgets/app_toast.dart';
import 'package:tahir_showroom/app/core/widgets/app_notification_dialog.dart';

class NewSaleController extends GetxController {
  // Navigation Manager
  final formNavigationManager = FormNavigationManager();

  // Focus Nodes
  final FocusNode completeSaleFocus = FocusNode();

  // Step 1: Bike Selector
  final FocusNode searchBikeFocus = FocusNode();

  // Step 2: Customer Data
  final FocusNode searchCustomerFocus = FocusNode();
  final FocusNode customerNameFocus = FocusNode();
  final FocusNode customerFatherNameFocus = FocusNode();
  final FocusNode customerPhoneFocus = FocusNode();
  final FocusNode customerCnicFocus = FocusNode();
  final FocusNode customerAddressFocus = FocusNode();
  final FocusNode customerProfileImagePathFocus = FocusNode();
  final FocusNode customerCnicFrontPathFocus = FocusNode();
  final FocusNode customerCnicBackPathFocus = FocusNode();

  // Step 3: Witness 1
  final FocusNode witness1NameFocus = FocusNode();
  final FocusNode witness1CnicFocus = FocusNode();
  final FocusNode witness1PhoneFocus = FocusNode();
  final FocusNode witness1AddressFocus = FocusNode();
  final FocusNode witness1CnicFrontPathFocus = FocusNode();
  final FocusNode witness1CnicBackPathFocus = FocusNode();

  // Step 3: Witness 2
  final FocusNode witness2NameFocus = FocusNode();
  final FocusNode witness2CnicFocus = FocusNode();
  final FocusNode witness2PhoneFocus = FocusNode();
  final FocusNode witness2AddressFocus = FocusNode();
  final FocusNode witness2CnicFrontPathFocus = FocusNode();
  final FocusNode witness2CnicBackPathFocus = FocusNode();

  // Step 4: Payment
  final FocusNode cashAmountFocus = FocusNode();
  final FocusNode discountFocus = FocusNode(); // Added for discount
  final FocusNode downPaymentFocus = FocusNode();
  final FocusNode monthsFocus = FocusNode();
  final FocusNode markupValueFocus = FocusNode();

  // Stepper State
  final currentStep = 0.obs;

  // Step 1: Selected Bike
  final selectedBike = Rxn<Bike>();

  // Step 2: Customer Data
  final selectedCustomer = Rxn<Customer>();
  final customerSearchController = TextEditingController();
  final isNewCustomer = true.obs; // Default: New Customer

  // New Customer Form Controllers
  final customerNameController = TextEditingController();
  final customerFatherNameController = TextEditingController();
  final customerPhoneController = TextEditingController();
  final customerCnicController = TextEditingController();
  final customerAddressController = TextEditingController();

  // Customer Image Paths
  final customerProfileImagePath = RxnString();
  final customerCnicFrontPath = RxnString();
  final customerCnicBackPath = RxnString();

  // Search State
  final searchResults = <CustomerWithTransactions>[].obs;
  final isSearching = false.obs;
  late final CustomerRepository _customerRepository;

  void _initCustomerRepository() {
    _customerRepository = CustomerRepository();
  }

  Future<void> searchCustomers(String query) async {
    try {
      isSearching.value = true;
      final results = await _customerRepository.getAllCustomersWithTransactions(
        searchQuery: query.isEmpty ? null : query,
        sortByDateDesc: true,
      );
      searchResults.assignAll(results);
    } catch (e) {
      debugPrint('Error searching customers: $e');
      searchResults.clear();
    } finally {
      isSearching.value = false;
    }
  }

  void selectCustomer(CustomerWithTransactions customerWithTxn) {
    final customer = customerWithTxn.customer;
    selectedCustomer.value = customer;

    // Auto-fill form fields (in case we switch back to new customer mode or for display)
    customerNameController.text = customer.fullName;
    customerFatherNameController.text = customer.fatherName ?? '';
    customerPhoneController.text = customer.phoneNumber;
    customerCnicController.text = customer.cnicNumber;
    customerAddressController.text = customer.address ?? '';

    // Clear search results to hide list
    searchResults.clear();
    customerSearchController.clear();

    AppToast.showSuccess(
      title: 'Customer Selected',
      message: 'Selected: ${customer.fullName}',
    );
  }

  void clearSelectedCustomer() {
    selectedCustomer.value = null;
    customerSearchController.clear();
    searchResults.clear();

    // Clear auto-filled fields
    customerNameController.clear();
    customerFatherNameController.clear();
    customerPhoneController.clear();
    customerCnicController.clear();
    customerAddressController.clear();
  }

  // Scroll Controller for auto-scroll on bike selection
  final scrollController = ScrollController();
  final customerSectionKey = GlobalKey();

  // Step 3: Payment Plan
  final saleType = SaleType.cash.obs; // Enum to be defined or inferred
  final cashAmountController = TextEditingController();

  // Installment Controllers
  final discountController = TextEditingController(text: '0'); // Shared or Installment specific
  final downPaymentController = TextEditingController(text: '0');
  final monthsController = TextEditingController(text: '12');
  final markupType = MarkupType.fixed.obs;
  final markupValueController = TextEditingController(text: '0');

  // Witness 1 (Mandatory)
  final witness1NameController = TextEditingController();
  final witness1CnicController = TextEditingController();
  final witness1PhoneController = TextEditingController();
  final witness1AddressController = TextEditingController();
  final witness1CnicFrontPath = RxnString();
  final witness1CnicBackPath = RxnString();

  // Witness 2 (Optional)
  final showWitness2 = false.obs;
  final witness2NameController = TextEditingController();
  final witness2CnicController = TextEditingController();
  final witness2PhoneController = TextEditingController();
  final witness2AddressController = TextEditingController();
  final witness2CnicFrontPath = RxnString();
  final witness2CnicBackPath = RxnString();

  // Calculations
  final calculationResult = Rxn<InstallmentCalculationResult>();
  final taxConfig = Rxn<TaxConfig>();
  final taxQuote = Rxn<TaxQuote>();
  final taxError = RxnString();
  final taxInputContext = ''.obs;
  final _taxBases = <String, VerifiedTaxBase>{};

  List<TaxRule> get verifiedTaxRules {
    final config = taxConfig.value;
    final bike = selectedBike.value;
    if (config == null || bike == null) return [];
    final used = bike.condition == BikeConditionEnum.usedBike;
    final installment = saleType.value == SaleType.installment;
    return SalesTaxService.applicable(config, used: used, installment: installment)
        .where((rule) => SalesTaxService.requiresBase(rule, used: used, installment: installment,
            registered: SalesTaxService.registeredStrn(config).isNotEmpty)).toList();
  }

  void updateTaxBase(String key, String amount, String reference) {
    final paisa = SalesTaxService.parsePaisa(amount);
    if (paisa == null) {
      _taxBases.remove(key);
    } else {
      _taxBases[key] = (paisa: paisa, reference: reference);
    }
    _calculateInstallment();
  }

  Future<void> _loadTaxConfig() async {
    taxConfig.value = await SalesTaxService(_isarService.isar).config();
    _calculateInstallment();
  }
  
  // Settings
  double _defaultMarkupPercentage = 40.0; // Default, will be overwritten by settings

  // Processing State
  final isProcessingSale = false.obs;

  // Document Tracking
  final isCustomerPapersDelivered = false.obs;
  final customerPapersPromisedDate = Rxn<DateTime>();

  // Available Inventory
  final availableBikes = <Bike>[].obs;

  // Expansion state for accordion behavior (only one model expanded at a time)
  final expandedModel = RxnString();

  /// Search box of the bike picker. Separate from the Inventory screen so
  /// that filters left on Inventory do not hide stock here.
  final bikeSearchController = TextEditingController();
  final bikeSearchQuery = ''.obs;

  /// Problems that must stop an installment sale (not just warn).
  static String? installmentBlockingError({
    required double bikePrice,
    required double downPayment,
    required double discount,
    required int months,
  }) {
    if (bikePrice <= 0) {
      return 'This bike has no sale price. Set its price in Inventory before selling it on installments.';
    }
    if (months < 1) return 'Please enter the number of months (at least 1).';
    if (downPayment < 0) return 'Down payment cannot be negative.';
    if (discount < 0 || discount >= bikePrice) {
      return 'Discount must be less than the bike price.';
    }
    if (downPayment >= bikePrice - discount) {
      return 'Down payment cannot be equal to or exceed the discounted price of the bike.';
    }
    return null;
  }

  /// "Optional fields" list for one witness (same rules for both witnesses).
  static List<String> witnessMissingFields(int n,
      {required String name, required String cnic, required String phone,
      required String address, required bool hasFront, required bool hasBack}) {
    final isEmpty = name.trim().isEmpty && cnic.trim().isEmpty &&
        phone.trim().isEmpty && address.trim().isEmpty && !hasFront && !hasBack;
    if (isEmpty) return ['Witness $n (All details missing)'];
    return [
      if (!hasFront) 'Witness $n CNIC Front Image',
      if (!hasBack) 'Witness $n CNIC Back Image',
      if (name.trim().isEmpty) 'Witness $n Name',
      if (cnic.trim().isEmpty) 'Witness $n CNIC',
      if (phone.trim().isEmpty) 'Witness $n Phone',
      if (address.trim().isEmpty) 'Witness $n Address',
    ];
  }

  /// A cash sale without an amount would mark the bike sold for Rs 0.
  static String? cashBlockingError(String amountText) {
    final amount = double.tryParse(amountText.replaceAll(',', '').trim());
    if (amount == null || amount <= 0) {
      return 'Please enter the cash sale amount.';
    }
    return null;
  }

  static const noCnicPrefix = 'NO-CNIC-';
  static int _noCnicCounter = 0;

  /// CNIC used to find/create the customer. A blank CNIC would match any
  /// earlier customer saved without one and overwrite that person, so it
  /// gets a unique placeholder instead.
  static String customerCnicForSale(String entered) {
    final trimmed = entered.trim();
    if (trimmed.isNotEmpty) return trimmed;
    _noCnicCounter++;
    return '$noCnicPrefix${DateTime.now().microsecondsSinceEpoch}-$_noCnicCounter';
  }

  /// A witness record is created when a name was entered.
  static bool shouldSaveWitness({required String name, required String cnic}) =>
      name.trim().isNotEmpty;

  static List<Bike> filterBikesForSale(List<Bike> bikes, String query) {
    final q = query.trim().toLowerCase();
    final available = bikes.where((b) => b.status == BikeStatusEnum.available);
    if (q.isEmpty) return available.toList();
    return available.where((b) {
      return b.model.toLowerCase().contains(q) ||
          b.brand.toLowerCase().contains(q) ||
          b.color.toLowerCase().contains(q) ||
          b.engineNumber.toLowerCase().contains(q) ||
          b.chassisNumber.toLowerCase().contains(q) ||
          b.cashSalePrice.toInt().toString().contains(q.replaceAll(',', ''));
    }).toList();
  }

  /// Groups by maker (case-insensitive); the first spelling seen is the key.
  static Map<String, List<Bike>> groupByMaker(List<Bike> bikes) {
    final byKey = <String, List<Bike>>{};
    final display = <String, String>{};
    for (final b in bikes) {
      final key = b.model.toLowerCase().trim();
      display.putIfAbsent(key, () => b.model);
      byKey.putIfAbsent(key, () => []).add(b);
    }
    return {for (final e in byKey.entries) display[e.key]!: e.value};
  }

  Map<String, List<Bike>> get groupedBikes =>
      groupByMaker(filterBikesForSale(availableBikes, bikeSearchQuery.value));

  @override
  void onClose() {
    bikeSearchController.dispose();
    searchBikeFocus.dispose();
    searchCustomerFocus.dispose();
    customerNameFocus.dispose();
    customerFatherNameFocus.dispose();
    customerPhoneFocus.dispose();
    customerCnicFocus.dispose();
    customerAddressFocus.dispose();
    customerProfileImagePathFocus.dispose();
    customerCnicFrontPathFocus.dispose();
    customerCnicBackPathFocus.dispose();

    witness1NameFocus.dispose();
    witness1CnicFocus.dispose();
    witness1PhoneFocus.dispose();
    witness1AddressFocus.dispose();
    witness1CnicFrontPathFocus.dispose();
    witness1CnicBackPathFocus.dispose();

    witness2NameFocus.dispose();
    witness2CnicFocus.dispose();
    witness2PhoneFocus.dispose();
    witness2AddressFocus.dispose();
    witness2CnicFrontPathFocus.dispose();
    witness2CnicBackPathFocus.dispose();

    cashAmountFocus.dispose();
    discountFocus.dispose();
    downPaymentFocus.dispose();
    monthsFocus.dispose();
    markupValueFocus.dispose();
    completeSaleFocus.dispose();

    super.onClose();
  }

  @override
  void onInit() {
    super.onInit();
    _initCustomerRepository();
    loadAvailableBikes();
    _loadTaxConfig();

    // Listen to isNewCustomer toggle
    ever(isNewCustomer, (bool newValue) {
      if (!newValue && selectedCustomer.value == null) {
        searchCustomers('');
      } else if (newValue) {
        searchResults.clear();
      }
    });

    // Register fields in Navigation Manager in logical order
    _registerNavigationFields();
    
    _loadDefaultSettings();

    // Clear on Focus logic for numeric fields with default "0"
    _setupClearOnFocus(downPaymentFocus, downPaymentController);
    _setupClearOnFocus(discountFocus, discountController);
    _setupClearOnFocus(markupValueFocus, markupValueController);

    downPaymentController.addListener(_calculateInstallment);
    cashAmountController.addListener(_calculateInstallment);
    discountController.addListener(_calculateInstallment);
    monthsController.addListener(_calculateInstallment);
    markupValueController.addListener(_calculateInstallment);
    ever(markupType, (type) {
      // If user switches to Percentage and the field is currently 0, pre-fill it with the settings default
      if (type == MarkupType.percentage && 
         (markupValueController.text == '0' || markupValueController.text.isEmpty)) {
        markupValueController.text = _defaultMarkupPercentage.toStringAsFixed(0);
      } 
      // If user switches back to Fixed and it's equal to the percentage default, reset to 0
      else if (type == MarkupType.fixed && 
               markupValueController.text == _defaultMarkupPercentage.toStringAsFixed(0)) {
        markupValueController.text = '0';
      }
      _calculateInstallment();
    });
    // Recalculate immediately when user switches to Installment mode
    ever(saleType, (_) => _calculateInstallment());
    ever(
        selectedBike,
        (_) =>
            _calculateInstallment()); // Recalculate if bike changes (price changes)
  }

  void _registerNavigationFields() {
    // 1. Search Bike
    formNavigationManager.registerField(
      focusNode: searchBikeFocus,
      isFilled: () =>
          bikeSearchController.text.isNotEmpty ||
          selectedBike.value != null,
      order: 10,
    );

    // 2. Customer
    formNavigationManager.registerField(
      focusNode: customerNameFocus,
      isFilled: () => customerNameController.text.trim().isNotEmpty,
      order: 20,
    );
    formNavigationManager.registerField(
      focusNode: customerFatherNameFocus,
      isFilled: () => customerFatherNameController.text.trim().isNotEmpty,
      order: 21,
    );
    formNavigationManager.registerField(
      focusNode: customerCnicFocus,
      isFilled: () =>
          customerCnicController.text.trim().length >= 15, // Basic check
      order: 22,
    );
    formNavigationManager.registerField(
      focusNode: customerPhoneFocus,
      isFilled: () => customerPhoneController.text.trim().length >= 12,
      order: 23,
    );
    formNavigationManager.registerField(
      focusNode: customerAddressFocus,
      isFilled: () => customerAddressController.text.trim().isNotEmpty,
      order: 24,
    );

    // 3. Witness 1
    formNavigationManager.registerField(
      focusNode: witness1NameFocus,
      isFilled: () => witness1NameController.text.trim().isNotEmpty,
      order: 30,
    );
    formNavigationManager.registerField(
      focusNode: witness1CnicFocus,
      isFilled: () => witness1CnicController.text.trim().length >= 15,
      order: 31,
    );
    formNavigationManager.registerField(
      focusNode: witness1PhoneFocus,
      isFilled: () => witness1PhoneController.text.trim().length >= 12,
      order: 32,
    );
    formNavigationManager.registerField(
      focusNode: witness1AddressFocus,
      isFilled: () => witness1AddressController.text.trim().isNotEmpty,
      order: 33,
    );

    // 4. Witness 2
    formNavigationManager.registerField(
      focusNode: witness2NameFocus,
      isFilled: () => witness2NameController.text.trim().isNotEmpty,
      order: 40,
    );
    formNavigationManager.registerField(
      focusNode: witness2CnicFocus,
      isFilled: () => witness2CnicController.text.trim().length >= 15,
      order: 41,
    );
    formNavigationManager.registerField(
      focusNode: witness2PhoneFocus,
      isFilled: () => witness2PhoneController.text.trim().length >= 12,
      order: 42,
    );
    formNavigationManager.registerField(
      focusNode: witness2AddressFocus,
      isFilled: () => witness2AddressController.text.trim().isNotEmpty,
      order: 43,
    );

    // 5. Payment Details
    formNavigationManager.registerField(
      focusNode: cashAmountFocus,
      isFilled: () => cashAmountController.text.trim().isNotEmpty,
      order: 50,
    );
    formNavigationManager.registerField(
      focusNode: downPaymentFocus,
      isFilled: () => downPaymentController.text.trim().isNotEmpty,
      order: 60,
    );
    formNavigationManager.registerField(
      focusNode: monthsFocus,
      isFilled: () => monthsController.text.trim().isNotEmpty,
      order: 61,
    );
    formNavigationManager.registerField(
      focusNode: markupValueFocus,
      isFilled: () => markupValueController.text.trim().isNotEmpty,
      order: 62,
    );
  }

  Future<void> _loadDefaultSettings() async {
    try {
      final settingsRepo = SettingsRepository(Get.find<IsarService>());
      final settings = await settingsRepo.getSettings();
      
      // Store default markup but DO NOT instantly apply it to the UI (user requested Fixed/0 behavior by default)
      _defaultMarkupPercentage = settings.defaultMarkupPercentage;
    } catch (e) {
      debugPrint('Could not load default settings: $e');
    }
  }

  void _setupClearOnFocus(FocusNode focusNode, TextEditingController controller) {
    focusNode.addListener(() {
      if (focusNode.hasFocus) {
        if (controller.text == '0') {
          controller.clear();
        }
      } else {
        if (controller.text.trim().isEmpty) {
          controller.text = '0';
        }
      }
    });
  }

  Future<void> loadAvailableBikes() async {
    final service = Get.find<IsarService>();
    final bikes = await service.isar.bikes
        .filter()
        .statusEqualTo(BikeStatusEnum.available)
        .findAll();

    availableBikes.assignAll(bikes);
  }

  void _calculateInstallment() {
    final bike = selectedBike.value;
    if (bike == null) return;
    final installment = saleType.value == SaleType.installment;
    final discountText = discountController.text.replaceAll(',', '');
    final entered = installment
        ? bike.cashSalePrice - (double.tryParse(discountText) ?? 0)
        : double.tryParse(cashAmountController.text.replaceAll(',', '')) ?? 0;
    final contextKey = '${bike.id}-${saleType.value.name}-$entered';
    if (taxInputContext.value != contextKey) {
      _taxBases.clear();
      taxInputContext.value = contextKey;
    }
    final config = taxConfig.value;
    final used = bike.condition == BikeConditionEnum.usedBike;
    taxError.value = null;
    taxQuote.value = null;
    if (config != null && SalesTaxService.applicable(config, used: used, installment: installment).isNotEmpty) {
      try {
        taxQuote.value = SalesTaxService.quote(config, enteredPaisa: SalesTaxService.toPaisa(entered),
            used: used, installment: installment, bases: _taxBases);
      } on TaxValidationException catch (error) {
        taxError.value = error.message;
      }
    }
    if (!installment) return;

    // Parse inputs
    final downPayment =
        double.tryParse(downPaymentController.text.replaceAll(',', '')) ?? 0;
    final discount =
        double.tryParse(discountController.text.replaceAll(',', '')) ?? 0;
    final months = int.tryParse(monthsController.text) ?? 0;
    final markupVal =
        double.tryParse(markupValueController.text.replaceAll(',', '')) ?? 0;

    if (months <= 0) {
      calculationResult.value = null;
      return;
    }

    try {
      final basePrice = ((bike.cashSalePrice as num?)?.toDouble() ?? 0.0) - discount;
      final result = InstallmentCalculator.calculate(
        originalPrice: bike.cashSalePrice,
        cashPrice: taxQuote.value != null ? taxQuote.value!.netPaisa / 100 : (basePrice > 0 ? basePrice : 0.0),
        markupType: markupType.value,
        markupValue: markupVal,
        downPayment: downPayment,
        months: months,
        roundMarkupToPaisa: taxQuote.value != null,
      );
      calculationResult.value = result;
    } catch (e) {
      debugPrint('Calculation Error: $e');
      calculationResult.value = null;
    }
  }

  // Dependencies
  final IsarService _isarService = Get.find<IsarService>();

  // ... (existing On Init) ...

  Future<void> finalizeSale() async {
    // Prevent multiple submissions
    if (isProcessingSale.value) {
      return;
    }

    // Validate bike selection
    if (selectedBike.value == null) {
      AppNotificationDialog.showError(
        title: 'Missing Information',
        message: 'Please select a bike before completing the sale.',
      );
      return;
    }

    // Collect missing optional fields
    final List<String> missingFields = [];

    // Validate payment details based on sale type
    if (saleType.value == SaleType.cash) {
      final error = cashBlockingError(cashAmountController.text);
      if (error != null) {
        AppNotificationDialog.showError(title: 'Cannot Complete Sale', message: error);
        return;
      }
    } else {
      // Installment validation (blocking)
      final bike = selectedBike.value!;
      final error = installmentBlockingError(
        bikePrice: bike.cashSalePrice,
        downPayment: double.tryParse(downPaymentController.text.replaceAll(',', '')) ?? -1,
        discount: double.tryParse(discountController.text.replaceAll(',', '')) ?? 0,
        months: int.tryParse(monthsController.text) ?? 0,
      );
      if (error != null) {
        AppNotificationDialog.showError(title: 'Cannot Complete Sale', message: error);
        return;
      }

      if (calculationResult.value == null) {
        AppNotificationDialog.showWarning(
          title: 'Calculation Required',
          message: 'The installment calculation is not complete. Please ensure the down payment and months are filled correctly. The calculation should update automatically.',
        );
        return;
      }
    }

    // Customer Validation
    if (isNewCustomer.value) {
      // Images
      if (customerCnicFrontPath.value == null) missingFields.add('Customer CNIC Front Image');
      if (customerCnicBackPath.value == null) missingFields.add('Customer CNIC Back Image');

      if (customerNameController.text.trim().isEmpty) missingFields.add('Customer Name');
      if (customerFatherNameController.text.trim().isEmpty) missingFields.add('Customer Father Name');
      if (customerCnicController.text.trim().isEmpty) missingFields.add('Customer CNIC');
      if (customerPhoneController.text.trim().isEmpty) missingFields.add('Customer Phone');
      if (customerAddressController.text.trim().isEmpty) missingFields.add('Customer Address');
      if (customerProfileImagePath.value == null) missingFields.add('Customer Profile Photo');
    }

    // Witness validation (optional fields, same rules for both)
    missingFields.addAll(witnessMissingFields(1,
        name: witness1NameController.text,
        cnic: witness1CnicController.text,
        phone: witness1PhoneController.text,
        address: witness1AddressController.text,
        hasFront: witness1CnicFrontPath.value != null,
        hasBack: witness1CnicBackPath.value != null));
    missingFields.addAll(witnessMissingFields(2,
        name: witness2NameController.text,
        cnic: witness2CnicController.text,
        phone: witness2PhoneController.text,
        address: witness2AddressController.text,
        hasFront: witness2CnicFrontPath.value != null,
        hasBack: witness2CnicBackPath.value != null));

    // === LOSS WARNING: Check if selling below purchase price ===
    if (saleType.value == SaleType.cash && selectedBike.value != null) {
      final saleAmount = taxQuote.value != null ? taxQuote.value!.netPaisa / 100 : double.tryParse(cashAmountController.text.replaceAll(',', '')) ?? 0;
      final purchasePrice = selectedBike.value!.purchasePrice;
      if (saleAmount > 0 && saleAmount < purchasePrice) {
        final loss = purchasePrice - saleAmount;
        final currFmt = NumberFormat.currency(locale: 'en_PK', symbol: 'Rs ', decimalDigits: 0);
        AppNotificationDialog.showConfirmation(
          title: '⚠️ Selling Below Purchase Price',
          message: 'You are selling this bike at ${currFmt.format(loss)} LOSS.\n\n'
                   'Purchase Price: ${currFmt.format(purchasePrice)}\n'
                   'Sale Price: ${currFmt.format(saleAmount)}\n\n'
                   'This loss will be deducted from your profit.',
          confirmText: 'Proceed with Loss',
          cancelText: 'Cancel Sale',
          onConfirm: () {
            if (missingFields.isNotEmpty) {
              AppNotificationDialog.showOptionalFieldsWarning(
                missingFields: missingFields,
                onProceed: _executeSale,
              );
            } else {
              _executeSale();
            }
          },
        );
        return;
      }
    }

    if (missingFields.isNotEmpty) {
      AppNotificationDialog.showOptionalFieldsWarning(
        missingFields: missingFields,
        onProceed: _executeSale,
      );
    } else {
      _executeSale();
    }
  }

  /// Internal method to execute the database operations after successful validation
  Future<void> _executeSale() async {
    if (isProcessingSale.value) return;
    isProcessingSale.value = true;
    final prepared = <File>[];
    var committed = false;

    try {
      final bikeId = selectedBike.value!.id;
      final isInstallment = saleType.value == SaleType.installment;
      double parseAmount(String value) =>
          double.tryParse(value.replaceAll(',', '')) ?? 0;
      final receivedAmount = parseAmount(
        isInstallment ? downPaymentController.text : cashAmountController.text,
      );
      // The sale is checked against the stored bike; quote from the same
      // price, or an edited price would make every retry fail as "changed".
      final storedBike = await _isarService.isar.bikes.get(bikeId);
      if (storedBike != null) selectedBike.value = storedBike;
      await _loadTaxConfig();
      final validation = taxError.value;
      if (validation != null) throw TaxValidationException(validation);
      final quote = taxQuote.value;
      quote?.requireCollectionRegistration();
      final bases = Map<String, VerifiedTaxBase>.of(_taxBases);
      if (quote != null) {
        final net = isInstallment ? SalesTaxService.toPaisa(calculationResult.value!.grandTotal) : quote.netPaisa;
        final upfront = (isInstallment ? SalesTaxService.toPaisa(receivedAmount) : net) + quote.taxPaisa;
        final confirmed = await Get.dialog<bool>(AlertDialog(
          title: const Text('Confirm sale with tax'),
          content: Text([
            'Net total: ${SalesTaxService.money(net)}',
            for (final line in quote.lines) '${line.name}: ${SalesTaxService.money(line.amountPaisa)}',
            'Total including tax: ${SalesTaxService.money(net + quote.taxPaisa)}',
            'Collect now: ${SalesTaxService.money(upfront)}',
          ].join('\n')),
          actions: [TextButton(onPressed: () => Get.back(result: false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Get.back(result: true), child: const Text('Confirm collection'))],
        ));
        if (confirmed != true) return;
      }
      final installment = isInstallment
          ? SaleInstallmentTerms(
              calculation: calculationResult.value!,
              discountAmount: parseAmount(discountController.text),
              markupType: markupType.value,
              markupValue: parseAmount(markupValueController.text),
              months: int.tryParse(monthsController.text) ?? 0,
            )
          : null;

      // Copy all photos into Media/ BEFORE the transaction: image
      // compression is slow and must not hold the DB write lock.
      final fileService = Get.find<FileService>();
      final cnicForMedia = customerCnicForSale(customerCnicController.text);
      final mediaTag = SalesTaxService.newKey();
      Future<String?> saveCustomer(String? path, String type) async {
        if (path == null) return null;
        final directory = await fileService.getCustomerMediaPath(cnicForMedia);
        prepared.add(File(path_util.join(directory, '${type}_$mediaTag.jpg')));
        return fileService.saveCustomerImage(File(path), cnicForMedia, type, tag: mediaTag);
      }
      Future<String?> saveWitness(String? path, int index, String side, String tag) async {
        if (path == null) return null;
        final directory = await fileService.getWitnessMediaPath(cnicForMedia);
        prepared.add(File(path_util.join(directory, 'witness_${tag}_${index}_$side.jpg')));
        return fileService.saveWitnessImage(File(path), cnicForMedia, index, side: side, tag: tag);
      }
      final profileFile = await saveCustomer(customerProfileImagePath.value, 'profile');
      final cnicFrontFile = await saveCustomer(customerCnicFrontPath.value, 'cnic_front');
      final cnicBackFile = await saveCustomer(customerCnicBackPath.value, 'cnic_back');
      final w1Front = await saveWitness(witness1CnicFrontPath.value, 1, 'front', mediaTag);
      final w1Back = await saveWitness(witness1CnicBackPath.value, 1, 'back', mediaTag);
      final w2Front = await saveWitness(witness2CnicFrontPath.value, 2, 'front', mediaTag);
      final w2Back = await saveWitness(witness2CnicBackPath.value, 2, 'back', mediaTag);

      String? optional(String value) => value.isEmpty ? null : value;

      final witnesses = [
        if (shouldSaveWitness(name: witness1NameController.text, cnic: witness1CnicController.text))
          SaleWitnessDetails(
            name: witness1NameController.text,
            cnic: witness1CnicController.text,
            phone: witness1PhoneController.text,
            address: optional(witness1AddressController.text),
            cnicFrontFilename: w1Front,
            cnicBackFilename: w1Back,
            isPrimary: true,
          ),
        if (shouldSaveWitness(name: witness2NameController.text, cnic: witness2CnicController.text))
          SaleWitnessDetails(
            name: witness2NameController.text,
            cnic: witness2CnicController.text,
            phone: witness2PhoneController.text,
            address: optional(witness2AddressController.text),
            cnicFrontFilename: w2Front,
            cnicBackFilename: w2Back,
            isPrimary: false,
          ),
      ];
      final investmentService = Get.isRegistered<InvestmentService>()
          ? Get.find<InvestmentService>()
          : Get.put(InvestmentService());
      final result = await SaleService(_isarService, investmentService).commit(
        SaleRequest(
          bikeId: bikeId,
          customer: SaleCustomerDetails(
            cnic: cnicForMedia,
            name: customerNameController.text,
            phone: customerPhoneController.text,
            fatherName: optional(customerFatherNameController.text),
            address: optional(customerAddressController.text),
            profileFilename: profileFile,
            cnicFrontFilename: cnicFrontFile,
            cnicBackFilename: cnicBackFile,
          ),
          receivedAmount: receivedAmount,
          installment: installment,
          witnesses: witnesses,
          customerPapersDelivered: isCustomerPapersDelivered.value,
          customerPapersPromisedDate: customerPapersPromisedDate.value,
          confirmedTax: quote,
          taxBases: bases,
        ),
      );
      committed = true;

      // If we reach here, transaction was successful

      // Refresh sales data and dashboard stats (non-critical, errors won't affect success message)
      try {
        final salesController = Get.find<SalesController>();
        await salesController.refreshSales();
      } catch (e) {
        debugPrint('SalesController refresh warning: $e');
      }

      // Only refresh dashboard if controller is registered
      if (Get.isRegistered<DashboardController>()) {
        try {
          final dashboardController = Get.find<DashboardController>();
          await dashboardController.refreshStats();
        } catch (e) {
          debugPrint('DashboardController refresh warning: $e');
        }
      }

      // Refresh investment KPIs if controller is registered
      if (Get.isRegistered<InvestmentController>()) {
        try {
          final investmentController = Get.find<InvestmentController>();
          await investmentController.loadInvestmentData();
        } catch (e) {
          debugPrint('InvestmentController refresh warning: $e');
        }
      }

      // IMPORTANT: Close the dialog FIRST, then show success message
      Get.back(); // Close the new sale dialog

      final amount = result.sale.receivedAmount.toStringAsFixed(0);
      final profit = result.sale.receivedAmount - result.bike.purchasePrice;
      AppToast.showFinancial(
        title: 'Sale Successful',
        line1: '✅ Sale Recorded — ${result.bike.model}',
        line2: result.tax != null ? 'Collected: ${SalesTaxService.money(result.tax!.upfrontPaisa)}' : result.sale.saleType == SaleType.cash
            ? 'Revenue: Rs $amount | Profit: Rs ${profit.toStringAsFixed(0)}'
            : 'Down Payment Received: Rs $amount',
      );

      // Get theme info
      final context = Get.context!;
      final isDark = Theme.of(context).brightness == Brightness.dark;
      final successColor =
          isDark ? AppColors.darkSuccess : Colors.green.shade700;
      final bgColor = isDark ? AppColors.darkSurface : Colors.green.shade50;
      final borderColor = isDark
          ? AppColors.darkSuccess.withOpacity(0.3)
          : Colors.green.shade200;
      final titleColor =
          isDark ? AppColors.darkTextPrimary : Colors.green.shade900;
      final messageColor =
          isDark ? AppColors.darkTextSecondary : Colors.green.shade800;
      final detailBgColor = isDark ? AppColors.darkCard : Colors.white;
      final labelColor =
          isDark ? AppColors.darkTextMuted : Colors.grey.shade700;
      final valueColor =
          isDark ? AppColors.darkTextPrimary : Colors.grey.shade900;

      // Show success confirmation dialog
      await Get.dialog(
        WillPopScope(
          onWillPop: () async => true,
          child: AlertDialog(
            backgroundColor: bgColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: borderColor, width: 2),
            ),
            title: Row(
              children: [
                Icon(Icons.check_circle, color: successColor, size: 32),
                const SizedBox(width: 12),
                Text(
                  'Sale Completed!',
                  style: TextStyle(
                    color: titleColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 22,
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'The sale has been successfully recorded in the database.',
                  style: TextStyle(
                    color: messageColor,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: detailBgColor,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSuccessDetailRow(
                        'Customer:',
                        customerNameController.text,
                        labelColor,
                        valueColor,
                      ),
                      const SizedBox(height: 8),
                      _buildSuccessDetailRow(
                        'Bike:',
                        selectedBike.value?.model ?? 'N/A',
                        labelColor,
                        valueColor,
                      ),
                      const SizedBox(height: 8),
                      _buildSuccessDetailRow(
                        'Type:',
                        saleType.value == SaleType.cash
                            ? 'Cash Sale'
                            : 'Installment Sale',
                        labelColor,
                        valueColor,
                      ),
                      const SizedBox(height: 8),
                      _buildSuccessDetailRow(
                        'Amount:',
                        result.tax != null
                            ? '${SalesTaxService.money(result.tax!.grossPaisa)} (collected ${SalesTaxService.money(result.tax!.upfrontPaisa)})'
                            : saleType.value == SaleType.cash
                                ? 'Rs. ${cashAmountController.text}'
                                : 'Rs. ${calculationResult.value?.grandTotal.toStringAsFixed(0) ?? '0'} (Down: Rs. ${downPaymentController.text})',
                        labelColor,
                        valueColor,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Get.back(); // Close the success dialog
                },
                style: TextButton.styleFrom(
                  backgroundColor: successColor,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text(
                  'OK',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: () {
                  Get.back();
                  _generateInvoiceForCompletedSale(result);
                },
                icon: const Icon(LucideIcons.download, size: 18),
                label: const Text(
                  'Generate Invoice',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: TextButton.styleFrom(
                  backgroundColor: isDark ? AppColors.darkPrimary : AppColors.lightPrimary,
                  foregroundColor: isDark ? Colors.black : Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ),
        ),
        barrierDismissible: true,
      );
    } catch (e, stackTrace) {
      if (!committed) {
        for (final file in prepared) {
          try {
            if (await file.exists()) await file.delete();
          } on FileSystemException catch (error) {
            debugPrint('Could not remove a staged sale photo: $error');
          }
        }
      }
      // Only reach here if the transaction actually failed
      debugPrint('======= SALE CREATION ERROR =======');
      debugPrint('Error type: ${e.runtimeType}');
      debugPrint('Error message: $e');
      debugPrint('Stack trace: $stackTrace');
      debugPrint('==================================');

      String errorMessage = e.toString();
      String title = 'Sale Failed';

      // Check for specific error types
      if (e is TaxValidationException) {
        title = 'Review Sale Tax';
        errorMessage = e.message;
        if (e.message.contains('changed')) await _loadTaxConfig();
      } else if (e is BikeNotAvailableException) {
        title = 'Bike Not Available';
        errorMessage = e.message;
      } else if (errorMessage.contains('unique') ||
          errorMessage.contains('UniqueViolation') ||
          errorMessage.contains('duplicate') ||
          errorMessage.contains('already exists')) {
        title = 'Sale Failed - Duplicate Customer';

        if (errorMessage.contains('cnic') || errorMessage.contains('CNIC')) {
          errorMessage =
              'A customer with CNIC "${customerCnicController.text}" already exists in the database. '
              'Please either:\n'
              '• Use the existing customer (search in step 2), or\n'
              '• Enter a different CNIC number for this new customer.';
        } else {
          errorMessage =
              'This customer information already exists in the database. Please check if the customer is already registered or use different details.';
        }
      } else if (errorMessage.contains('LateInitialization') ||
          errorMessage.contains('has not been initialized')) {
        title = 'Sale Failed - Missing Data';

        // Identify which field
        if (errorMessage.contains('cashSalePrice')) {
          errorMessage =
              'The selected bike does not have a price configured. Please select a different bike or contact the administrator.';
        } else if (errorMessage.contains('fullName') ||
            errorMessage.contains('cnicNumber') ||
            errorMessage.contains('phoneNumber')) {
          errorMessage =
              'Customer information is incomplete. Please fill all required fields (Name, CNIC, Phone).';
        } else {
          final errorStr = e.toString();
          errorMessage =
              'Some required data is missing. Please ensure all fields are filled. Error: ${errorStr.length > 100 ? errorStr.substring(0, 100) : errorStr}';
        }
      } else if (errorMessage.contains('Invalid') ||
          errorMessage.contains('null')) {
        title = 'Sale Failed - Invalid Data';
        errorMessage =
            'Some data is invalid. Please check all fields and try again.';
      } else if (errorMessage.contains('Isar') ||
          errorMessage.contains('database')) {
        title = 'Sale Failed - Database Error';
        // Provide more details in the error message
        final errorDetails = errorMessage.length > 200
            ? '${errorMessage.substring(0, 200)}...'
            : errorMessage;
        errorMessage = 'A database error occurred while saving the sale.\n\n'
            'Details: $errorDetails\n\n'
            'Please try again or contact support if the problem persists.';
      } else {
        // Generic error with more details
        title = 'Sale Failed';
        errorMessage =
            'Could not complete the sale. Error: ${errorMessage.length > 150 ? '${errorMessage.substring(0, 150)}...' : errorMessage}';
      }

      // Show error dialog instead of just snackbar for better visibility
      Get.dialog(
        AlertDialog(
          backgroundColor: Colors.red.shade50,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.red.shade200, width: 2),
          ),
          title: Row(
            children: [
              Icon(Icons.error, color: Colors.red.shade700, size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: Colors.red.shade900,
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            errorMessage,
            style: TextStyle(
              color: Colors.red.shade800,
              fontSize: 15,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Get.back(); // Close the error dialog
              },
              style: TextButton.styleFrom(
                backgroundColor: Colors.red.shade700,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text(
                'OK',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        barrierDismissible: true,
      );
    } finally {
      // Reset processing state
      isProcessingSale.value = false;
    }
  }

  // Helper method for success dialog detail rows
  Widget _buildSuccessDetailRow(
      String label, String value, Color labelColor, Color valueColor) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: labelColor,
            fontSize: 14,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            style: TextStyle(
              color: valueColor,
              fontSize: 14,
            ),
            overflow: TextOverflow.ellipsis,
            maxLines: 2,
          ),
        ),
      ],
    );
  }

  void nextStep() {
    if (currentStep.value < 2) {
      currentStep.value++;
    } else {
      // Last Step -> Finalize
      finalizeSale();
    }
  }

  void previousStep() {
    if (currentStep.value > 0) {
      currentStep.value--;
    }
  }

  Future<void> _generateInvoiceForCompletedSale(SaleCommitResult result) async {
    try {
      AppToast.showInfo(title: 'Exporting', message: 'Generating invoice...');
      final pdfService = Get.find<ReportPdfService>();
      final isCash = saleType.value == SaleType.cash;
      final today = DateFormat('dd/MM/yyyy').format(DateTime.now());

      final witnesses = <Map<String, String>>[];
      if (witness1NameController.text.isNotEmpty) {
        witnesses.add({
          'fullName': witness1NameController.text,
          'cnicNumber': witness1CnicController.text,
          'phoneNumber': witness1PhoneController.text,
        });
      }
      if (showWitness2.value && witness2NameController.text.isNotEmpty) {
        witnesses.add({
          'fullName': witness2NameController.text,
          'cnicNumber': witness2CnicController.text,
          'phoneNumber': witness2PhoneController.text,
        });
      }

      final saleMap = <String, dynamic>{
        'customerName': customerNameController.text,
        'customerCnic': customerCnicController.text,
        'customerContact': customerPhoneController.text,
        'customerAddress': customerAddressController.text,
        if (selectedBike.value != null) ...SalesController.invoiceBikeFields(selectedBike.value!),
        'bikeModel': selectedBike.value == null ? '' : '${selectedBike.value!.model} ${selectedBike.value!.brand}',
        'bikeYear': selectedBike.value?.modelYear.toString() ?? '',
        'bikeColor': selectedBike.value?.color ?? '',
        'bikeChassisNumber': selectedBike.value?.chassisNumber ?? '',
        'bikeEngineNumber': selectedBike.value?.engineNumber ?? '',
        'bikeCondition': selectedBike.value?.condition.name,
        'bikeRegistrationNumber': selectedBike.value?.registrationNumber,
        'isCash': isCash,
        'saleDate': today,
        'witnesses': witnesses,
      };

      if (isCash) {
        final amount = double.tryParse(cashAmountController.text.replaceAll(',', '')) ?? 0;
        saleMap['amountPaid'] = amount;
        saleMap['sellingPrice'] = amount;
        saleMap['amountRemaining'] = 0.0;
      } else {
        final calc = calculationResult.value;
        final downPayment = double.tryParse(downPaymentController.text.replaceAll(',', '')) ?? 0;
        saleMap['amountPaid'] = downPayment;
        saleMap['sellingPrice'] = calc?.grandTotal ?? 0;
        saleMap['amountRemaining'] = (calc?.grandTotal ?? 0) - downPayment;
        saleMap['installmentMonthlyPayment'] = calc?.monthlyEMI ?? 0;
        saleMap['installmentDuration'] = int.tryParse(monthsController.text) ?? 12;
      }

      if (result.tax != null) saleMap['taxReceipt'] = result.tax;
      saleMap['amountPaid'] = result.sale.receivedAmount;
      final filePath = await pdfService.generateSaleInvoice(saleData: saleMap);
      if (filePath != null) {
        AppToast.showSuccess(title: 'Success', message: 'Invoice saved to $filePath');
      } else {
        AppNotificationDialog.showError(title: 'Error', message: 'Failed to generate invoice');
      }
    } catch (e) {
      AppNotificationDialog.showError(title: 'Error', message: 'Failed: $e');
    }
  }
}
// Removed duplicate SaleType Enum
