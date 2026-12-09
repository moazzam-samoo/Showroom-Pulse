import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/core/services/isar_service.dart';
import 'package:tahir_showroom/app/core/services/pdf_output.dart';
import 'package:tahir_showroom/app/core/license/license_notice.dart';
import 'package:tahir_showroom/app/data/models/sales_tax.dart';
import 'package:tahir_showroom/app/features/reports/domain/tax_remittance_service.dart';
import 'package:tahir_showroom/app/features/sales/domain/sales_tax_service.dart';
import 'package:tahir_showroom/app/features/settings/presentation/widgets/tax_settings_section.dart';

enum _TaxEventType { collection, cancellation, remittance }

typedef _TaxEvent = ({
  DateTime date,
  _TaxEventType type,
  String name,
  String reference,
  String? ruleKey,
  bool federal,
  int paisa,
  int? remittanceId
});

Future<List<_TaxEvent>> _taxEvents(Isar isar) => isar.txn(() async {
      final receipts = await isar.saleTaxRecords.where().findAll();
      final remittances = await isar.taxRemittances.where().findAll();
      return [
        for (final receipt in receipts)
          for (final line in receipt.lines) ...[
            (
              date: receipt.issuedAt,
              type: _TaxEventType.collection,
              name: line.name,
              reference: receipt.receiptNumber,
              ruleKey: line.ruleKey,
              federal: line.federal,
              paisa: line.amountPaisa,
              remittanceId: null
            ),
            if (receipt.cancelledAt != null)
              (
                date: receipt.cancelledAt!,
                type: _TaxEventType.cancellation,
                name: line.name,
                reference: receipt.receiptNumber,
                ruleKey: line.ruleKey,
                federal: line.federal,
                paisa: -line.amountPaisa,
                remittanceId: null
              ),
          ],
        for (final entry in remittances)
          (
            date: entry.date,
            type: _TaxEventType.remittance,
            name: entry.federal ? 'Federal sales tax' : 'Other tax',
            reference: entry.reference,
            ruleKey: null,
            federal: entry.federal,
            paisa: -entry.amountPaisa,
            remittanceId: entry.id
          ),
      ]..sort((a, b) => b.date.compareTo(a.date));
    });

class TaxLiabilityTile extends StatelessWidget {
  const TaxLiabilityTile({super.key});

  @override
  Widget build(BuildContext context) => FutureBuilder<List<_TaxEvent>>(
        future: _taxEvents(Get.find<IsarService>().isar),
        builder: (context, snapshot) {
          final events = snapshot.data;
          if (events == null || events.isEmpty) return const SizedBox.shrink();
          final liability =
              events.fold<int>(0, (sum, event) => sum + event.paisa);
          return ListTile(
              title: const Text('Tax liability'),
              subtitle:
                  const Text('Collections less cancellations and remittances'),
              trailing: Text(SalesTaxService.money(liability)));
        },
      );
}

class TaxReportView extends StatefulWidget {
  const TaxReportView({super.key});
  @override
  State<TaxReportView> createState() => _TaxReportViewState();
}

class _TaxReportViewState extends State<TaxReportView> {
  Isar get _isar => Get.find<IsarService>().isar;
  late Future<List<_TaxEvent>> _events = _taxEvents(_isar);
  DateTimeRange? _period;
  String _classification = 'all';
  String? _rule;
  bool _busy = false;

  Future<void> _pickPeriod() async {
    final today = DateTime.now();
    final period = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2000),
        lastDate: today,
        initialDateRange: _period);
    if (period != null && mounted) setState(() => _period = period);
  }

  Future<void> _export(List<_TaxEvent> events, Map<String, int> totals) async {
    try {
      String cell(String input) {
        final prefix = RegExp(r'^\s*[=+\-@]').hasMatch(input) ? "'" : '';
        return '"$prefix${input.replaceAll('"', '""')}"';
      }

      final csv = [
        'Date,Event,Tax,Reference,PKR',
        for (final row in events)
          [
            row.date.toIso8601String(),
            row.type.name,
            cell(row.name),
            cell(row.reference),
            (row.paisa / 100).toStringAsFixed(2)
          ].join(','),
        '',
        'Summary,PKR',
        for (final entry in totals.entries)
          '${cell(entry.key)},${(entry.value / 100).toStringAsFixed(2)}',
      ].join('\r\n');
      final file = File(PdfOutput.uniquePath(
          await PdfOutput.outputDir(), 'Tax_Report',
          ext: '.csv'));
      await file.writeAsString(csv, flush: true);
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Saved to ${file.path}')));
    } on FileSystemException catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Export failed: ${error.message}')));
    }
  }

  TaxRemittanceService get _remittances => TaxRemittanceService(_isar);

  void _reload() {
    final refreshed = _taxEvents(_isar);
    setState(() => _events = refreshed);
  }

  /// Record a new remittance, or edit the one with [id]. Tax paid to the
  /// authority only lowers the liability; cash and pools do not change.
  Future<void> _editRemittance([int? id]) async {
    if (!licenseAllowsWrite()) return;
    final existing = id == null ? null : await _remittances.byId(id);
    if (!mounted || (id != null && existing == null)) return;
    var federal = existing?.federal ?? true;
    final amount = TextEditingController(
        text: existing == null ? '' : (existing.amountPaisa / 100).toStringAsFixed(2));
    final reference = TextEditingController(text: existing?.reference ?? '');
    String? error;
    var date = DateUtils.dateOnly(existing?.date ?? DateTime.now());
    final value = await showDialog<TaxRemittance>(
        context: context,
        builder: (context) => StatefulBuilder(
            builder: (context, update) => AlertDialog(
                  title: Text(existing == null
                      ? 'Record tax remittance'
                      : 'Edit tax remittance'),
                  content: Column(mainAxisSize: MainAxisSize.min, children: [
                    DropdownButtonFormField<bool>(
                        initialValue: federal,
                        items: const [
                          DropdownMenuItem(
                              value: true, child: Text('Federal sales tax')),
                          DropdownMenuItem(
                              value: false, child: Text('Other tax'))
                        ],
                        onChanged: (value) => federal = value!),
                    TextButton(
                        onPressed: () async {
                          final selected = await showDatePicker(
                              context: context,
                              firstDate: DateTime(2000),
                              lastDate: DateTime.now(),
                              initialDate: date);
                          if (selected != null && context.mounted)
                            update(() => date = selected);
                        },
                        child: Text(DateFormat.yMMMd().format(date))),
                    TextField(
                        controller: amount,
                        decoration: InputDecoration(
                            labelText: 'Amount (Rs)', errorText: error)),
                    TextField(
                        controller: reference,
                        decoration: const InputDecoration(
                            labelText: 'Payment reference')),
                  ]),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel')),
                    FilledButton(
                        onPressed: () {
                          final paisa = SalesTaxService.parsePaisa(amount.text);
                          final ref = reference.text.trim();
                          if (paisa == null || paisa <= 0 || ref.isEmpty) {
                            update(() => error =
                                'Enter an amount and payment reference.');
                            return;
                          }
                          // An edit changes the loaded row, so its uid stays.
                          Navigator.pop(
                              context,
                              (existing ?? TaxRemittance())
                                ..date = date
                                ..amountPaisa = paisa
                                ..reference = ref
                                ..federal = federal);
                        },
                        child: const Text('Continue'))
                  ],
                )));
    amount.dispose();
    reference.dispose();
    if (value == null ||
        !mounted ||
        await confirmTaxPassword(context) == null ||
        !mounted) return;
    setState(() => _busy = true);
    try {
      final due = await _remittances.liability(
          federal: value.federal, excludingId: existing?.id);
      if (!mounted) return;
      if (value.amountPaisa > due) {
        final confirmed = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
                  title: const Text('Remittance exceeds recorded liability'),
                  content: Text(
                      'Recorded liability: ${SalesTaxService.money(due)}.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancel')),
                    FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Record anyway'))
                  ],
                ));
        if (confirmed != true) return;
      }
      await _remittances.save(value);
      if (mounted) _reload();
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not save remittance: $error')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteRemittance(_TaxEvent event) async {
    if (!licenseAllowsWrite()) return;
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: const Text('Delete this remittance?'),
              content: Text(
                  '${event.name} · ${DateFormat.yMMMd().format(event.date)} · ${event.reference}\n'
                  '${SalesTaxService.money(-event.paisa)} will be added back to the tax liability.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel')),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Delete'))
              ],
            ));
    if (confirmed != true ||
        !mounted ||
        await confirmTaxPassword(context) == null ||
        !mounted) return;
    setState(() => _busy = true);
    try {
      await _remittances.delete(event.remittanceId!);
      if (mounted) _reload();
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not delete remittance: $error')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<_TaxEvent>>(
        future: _events,
        builder: (context, snapshot) {
          final events = snapshot.data;
          if (events == null)
            return Center(
                child: snapshot.hasError
                    ? const Text('Could not load tax records.')
                    : const CircularProgressIndicator());
          final scoped = events.where((event) =>
              _classification == 'all' ||
              event.federal == (_classification == 'federal'));
          final end = _period == null
              ? null
              : DateTime(
                  _period!.end.year, _period!.end.month, _period!.end.day + 1);
          final period = scoped
              .where((event) =>
                  _period == null ||
                  (!event.date.isBefore(_period!.start) &&
                      event.date.isBefore(end!)))
              .toList();
          final opening = _period == null
              ? 0
              : scoped
                  .where((event) => event.date.isBefore(_period!.start))
                  .fold<int>(0, (sum, event) => sum + event.paisa);
          int total(_TaxEventType type) => period
              .where((event) => event.type == type)
              .fold(0, (sum, event) => sum + event.paisa);
          final collected = total(_TaxEventType.collection);
          final cancelled = total(_TaxEventType.cancellation);
          final paid = total(_TaxEventType.remittance);
          final totals = {
            'Opening liability': opening,
            'Collections': collected,
            'Cancellations': -cancelled,
            'Net collected': collected + cancelled,
            'Remittances': -paid,
            'Closing liability': opening + collected + cancelled + paid
          };
          final names = {
            for (final event in scoped)
              if (event.ruleKey != null) event.ruleKey!: event.name
          };
          final visible = period
              .where((event) => _rule == null || event.ruleKey == _rule)
              .toList();
          return ListView(padding: const EdgeInsets.all(20), children: [
            Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton(
                      onPressed: _pickPeriod,
                      child: Text(_period == null
                          ? 'All dates'
                          : '${DateFormat.yMMMd().format(_period!.start)} – ${DateFormat.yMMMd().format(_period!.end)}')),
                  if (_period != null)
                    TextButton(
                        onPressed: () => setState(() => _period = null),
                        child: const Text('Clear dates')),
                  DropdownButton<String>(
                      value: _classification,
                      items: const [
                        DropdownMenuItem(
                            value: 'all', child: Text('All classifications')),
                        DropdownMenuItem(
                            value: 'federal', child: Text('Federal sales tax')),
                        DropdownMenuItem(
                            value: 'other', child: Text('Other tax')),
                      ],
                      onChanged: (value) => setState(() {
                            _classification = value!;
                            _rule = null;
                          })),
                  DropdownButton<String>(
                      value: _rule ?? '',
                      items: [
                        const DropdownMenuItem(
                            value: '', child: Text('All receipt rules')),
                        for (final entry in names.entries)
                          DropdownMenuItem(
                              value: entry.key, child: Text(entry.value))
                      ],
                      onChanged: (value) =>
                          setState(() => _rule = value == '' ? null : value)),
                  OutlinedButton(
                      onPressed: () => _export(
                          visible,
                          _rule == null
                              ? totals
                              : {
                                  'Selected rule movement': visible.fold(
                                      0, (sum, event) => sum + event.paisa),
                                }),
                      child: const Text('Export CSV')),
                  FilledButton(
                      onPressed: _busy ? null : () => _editRemittance(),
                      child: const Text('Record remittance')),
                ]),
            if (_rule == null)
              for (final entry in totals.entries)
                ListTile(
                    dense: true,
                    title: Text(entry.key),
                    trailing: Text(SalesTaxService.money(entry.value))),
            if (visible.isEmpty)
              const ListTile(title: Text('No tax activity for this filter.')),
            for (final event in visible)
              ListTile(
                title: Text('${event.name} · ${event.type.name}'),
                subtitle: Text(
                    '${DateFormat.yMMMd().format(event.date)} · ${event.reference}'),
                trailing: event.remittanceId == null
                    ? Text(SalesTaxService.money(event.paisa))
                    : Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(SalesTaxService.money(event.paisa)),
                        const SizedBox(width: 8),
                        IconButton(
                            tooltip: 'Edit remittance',
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            onPressed: _busy
                                ? null
                                : () => _editRemittance(event.remittanceId)),
                        IconButton(
                            tooltip: 'Delete remittance',
                            icon: const Icon(Icons.delete_outline, size: 18),
                            onPressed:
                                _busy ? null : () => _deleteRemittance(event)),
                      ]),
              ),
          ]);
        },
      );
}

// Authored by: Moazzam Samoo
