import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:license_admin/plan_repository.dart';

import 'close_route.dart';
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
                    Text('Cloud plans', style: Theme.of(context).textTheme.titleLarge),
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
                  'Categories, lowest first: the Windows app shows the active ones in this order, and a '
                  'category further down is an upgrade. A price of 0 means that period is not sold. A hidden '
                  'plan is not offered; customers who already paid keep their price.',
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: c.plans.isEmpty
                      ? const Center(child: Text('No plans yet. Add the first one.'))
                      : ListView(
                          children: [
                            for (var i = 0; i < c.plans.length; i++)
                              _PlanRow(controller: c, plan: c.plans[i], first: i == 0, last: i == c.plans.length - 1),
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
  const _PlanRow({required this.controller, required this.plan, required this.first, required this.last});
  final ManagerController controller;
  final CloudPlan plan;
  final bool first;
  final bool last;

  Future<void> _try(BuildContext context, Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_err(e))));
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
                  onPressed: first || c.busy ? null : () => _try(context, () => c.movePlan(p.id, -1)),
                  icon: const Icon(Icons.keyboard_arrow_up),
                ),
                IconButton(
                  tooltip: 'Move down',
                  visualDensity: VisualDensity.compact,
                  onPressed: last || c.busy ? null : () => _try(context, () => c.movePlan(p.id, 1)),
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
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: muted),
                  ),
                  Text(p.active ? 'Offered' : 'Hidden', style: TextStyle(color: muted ?? Colors.green.shade700)),
                ],
              ),
            ),
            Expanded(
              flex: 4,
              child: Text(planFeatures(p.terms), style: TextStyle(color: muted)),
            ),
            Expanded(
              flex: 4,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final per in p.periods)
                    Text(
                      '${per.label} ${formatRs(p.priceFor(per))}',
                      style: TextStyle(fontWeight: FontWeight.w600, color: muted),
                    ),
                  Text(
                    'Lifetime: ${p.periods.map((per) => formatRs(c.billing.priceFor(p.priceFor(per), lifetime: true))).join(' / ')}',
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
            Tooltip(
              message: p.active ? 'Hide this plan' : 'Offer this plan',
              child: Switch(
                value: p.active,
                onChanged: c.busy ? null : (v) => _try(context, () => c.setPlanActive(p.id, v)),
              ),
            ),
            IconButton(
              tooltip: 'Edit',
              onPressed: c.busy ? null : () => showPlanDialog(context, c, plan: p),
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
  late final trial = TextEditingController(text: '${widget.controller.billing.trialDays}');
  late final delete = TextEditingController(text: '${widget.controller.billing.deleteAfterDays}');
  late final discount = TextEditingController(text: '${widget.controller.billing.lifetimeDiscountPercent}');
  late final jazzCash = TextEditingController(text: widget.controller.billing.jazzCash);
  late final jazzCashTitle = TextEditingController(text: widget.controller.billing.jazzCashTitle);
  late final easyPaisa = TextEditingController(text: widget.controller.billing.easyPaisa);
  late final easyPaisaTitle = TextEditingController(text: widget.controller.billing.easyPaisaTitle);
  late final bankName = TextEditingController(text: widget.controller.billing.bankName);
  late final accountTitle = TextEditingController(text: widget.controller.billing.accountTitle);
  late final accountNumber = TextEditingController(text: widget.controller.billing.accountNumber);
  late final iban = TextEditingController(text: widget.controller.billing.iban);
  late final lifetimePrice = TextEditingController(text: '${widget.controller.billing.lifetimePricePkr}');
  late final extendMonthly = TextEditingController(text: '${widget.controller.billing.extensionMonthly}');
  late final extendSixMonths = TextEditingController(text: '${widget.controller.billing.extensionSixMonths}');
  late final extendYearly = TextEditingController(text: '${widget.controller.billing.extensionYearly}');
  late final whatsapp = TextEditingController(text: widget.controller.billing.whatsapp);
  String? error;

  @override
  void dispose() {
    trial.dispose();
    delete.dispose();
    discount.dispose();
    for (final t in [
      jazzCash, jazzCashTitle, easyPaisa, easyPaisaTitle, bankName, accountTitle, accountNumber, iban,
      lifetimePrice, extendMonthly, extendSixMonths, extendYearly, whatsapp,
    ]) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => error = null);
    final t = _int(trial.text);
    final d = _int(delete.text);
    final p = _int(discount.text);
    final life = _int(lifetimePrice.text);
    final em = _int(extendMonthly.text);
    final e6 = _int(extendSixMonths.text);
    final ey = _int(extendYearly.text);
    if (t == null || d == null || p == null || life == null || em == null || e6 == null || ey == null) {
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
          jazzCashTitle: jazzCashTitle.text,
          easyPaisa: easyPaisa.text,
          easyPaisaTitle: easyPaisaTitle.text,
          bankName: bankName.text,
          accountTitle: accountTitle.text,
          accountNumber: accountNumber.text,
          iban: iban.text,
          lifetimePricePkr: life,
          extensionMonthly: em,
          extensionSixMonths: e6,
          extensionYearly: ey,
          whatsapp: whatsapp.text,
          autoApproveTrials: widget.controller.billing.autoApproveTrials,
        ),
      );
      messenger.showSnackBar(const SnackBar(content: Text('Trial settings saved.')));
    } catch (e) {
      if (mounted) setState(() => error = _err(e));
    }
  }

  Widget _field(String key, String label, TextEditingController c, String suffix) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      key: Key(key),
      controller: c,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(labelText: label, suffixText: suffix, border: const OutlineInputBorder()),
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

  Widget _group(BuildContext context, String title, List<Widget> fields) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
        ...fields,
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Trial and discount', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        _field('trialDays', 'Free trial', trial, 'days'),
        _field('deleteAfterDays', 'Delete the online copy after an unpaid trial', delete, 'days'),
        _field('lifetimeDiscount', 'Discount for Lifetime customers', discount, '%'),
        const SizedBox(height: 8),
        Text('Windows license', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        const Text(
          'Shown on the website (Plans, Contact) and in the app. 0 = "Ask for the price". '
          'Free trials are approved by hand in Requests.',
          style: TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 12),
        _field('lifetimePrice', 'Lifetime license', lifetimePrice, 'Rs'),
        _field('extendMonthly', 'Extend 1 month', extendMonthly, 'Rs'),
        _field('extendSixMonths', 'Extend 6 months', extendSixMonths, 'Rs'),
        _field('extendYearly', 'Extend 1 year', extendYearly, 'Rs'),
        _text('whatsapp', 'WhatsApp number for customers', whatsapp),
        const SizedBox(height: 8),
        Text('Where owners pay', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        const Text("Shown in the app's Pay / Renew. Leave a way empty to hide it.", style: TextStyle(fontSize: 12)),
        const SizedBox(height: 12),
        _group(context, 'JazzCash', [
          _text('payJazzCash', 'JazzCash number', jazzCash),
          _text('payJazzCashTitle', 'Account title', jazzCashTitle),
        ]),
        _group(context, 'EasyPaisa', [
          _text('payEasyPaisa', 'EasyPaisa number', easyPaisa),
          _text('payEasyPaisaTitle', 'Account title', easyPaisaTitle),
        ]),
        _group(context, 'Bank transfer', [
          _text('payBankName', 'Bank name', bankName),
          _text('payAccountTitle', 'Account title', accountTitle),
          _text('payAccountNumber', 'Account number', accountNumber),
          _text('payIban', 'IBAN', iban),
        ]),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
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
Future<CloudPlan?> showPlanDialog(BuildContext context, ManagerController controller, {CloudPlan? plan}) =>
    showDialog<CloudPlan>(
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
  late final prices = {
    for (final per in BillingPeriod.values)
      per: TextEditingController(
        text: widget.plan == null || widget.plan!.priceFor(per) == 0 ? '' : '${widget.plan!.priceFor(per)}',
      ),
  };
  late final phones = TextEditingController(text: '${widget.plan?.phones ?? 1}');
  late final branches = TextEditingController(text: '${widget.plan?.branches ?? 1}');
  late final staff = TextEditingController(text: '${widget.plan?.staff ?? 2}');
  late bool priority = widget.plan?.prioritySupport ?? false;
  String? error;
  bool saving = false;

  @override
  void dispose() {
    for (final t in [name, phones, branches, staff, ...prices.values]) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final input = PlanInput(
      name: name.text,
      prices: {for (final e in prices.entries) e.key: _int(e.value.text) ?? 0},
      phones: _int(phones.text) ?? 0,
      branches: _int(branches.text) ?? 0,
      staff: _int(staff.text) ?? -1,
      prioritySupport: priority,
    );
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final c = widget.controller;
      final r = widget.plan == null ? await c.addPlan(input) : await c.updatePlan(widget.plan!.id, input);
      if (mounted) closeOwnRoute(context, r);
    } catch (e) {
      if (mounted) setState(() => error = _err(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget _field(String key, String label, TextEditingController c, {bool number = true, String? suffix}) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      key: Key(key),
      controller: c,
      autofocus: key == 'plan-name',
      keyboardType: number ? TextInputType.number : TextInputType.text,
      inputFormatters: number ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9,]'))] : null,
      decoration: InputDecoration(labelText: label, suffixText: suffix, border: const OutlineInputBorder()),
      onSubmitted: (_) => _save(),
    ),
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.plan == null ? 'Add plan' : 'Edit plan'),
    content: SizedBox(
      width: 520,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _field('plan-name', 'Category name (e.g. Basic, Pro, Max)', name, number: false),
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text('Prices (0 or empty: that period is not sold)'),
          ),
          Row(
            children: [
              for (final per in BillingPeriod.values) ...[
                Expanded(child: _field('plan-price-${per.name}', per.label, prices[per]!, suffix: 'PKR')),
                if (per != BillingPeriod.values.last) const SizedBox(width: 8),
              ],
            ],
          ),
          Row(
            children: [
              Expanded(child: _field('plan-phones', 'Owner phones', phones)),
              const SizedBox(width: 8),
              Expanded(child: _field('plan-branches', 'Branches (1 to 3)', branches)),
              const SizedBox(width: 8),
              Expanded(child: _field('plan-staff', 'Staff logins', staff)),
            ],
          ),
          SwitchListTile(
            key: const Key('plan-priority'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Priority support'),
            value: priority,
            onChanged: (v) => setState(() => priority = v),
          ),
          if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: saving ? null : () => Navigator.of(context).pop(), child: const Text('Cancel')),
      FilledButton(key: const Key('plan-save'), onPressed: saving ? null : _save, child: const Text('Save')),
    ],
  );
}

/// "3 phones · 2 branches · 5 staff · normal support".
String planFeatures(PlanTerms t) {
  String n(int v, String one) => '$v $one${v == 1 ? '' : (one == 'branch' ? 'es' : 's')}';
  return '${n(t.phones, 'phone')} · ${n(t.branches, 'branch')} · ${t.staff} staff · '
      '${t.prioritySupport ? 'priority' : 'normal'} support';
}

// Authored by: Moazzam Samoo
