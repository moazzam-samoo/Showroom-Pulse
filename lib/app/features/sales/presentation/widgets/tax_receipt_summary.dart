import 'package:flutter/material.dart';
import 'package:tahir_showroom/app/data/models/sales_tax.dart';
import 'package:tahir_showroom/app/features/sales/domain/sales_tax_service.dart';

class TaxReceiptSummary extends StatelessWidget {
  const TaxReceiptSummary({super.key, required this.receipt});
  final SaleTaxRecord? receipt;

  @override
  Widget build(BuildContext context) {
    final tax = receipt;
    if (tax == null) return const SizedBox.shrink();
    return Card(
        child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Sale tax · ${tax.receiptNumber}'),
        Text('Net sale: ${SalesTaxService.money(tax.netPaisa)}'),
        for (final line in tax.lines)
          Text('${line.name}: ${SalesTaxService.money(line.amountPaisa)}'),
        Text(
            'Invoice total including tax: ${SalesTaxService.money(tax.grossPaisa)}'),
        Text('Collected at sale: ${SalesTaxService.money(tax.upfrontPaisa)}'),
      ]),
    ));
  }
}

// Authored by: Moazzam Samoo
