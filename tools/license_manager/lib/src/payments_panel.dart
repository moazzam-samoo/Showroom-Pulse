import 'package:flutter/material.dart';
import 'package:license_admin/payment_ledger.dart';
import 'package:license_admin/showroom_repository.dart';

import 'format.dart';
import 'manager_controller.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// `2026-12` → `Dec 2026`
String monthLabel(String month) {
  final p = month.split('-');
  return '${_months[int.parse(p[1]) - 1]} ${p[0]}';
}

/// LM03 · Payments: one ledger for offline licenses and Cloud, with totals
/// per month (Pakistan dates).
class PaymentsPanel extends StatefulWidget {
  const PaymentsPanel({super.key, required this.controller});
  final ManagerController controller;

  @override
  State<PaymentsPanel> createState() => _PaymentsPanelState();
}

class _PaymentsPanelState extends State<PaymentsPanel> {
  /// null: all months.
  String? month;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final totals = c.monthTotals;
    final rows = month == null ? c.ledger : c.ledger.where((e) => e.month == month).toList();
    final bold = Theme.of(context).textTheme.titleMedium;
    if (c.ledger.isEmpty) {
      return const Center(
        child: Text('No payments yet. Renewals, extensions, Lifetime and Cloud payments show here.',
            key: Key('payments-empty')),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text('Totals per month', style: bold),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final t in totals)
              _MonthCard(
                key: Key('month-${t.month}'),
                total: t,
                selected: month == t.month,
                onTap: () => setState(() => month = month == t.month ? null : t.month),
              ),
          ],
        ),
        const SizedBox(height: 24),
        Row(children: [
          Expanded(
            child: Text(month == null ? 'All payments (${rows.length})' : '${monthLabel(month!)} (${rows.length})',
                style: bold),
          ),
          if (month != null) TextButton(onPressed: () => setState(() => month = null), child: const Text('Show all')),
        ]),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            key: const Key('ledger'),
            columns: const [
              DataColumn(label: Text('Date')),
              DataColumn(label: Text('Showroom')),
              DataColumn(label: Text('For')),
              DataColumn(label: Text('Amount'), numeric: true),
              DataColumn(label: Text('Method')),
              DataColumn(label: Text('TID')),
              DataColumn(label: Text('Recorded by')),
            ],
            rows: [
              for (final e in rows)
                DataRow(cells: [
                  DataCell(Text(formatDisplayDate(e.at.toLocal()))),
                  DataCell(Text(e.showroom.isEmpty ? '-' : e.showroom)),
                  DataCell(Text(e.kindLabel)),
                  DataCell(Text(formatRs(e.amountPkr))),
                  DataCell(Text(e.methodLabel.isEmpty ? '-' : e.methodLabel)),
                  DataCell(SelectableText(e.tid.isEmpty ? '-' : e.tid)),
                  DataCell(Text(e.recordedBy)),
                ]),
            ],
          ),
        ),
      ],
    );
  }
}

class _MonthCard extends StatelessWidget {
  const _MonthCard({super.key, required this.total, required this.selected, required this.onTap});
  final MonthTotal total;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 220,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? scheme.primary : scheme.outlineVariant, width: selected ? 2 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(monthLabel(total.month), style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(formatRs(total.licensePkr + total.cloudPkr),
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text('Licenses ${formatRs(total.licensePkr)} · Cloud ${formatRs(total.cloudPkr)}',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
            Text('${total.count} payment${total.count == 1 ? '' : 's'}',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}

/// LM02: the payments of one showroom (licenses and Cloud), for its detail pane.
class ShowroomPayments extends StatelessWidget {
  const ShowroomPayments({super.key, required this.entries});
  final List<LedgerEntry> entries;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const Text('No payments recorded.', key: Key('detail-no-payments'));
    final total = entries.fold(0, (n, e) => n + e.amountPkr);
    return Column(
      key: const Key('detail-payments'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final e in entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              SizedBox(width: 120, child: Text(formatDisplayDate(e.at.toLocal()))),
              SizedBox(width: 160, child: Text(e.kindLabel)),
              SizedBox(width: 110, child: Text(formatRs(e.amountPkr))),
              Expanded(
                child: Text([e.methodLabel, if (e.tid.isNotEmpty) 'TID ${e.tid}'].where((x) => x.isNotEmpty).join(' · ')),
              ),
            ]),
          ),
        const Divider(),
        Text('Total paid: ${formatRs(total)}', style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    );
  }
}
// Authored by: Moazzam Samoo
