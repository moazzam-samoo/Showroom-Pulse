import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:license_admin/showroom_repository.dart';

import 'close_route.dart';
import 'manager_controller.dart';
import 'period_picker.dart';

Future<Showroom?> showRenewDialog(
        BuildContext context, ManagerController controller, Showroom showroom) =>
    showDialog<Showroom>(
      context: context,
      builder: (_) => RenewDialog(controller: controller, showroom: showroom),
    );

class RenewDialog extends StatefulWidget {
  const RenewDialog({super.key, required this.controller, required this.showroom});
  final ManagerController controller;
  final Showroom showroom;

  @override
  State<RenewDialog> createState() => _RenewDialogState();
}

class _RenewDialogState extends State<RenewDialog> {
  String period = '+12m';
  final amount = TextEditingController();
  final note = TextEditingController();
  String? error;
  bool saving = false;

  @override
  void dispose() {
    amount.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final r = await widget.controller.renew(widget.showroom.id,
          period: period,
          amount: int.tryParse(amount.text.replaceAll(',', '').trim()) ?? 0,
          note: note.text.trim());
      if (mounted) closeOwnRoute(context, r);
    } catch (e) {
      if (mounted) setState(() => error = e is ArgumentError ? '${e.message}' : '$e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.showroom;
    final base = widget.controller.repo.renewalBase(s);
    final fromToday = base != s.validUntil;
    return AlertDialog(
      title: Text('Renew ${s.name}'),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Current end date: ${formatDisplayDate(s.validUntil)}'),
            const SizedBox(height: 12),
            PeriodPicker(
              period: period,
              base: base,
              today: widget.controller.repo.today,
              onChanged: (v) => setState(() => period = v),
              note: fromToday
                  ? '(counted from today: the old license was past its grace period)'
                  : '(counted from the current end date)',
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('r-amount'),
              controller: amount,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                  labelText: 'Payment received (Rs)', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('r-note'),
              controller: note,
              decoration: const InputDecoration(
                  labelText: 'Note', hintText: 'Cash, JazzCash, bank ...', border: OutlineInputBorder()),
            ),
            if (error != null) ...[
              const SizedBox(height: 8),
              Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: saving ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel')),
        FilledButton(
          key: const Key('r-confirm'),
          onPressed: saving ? null : _confirm,
          child: const Text('Renew & publish'),
        ),
      ],
    );
  }
}
// Authored by: Moazzam Samoo
