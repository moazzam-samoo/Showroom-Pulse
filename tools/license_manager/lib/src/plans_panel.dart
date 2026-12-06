import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:license_admin/plan_repository.dart';

import 'format.dart';
import 'manager_controller.dart';

String _err(Object e) => e is ArgumentError ? '${e.message}' : '$e';

int? _int(String s) => int.tryParse(s.replaceAll(',', '').trim());

/// The "Plans" tab: Cloud plans and trial settings stored in Firebase
/// (`plans/`, `billing/config`). The Windows app reads them in Go Online.
class PlansPanel extends StatelessWidget {
  const PlansPanel({super.key, required this.controller});
  final ManagerController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(
                      'Cloud plans',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const Spacer(),
                    FilledButton.icon(
                      key: const Key('addPlan'),
                      onPressed: () => showPlanDialog(context, c),
                      icon: const Icon(Icons.add),
                      label: const Text('Add plan'),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'The Windows app shows the active plans in this order. A hidden plan is not offered; '
                  'customers who already paid keep their price.',
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: c.plans.isEmpty
                      ? const Center(
                          child: Text('No plans yet. Add the first one.'),
                        )
                      : ListView(
                          children: [
                            for (var i = 0; i < c.plans.length; i++)
                              _PlanRow(
                                controller: c,
                                plan: c.plans[i],
                                first: i == 0,
                                last: i == c.plans.length - 1,
                              ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
        const VerticalDivider(width: 1),
        SizedBox(
          width: 380,
          child: _BillingCard(
            // Rebuilt with fresh values when the stored settings change.
            key: ValueKey(c.billing),
            controller: c,
          ),
        ),
      ],
    );
  }
}

class _PlanRow extends StatelessWidget {
  const _PlanRow({
    required this.controller,
    required this.plan,
    required this.first,
    required this.last,
  });
  final ManagerController controller;
  final CloudPlan plan;
  final bool first;
  final bool last;

  Future<void> _try(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_err(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final p = plan;
    final muted = p.active ? null : Theme.of(context).disabledColor;
    return Card(
      key: Key('plan-${p.name}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Move up',
                  visualDensity: VisualDensity.compact,
                  onPressed: first || c.busy
                      ? null
                      : () => _try(context, () => c.movePlan(p.id, -1)),
                  icon: const Icon(Icons.keyboard_arrow_up),
                ),
                IconButton(
                  tooltip: 'Move down',
                  visualDensity: VisualDensity.compact,
                  onPressed: last || c.busy
                      ? null
                      : () => _try(context, () => c.movePlan(p.id, 1)),
                  icon: const Icon(Icons.keyboard_arrow_down),
                ),
              ],
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.name,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                      color: muted,
                    ),
                  ),
                  Text(
                    p.active ? 'Offered' : 'Hidden',
                    style: TextStyle(color: muted ?? Colors.green.shade700),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 2,
              child: Text('${p.days} days', style: TextStyle(color: muted)),
            ),
            Expanded(
              flex: 2,
              child: Text(
                '${p.phones} phone${p.phones == 1 ? '' : 's'}',
                style: TextStyle(color: muted),
              ),
            ),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    formatRs(p.pricePkr),
                    style: TextStyle(fontWeight: FontWeight.w600, color: muted),
                  ),
                  Row(
                    children: [
                      const Text('Lifetime: ', style: TextStyle(fontSize: 12)),
                      Text(
                        formatRs(
                          c.billing.priceFor(p.pricePkr, lifetime: true),
                        ),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Tooltip(
              message: p.active ? 'Hide this plan' : 'Offer this plan',
              child: Switch(
                value: p.active,
                onChanged: c.busy
                    ? null
                    : (v) => _try(context, () => c.setPlanActive(p.id, v)),
              ),
            ),
            IconButton(
              tooltip: 'Edit',
              onPressed: c.busy
                  ? null
                  : () => showPlanDialog(context, c, plan: p),
              icon: const Icon(Icons.edit_outlined),
            ),
          ],
        ),
      ),
    );
  }
}

class _BillingCard extends StatefulWidget {
  const _BillingCard({super.key, required this.controller});
  final ManagerController controller;

  @override
  State<_BillingCard> createState() => _BillingCardState();
}

class _BillingCardState extends State<_BillingCard> {
  late final trial = TextEditingController(
    text: '${widget.controller.billing.trialDays}',
  );
  late final delete = TextEditingController(
    text: '${widget.controller.billing.deleteAfterDays}',
  );
  late final discount = TextEditingController(
    text: '${widget.controller.billing.lifetimeDiscountPercent}',
  );
  late final jazzCash = TextEditingController(text: widget.controller.billing.jazzCash);
  late final easyPaisa = TextEditingController(text: widget.controller.billing.easyPaisa);
  late final bankName = TextEditingController(text: widget.controller.billing.bankName);
  late final accountTitle = TextEditingController(text: widget.controller.billing.accountTitle);
  late final accountNumber = TextEditingController(text: widget.controller.billing.accountNumber);
  String? error;

  @override
  void dispose() {
    trial.dispose();
    delete.dispose();
    discount.dispose();
    for (final t in [jazzCash, easyPaisa, bankName, accountTitle, accountNumber]) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => error = null);
    final t = _int(trial.text);
    final d = _int(delete.text);
    final p = _int(discount.text);
    if (t == null || d == null || p == null) {
      setState(() => error = 'Enter whole numbers.');
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.controller.saveBilling(
        BillingConfig(
          trialDays: t,
          deleteAfterDays: d,
          lifetimeDiscountPercent: p,
          currency: widget.controller.billing.currency,
          jazzCash: jazzCash.text,
          easyPaisa: easyPaisa.text,
          bankName: bankName.text,
          accountTitle: accountTitle.text,
          accountNumber: accountNumber.text,
        ),
      );
      messenger.showSnackBar(
        const SnackBar(content: Text('Trial settings saved.')),
      );
    } catch (e) {
      if (mounted) setState(() => error = _err(e));
    }
  }

  Widget _field(
    String key,
    String label,
    TextEditingController c,
    String suffix,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      key: Key(key),
      controller: c,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(
        labelText: label,
        suffixText: suffix,
        border: const OutlineInputBorder(),
      ),
    ),
  );

  Widget _text(String key, String label, TextEditingController c) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      key: Key(key),
      controller: c,
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
    ),
  );

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Trial and discount',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        _field('trialDays', 'Free trial', trial, 'days'),
        _field(
          'deleteAfterDays',
          'Delete the online copy after an unpaid trial',
          delete,
          'days',
        ),
        _field(
          'lifetimeDiscount',
          'Discount for Lifetime customers',
          discount,
          '%',
        ),
        const SizedBox(height: 8),
        Text('Where owners pay', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        const Text(
          "Shown in the app's Pay / Renew. Leave a way empty to hide it.",
          style: TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 12),
        _text('payJazzCash', 'JazzCash number', jazzCash),
        _text('payEasyPaisa', 'EasyPaisa number', easyPaisa),
        _text('payBankName', 'Bank name', bankName),
        _text('payAccountTitle', 'Account title', accountTitle),
        _text('payAccountNumber', 'Account number or IBAN', accountNumber),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        FilledButton(
          key: const Key('saveBilling'),
          onPressed: widget.controller.busy ? null : _save,
          child: const Text('Save'),
        ),
        const SizedBox(height: 16),
        const Text(
          'A new showroom gets the free trial with the online copy and the phone app. '
          'If it does not pay when the trial ends, sync stops, and after the days above the online copy '
          'is deleted. The data on the showroom PC is never deleted.',
          style: TextStyle(fontSize: 12),
        ),
      ],
    ),
  );
}

/// Adds a plan, or edits [plan].
Future<CloudPlan?> showPlanDialog(
  BuildContext context,
  ManagerController controller, {
  CloudPlan? plan,
}) => showDialog<CloudPlan>(
  context: context,
  builder: (_) => _PlanDialog(controller: controller, plan: plan),
);

class _PlanDialog extends StatefulWidget {
  const _PlanDialog({required this.controller, this.plan});
  final ManagerController controller;
  final CloudPlan? plan;

  @override
  State<_PlanDialog> createState() => _PlanDialogState();
}

class _PlanDialogState extends State<_PlanDialog> {
  late final name = TextEditingController(text: widget.plan?.name ?? '');
  late final days = TextEditingController(
    text: widget.plan == null ? '' : '${widget.plan!.days}',
  );
  late final price = TextEditingController(
    text: widget.plan == null ? '' : '${widget.plan!.pricePkr}',
  );
  late final phones = TextEditingController(
    text: '${widget.plan?.phones ?? 1}',
  );
  String? error;
  bool saving = false;

  @override
  void dispose() {
    name.dispose();
    days.dispose();
    price.dispose();
    phones.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final input = PlanInput(
      name: name.text,
      days: _int(days.text) ?? 0,
      pricePkr: _int(price.text) ?? 0,
      phones: _int(phones.text) ?? 0,
    );
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final c = widget.controller;
      final r = widget.plan == null
          ? await c.addPlan(input)
          : await c.updatePlan(widget.plan!.id, input);
      if (mounted) Navigator.of(context).pop(r);
    } catch (e) {
      if (mounted) setState(() => error = _err(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget _field(
    String key,
    String label,
    TextEditingController c, {
    bool number = true,
    String? suffix,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      key: Key(key),
      controller: c,
      autofocus: key == 'plan-name',
      keyboardType: number ? TextInputType.number : TextInputType.text,
      inputFormatters: number
          ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9,]'))]
          : null,
      decoration: InputDecoration(
        labelText: label,
        suffixText: suffix,
        border: const OutlineInputBorder(),
      ),
      onSubmitted: (_) => _save(),
    ),
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.plan == null ? 'Add plan' : 'Edit plan'),
    content: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _field('plan-name', 'Plan name (e.g. Monthly)', name, number: false),
          _field('plan-days', 'Duration', days, suffix: 'days'),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Wrap(
              spacing: 8,
              children: [
                for (final (d, label) in const [
                  (30, '1 month'),
                  (90, '3 months'),
                  (180, '6 months'),
                  (365, '1 year'),
                ])
                  ActionChip(
                    key: Key('days-$d'),
                    label: Text(label),
                    onPressed: () => setState(() => days.text = '$d'),
                  ),
              ],
            ),
          ),
          _field('plan-price', 'Price', price, suffix: 'PKR'),
          _field('plan-phones', 'Owner phones included', phones),
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: saving ? null : () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(
        key: const Key('plan-save'),
        onPressed: saving ? null : _save,
        child: const Text('Save'),
      ),
    ],
  );
}

// Authored by: Moazzam Samoo
