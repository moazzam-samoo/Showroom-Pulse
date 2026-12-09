import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tahir_showroom/app/core/services/isar_service.dart';
import 'package:tahir_showroom/app/data/models/sales_tax.dart';
import 'package:tahir_showroom/app/features/sales/domain/sales_tax_service.dart';

class TaxPriceHint extends StatefulWidget {
  const TaxPriceHint({super.key});

  @override
  State<TaxPriceHint> createState() => _TaxPriceHintState();
}

class _TaxPriceHintState extends State<TaxPriceHint> {
  late final _config = Get.isRegistered<IsarService>()
      ? SalesTaxService(Get.find<IsarService>().isar).config()
      : null;

  @override
  Widget build(BuildContext context) => FutureBuilder<TaxConfig>(
        future: _config,
        builder: (context, snapshot) {
          final config = snapshot.data;
          if (config?.enabled != true) return const SizedBox.shrink();
          return Text(config!.mode == TaxPriceMode.included
              ? 'Selling price includes applicable tax.'
              : 'Applicable tax is added at checkout.');
        },
      );
}

// Authored by: Moazzam Samoo
