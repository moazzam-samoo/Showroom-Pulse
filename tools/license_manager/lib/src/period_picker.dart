import 'package:flutter/material.dart';
import 'package:license_admin/license_admin.dart';
import 'package:license_admin/showroom_repository.dart';

/// License length: fixed periods (1 month to 5 years), Lifetime or a chosen end date,
/// with a preview of the end date. [period] uses the `parseUntil` format
/// (`+<n>m`, `+<n>d` or `YYYY-MM-DD`); periods count from [base].
class PeriodPicker extends StatelessWidget {
  const PeriodPicker({
    super.key,
    required this.period,
    required this.base,
    required this.today,
    required this.onChanged,
    this.trial = false,
    this.note,
  });

  final String period;
  final DateTime base;
  final DateTime today;
  final ValueChanged<String> onChanged;

  /// Also offer a 15-day trial (new showrooms).
  final bool trial;

  /// Extra line under the preview, e.g. where the renewal counts from.
  final String? note;

  static const options = [
    ('+1m', '1 month'),
    ('+6m', '6 months'),
    ('+12m', '1 year'),
    ('+24m', '2 years'),
    ('+36m', '3 years'),
    ('+48m', '4 years'),
    ('+60m', '5 years'),
  ];

  bool get _custom => !period.startsWith('+') && period != lifetime;

  /// The Lifetime period (`parseUntil('lifetime')`): offline plan, no end.
  static const lifetime = 'lifetime';

  DateTime get until => parseUntil(period, base);

  Future<void> _pick(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: until.isBefore(today) ? today : until,
      firstDate: today,
      lastDate: DateTime(today.year + 10, today.month, today.day),
    );
    if (picked != null) onChanged(formatIsoDate(picked));
  }

  Widget _chip(String value, String label) => ChoiceChip(
        key: Key('p-${value.startsWith('+') ? value.substring(1) : value}'),
        label: Text(label),
        selected: period == value,
        onSelected: (_) => onChanged(value),
      );

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('License period', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (trial) _chip('+15d', '15 days (trial)'),
            for (final (value, label) in options) _chip(value, label),
            _chip(lifetime, 'Lifetime'),
            ChoiceChip(
              key: const Key('p-custom'),
              avatar: const Icon(Icons.event, size: 18),
              label: Text(_custom ? formatDisplayDate(until) : 'Pick a date'),
              selected: _custom,
              onSelected: (_) => _pick(context),
            ),
          ]),
          const SizedBox(height: 12),
          Container(
            key: const Key('p-preview'),
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '${period == lifetime ? 'Lifetime: offline plan, no end date' : 'Valid until ${formatDisplayDate(until)}'}'
              '${note == null ? '' : '\n$note'}',
            ),
          ),
        ],
      );
}
// Authored by: Moazzam Samoo
