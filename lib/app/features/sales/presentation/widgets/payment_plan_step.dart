import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tahir_showroom/app/core/constants/app_colors.dart';
import 'package:tahir_showroom/app/core/constants/app_spacing.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';
import 'package:tahir_showroom/app/data/models/sale.dart';
import 'package:tahir_showroom/app/data/models/sales_tax.dart';
import 'package:tahir_showroom/app/features/sales/domain/sales_tax_service.dart';
import 'package:tahir_showroom/app/features/sales/presentation/controllers/new_sale_controller.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:tahir_showroom/app/core/constants/app_radius.dart';
import 'package:tahir_showroom/app/core/widgets/app_text_field.dart';
import 'package:tahir_showroom/app/core/utils/thousands_separator_input_formatter.dart';
import 'package:tahir_showroom/app/features/sales/presentation/widgets/price_summary_card.dart';
import 'package:tahir_showroom/app/core/widgets/blinking_focus_builder.dart';
import 'package:intl/intl.dart';

class PaymentPlanStep extends StatelessWidget {
  const PaymentPlanStep({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<NewSaleController>();

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Sale Type Switch
          Obx(() => Row(
                children: [
                  Expanded(
                    child: _buildToggle(
                      context,
                      'Cash Sale',
                      controller.saleType.value == SaleType.cash,
                      () => controller.saleType.value = SaleType.cash,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _buildToggle(
                      context,
                      'Installment',
                      controller.saleType.value == SaleType.installment,
                      () => controller.saleType.value = SaleType.installment,
                    ),
                  ),
                ],
              )),
          const SizedBox(height: AppSpacing.lg),

          // Dynamic Content
          Obx(() {
            if (controller.saleType.value == SaleType.cash) {
              return _buildCashForm(controller);
            } else {
              return _buildInstallmentForm(context, controller);
            }
          }),
          Obx(() {
            final config = controller.taxConfig.value;
            if (config?.enabled != true) return const SizedBox.shrink();
            final error = controller.taxError.value;
            final quote = controller.taxQuote.value;
            final installment = controller.saleType.value == SaleType.installment;
            final calculation = controller.calculationResult.value;
            final amount = installment ? calculation?.grandTotal : (quote?.netPaisa ?? 0) / 100;
            final down = SalesTaxService.parsePaisa(controller.downPaymentController.text) ?? 0;
            final net = amount == null ? null : (amount * 100).round();
            return Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(config!.mode == TaxPriceMode.included ? 'Taxes · price includes tax' : 'Taxes · added to entered price'),
                for (final rule in controller.verifiedTaxRules)
                  _VerifiedTaxFields(
                    key: ValueKey('${controller.taxInputContext.value}-${rule.key}'),
                    rule: rule,
                    controller: controller,
                  ),
                if (error != null) Text(error, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                if (quote == null && error == null) const Text('No applicable tax'),
                if (quote != null) ...[
                  if (quote.requiresRegistration)
                    const Text('Estimate only. Add the showroom STRN under Tax options to collect federal sales tax.'),
                  for (final line in quote.lines)
                    Text('${line.name}: ${SalesTaxService.money(line.amountPaisa)}'),
                  if (net != null) Text('Total including tax: ${SalesTaxService.money(net + quote.taxPaisa)}'),
                  if (installment) Text('Collect now: ${SalesTaxService.money(down + quote.taxPaisa)}'),
                ],
              ],
            )));
          }),
        ],
      ),
    );
  }

  Widget _buildToggle(
      BuildContext context, String text, bool isSelected, VoidCallback onTap) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: 200.ms,
        height: 40,
        decoration: BoxDecoration(
          color: isSelected
              ? primary
              : (isDark ? Colors.grey[800] : Colors.grey[200]),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: isSelected
              ? Border.all(color: primary, width: 2)
              : Border.all(color: Colors.transparent),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                      color: primary.withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2))
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: Text(
          text,
          style: TextStyle(
            color: isSelected
                ? Colors.white
                : (isDark ? Colors.white70 : Colors.black87),
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  Widget _buildCashForm(NewSaleController controller) {
    return Column(
      children: [
        // Display original bike price
        Obx(() {
          final bike = controller.selectedBike.value;
          if (bike == null) return const SizedBox.shrink();
          final formatter = NumberFormat('#,###', 'en_US');
          return Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            margin: const EdgeInsets.only(bottom: AppSpacing.md),
            decoration: BoxDecoration(
              color: Colors.blue.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.blue.withOpacity(0.3)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Original Selling Price:', style: TextStyle(fontWeight: FontWeight.bold)),
                Text('Rs ${formatter.format(bike.cashSalePrice)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ],
            ),
          );
        }),

        BlinkingFocusBuilder(
          focusNode: controller.cashAmountFocus,
          child: AppTextField(
            label: 'Received Amount (Rs)',
            prefixIcon: LucideIcons.banknote,
            controller: controller.cashAmountController,
            focusNode: controller.cashAmountFocus,
            textInputAction: TextInputAction.next,
            hint: 'Enter full cash amount',
            formNavigationManager: controller.formNavigationManager,
            inputFormatters: [ThousandsSeparatorInputFormatter()],
            onChanged: (_) => controller.update(['cashDiscount']), // Update specific builder
          ),
        ),
        
        // Dynamic Discount specific for Cash Sale
        GetBuilder<NewSaleController>(
          id: 'cashDiscount',
          builder: (ctrl) {
            final bike = ctrl.selectedBike.value;
            if (bike == null) return const SizedBox.shrink();
            
            final received = double.tryParse(ctrl.cashAmountController.text.replaceAll(',', '')) ?? 0;
            if (received <= 0) return const SizedBox.shrink();
            
            final discount = bike.cashSalePrice - received;
            if (discount <= 0) return const SizedBox.shrink(); // No discount applied

            final formatter = NumberFormat('#,###', 'en_US');
            final discountPercentage = (discount / bike.cashSalePrice) * 100;
            return Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: Container(
                 padding: const EdgeInsets.all(AppSpacing.sm),
                 decoration: BoxDecoration(
                   color: Colors.green.withOpacity(0.1),
                   borderRadius: BorderRadius.circular(4),
                   border: Border.all(color: Colors.green.withOpacity(0.3)),
                 ),
                 child: Row(
                   children: [
                     const Icon(LucideIcons.tags, color: Colors.green, size: 16),
                     const SizedBox(width: 8),
                     Text('Discount Applied: Rs ${formatter.format(discount)} (${discountPercentage.toStringAsFixed(1)}%)', 
                        style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                   ],
                 ),
              )
            );
          },
        ),

        const SizedBox(height: 20),
        const Text('Cash sale marks bike as SOLD immediately.',
            style: TextStyle(color: Colors.grey)),
      ],
    );
  }

  Widget _buildInstallmentForm(
      BuildContext context, NewSaleController controller) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // BASE PRICE & DISCOUNT
        Obx(() {
          final bike = controller.selectedBike.value;
          if (bike == null) return const SizedBox.shrink();
          final formatter = NumberFormat('#,###', 'en_US');
          return Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            margin: const EdgeInsets.only(bottom: AppSpacing.md),
            decoration: BoxDecoration(
              color: Colors.blue.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.blue.withOpacity(0.3)),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Original Selling Price:', style: TextStyle(fontWeight: FontWeight.bold)),
                    Text('Rs ${formatter.format(bike.cashSalePrice)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                BlinkingFocusBuilder(
                  focusNode: controller.discountFocus,
                  child: AppTextField(
                    label: 'Discount (Rs) [Optional]',
                    prefixIcon: LucideIcons.tags,
                    controller: controller.discountController,
                    focusNode: controller.discountFocus,
                    textInputAction: TextInputAction.next,
                    formNavigationManager: controller.formNavigationManager,
                    inputFormatters: [ThousandsSeparatorInputFormatter()],
                  ),
                ),
              ],
            ),
          );
        }),

        // MARKUP CONFIGURATION
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.withOpacity(0.3)),
            borderRadius: BorderRadius.circular(8),
            color: isDark ? Colors.black26 : Colors.grey[50],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Markup Configuration',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  // Type Dropdown
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<MarkupType>(
                      initialValue: controller.markupType.value,
                      items: const [
                        DropdownMenuItem(
                            value: MarkupType.percentage,
                            child: Text('Percentage (%)')),
                        DropdownMenuItem(
                            value: MarkupType.fixed,
                            child: Text('Fixed Amount (Rs)')),
                      ],
                      onChanged: (val) => controller.markupType.value = val!,
                      decoration:
                          const InputDecoration(labelText: 'Markup Type'),
                    ),
                  ),
                  const SizedBox(width: 16),

                  // Value Input
                  Expanded(
                    flex: 3,
                    child: BlinkingFocusBuilder(
                      focusNode: controller.markupValueFocus,
                      child: AppTextField(
                        label: 'Markup Value',
                        prefixIcon: LucideIcons.trendingUp,
                        controller: controller.markupValueController,
                        focusNode: controller.markupValueFocus,
                        textInputAction: TextInputAction.next,
                        formNavigationManager: controller.formNavigationManager,
                        inputFormatters: [ThousandsSeparatorInputFormatter()],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // TERMS
        Row(
          children: [
            Expanded(
              child: BlinkingFocusBuilder(
                focusNode: controller.downPaymentFocus,
                child: AppTextField(
                  label: 'Down Payment (Rs)',
                  prefixIcon: LucideIcons.download,
                  controller: controller.downPaymentController,
                  focusNode: controller.downPaymentFocus,
                  textInputAction: TextInputAction.next,
                  formNavigationManager: controller.formNavigationManager,
                  inputFormatters: [ThousandsSeparatorInputFormatter()],
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: BlinkingFocusBuilder(
                focusNode: controller.monthsFocus,
                child: AppTextField(
                  label: 'Installments (Months)',
                  prefixIcon: LucideIcons.calendar,
                  controller: controller.monthsController,
                  focusNode: controller.monthsFocus,
                  textInputAction: TextInputAction.next,
                  formNavigationManager: controller.formNavigationManager,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),

        // Live Calculation Result
        Obx(() {
          final result = controller.calculationResult.value;
          if (result == null) return const SizedBox.shrink();

          final downPayment =
              double.tryParse(controller.downPaymentController.text.replaceAll(',', '')) ?? 0;

          return Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: PriceSummaryCard(
              result: result,
              downPayment: downPayment,
            ),
          );
        }),
      ],
    );
  }
}

class _VerifiedTaxFields extends StatefulWidget {
  const _VerifiedTaxFields({super.key, required this.rule, required this.controller});
  final TaxRule rule;
  final NewSaleController controller;

  @override
  State<_VerifiedTaxFields> createState() => _VerifiedTaxFieldsState();
}

class _VerifiedTaxFieldsState extends State<_VerifiedTaxFields> {
  String _amount = '';
  String _reference = '';

  void _update() => widget.controller.updateTaxBase(widget.rule.key, _amount, _reference);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(children: [
      Expanded(child: TextFormField(
        decoration: InputDecoration(labelText: '${widget.rule.name} verified value (Rs)'),
        onChanged: (text) { _amount = text; _update(); },
      )),
      const SizedBox(width: 12),
      Expanded(child: TextFormField(
        decoration: const InputDecoration(labelText: 'Valuation reference'),
        onChanged: (text) { _reference = text; _update(); },
      )),
    ]),
  );
}
