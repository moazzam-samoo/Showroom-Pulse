import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tahir_showroom/app/core/services/isar_service.dart';
import 'package:tahir_showroom/app/data/models/sales_tax.dart';
import 'package:tahir_showroom/app/features/auth/data/auth_service.dart';
import 'package:tahir_showroom/app/features/sales/domain/sales_tax_service.dart';

Future<String?> confirmTaxPassword(BuildContext context) async {
  final auth = Get.find<AuthService>();
  final user = auth.currentUser.value;
  if (user == null || !user.isActive) return null;
  var password = '';
  String? error;
  var checking = false;
  return showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
            builder: (context, update) {
              Future<void> confirm() async {
                if (checking) return;
                update(() => checking = true);
                final operatorName = await auth.reauthenticate(password);
                if (!context.mounted) return;
                if (operatorName != null &&
                    identical(auth.currentUser.value, user)) {
                  Navigator.pop(context, operatorName);
                } else {
                  update(() {
                    error =
                        'Password verification failed. Check your password or wait if locked out.';
                    checking = false;
                  });
                }
              }

              return AlertDialog(
                title: const Text('Confirm account password'),
                content: TextField(
                    autofocus: true,
                    obscureText: true,
                    onChanged: (value) => password = value,
                    onSubmitted: (_) => confirm(),
                    decoration: InputDecoration(
                        labelText: 'Password', errorText: error)),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: checking ? null : confirm,
                      child: const Text('Confirm')),
                ],
              );
            },
          ));
}

class TaxSettingsSection extends StatefulWidget {
  const TaxSettingsSection({super.key});

  @override
  State<TaxSettingsSection> createState() => _TaxSettingsSectionState();
}

class _TaxSettingsSectionState extends State<TaxSettingsSection> {
  SalesTaxService get service => SalesTaxService(Get.find<IsarService>().isar);
  late Future<TaxConfig> _config = service.config();
  String? _error;
  bool _busy = false;

  Future<void> _change(Future<bool> Function(TaxConfig) change) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final auth = Get.find<AuthService>();
      final user = auth.currentUser.value;
      if (user == null || !user.isActive) return;
      final draft = await service.config();
      if (!mounted ||
          !await change(draft) ||
          !identical(user, auth.currentUser.value)) return;
      await service.save(draft);
      if (mounted) {
        final refreshed = service.config();
        setState(() {
          _config = refreshed;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<TaxConfig>(
        future: _config,
        builder: (context, snapshot) {
          final config = snapshot.data;
          if (config == null) {
            return ListTile(
                title: const Text('Taxes'),
                subtitle: Text(snapshot.hasError
                    ? 'Unable to load tax settings.'
                    : 'Loading…'));
          }
          return Card(
              child: Padding(
            padding: const EdgeInsets.all(12),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Taxes', style: Theme.of(context).textTheme.titleLarge),
              SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Apply Taxes'),
                  subtitle:
                      const Text('Applies the enabled rules to new sales.'),
                  value: config.enabled,
                  onChanged: _busy
                      ? null
                      : (value) => _change((draft) async {
                            SalesTaxService.setEnabled(draft, value);
                            return true;
                          })),
              Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton(
                        onPressed: _busy
                            ? null
                            : () => _change((draft) async {
                                  final rule = await _editRule();
                                  if (rule == null) return false;
                                  draft.rules = [...draft.rules, rule];
                                  return true;
                                }),
                        child: const Text('Add Tax')),
                    TextButton(
                        onPressed: _busy ? null : () => _change(_editSetup),
                        child: const Text('Tax options')),
                  ]),
              if (_error != null)
                Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(_error!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error))),
              for (final rule in config.rules)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(rule.name),
                  subtitle: Text(
                      '${rule.fixed ? SalesTaxService.money(rule.value) : '${rule.value / 100}%'} · ${rule.enabled ? (config.enabled ? 'Enabled' : 'Ready') : 'Disabled'}'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    Switch(
                        value: rule.enabled,
                        onChanged: _busy
                            ? null
                            : (value) => _change((draft) async {
                                  draft.rules
                                      .firstWhere(
                                          (item) => item.key == rule.key)
                                      .enabled = value;
                                  if (!draft.rules
                                      .any((item) => item.enabled)) {
                                    draft.enabled = false;
                                  }
                                  return true;
                                })),
                    IconButton(
                        tooltip: 'Edit tax',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: _busy
                            ? null
                            : () => _change((draft) async {
                                  final updated = await _editRule(rule);
                                  if (updated == null) return false;
                                  draft.rules = [
                                    for (final item in draft.rules)
                                      item.key == rule.key ? updated : item
                                  ];
                                  return true;
                                })),
                    IconButton(
                        tooltip: 'Remove tax',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: _busy
                            ? null
                            : () => _change((draft) async {
                                  final remove = await showDialog<bool>(
                                      context: context,
                                      builder: (context) => AlertDialog(
                                            title: Text('Remove ${rule.name}?'),
                                            content: const Text(
                                                'Saved receipts retain this tax.'),
                                            actions: [
                                              TextButton(
                                                  onPressed: () =>
                                                      Navigator.pop(
                                                          context, false),
                                                  child: const Text('Cancel')),
                                              FilledButton(
                                                  onPressed: () =>
                                                      Navigator.pop(
                                                          context, true),
                                                  child: const Text('Remove'))
                                            ],
                                          ));
                                  if (remove != true) return false;
                                  draft.rules = draft.rules
                                      .where((item) => item.key != rule.key)
                                      .toList();
                                  if (!draft.rules
                                      .any((item) => item.enabled)) {
                                    draft.enabled = false;
                                  }
                                  return true;
                                })),
                  ]),
                ),
            ]),
          ));
        },
      );

  Future<bool> _editSetup(TaxConfig draft) async {
    if (await confirmTaxPassword(context) == null || !mounted) return false;
    var mode = draft.mode ?? TaxPriceMode.addOn;
    var strn = draft.strn;
    String? error;
    final saved = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
            builder: (context, update) => AlertDialog(
                  title: const Text('Tax pricing and registration'),
                  content: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DropdownButtonFormField<TaxPriceMode>(
                            initialValue: mode,
                            decoration:
                                const InputDecoration(labelText: 'Price entry'),
                            items: const [
                              DropdownMenuItem(
                                  value: TaxPriceMode.addOn,
                                  child: Text('Add Tax on Top')),
                              DropdownMenuItem(
                                  value: TaxPriceMode.included,
                                  child: Text('Tax Included')),
                            ],
                            onChanged: (value) => update(() => mode = value!)),
                        const SizedBox(height: 12),
                        Text(mode == TaxPriceMode.addOn
                            ? 'At 18%, a Rs 100,000 price becomes Rs 118,000.'
                            : 'At 18%, a Rs 118,000 price includes Rs 18,000 tax.'),
                        TextFormField(
                            initialValue: strn,
                            onChanged: (value) => strn = value,
                            decoration: InputDecoration(
                                labelText: 'Showroom STRN',
                                helperText:
                                    'Leave blank for demo or non-federal rules.',
                                errorText: error)),
                      ]),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancel')),
                    FilledButton(
                        onPressed: () {
                          final value = strn.trim();
                          if (value.isNotEmpty &&
                              !RegExp(r'^\d{13}$').hasMatch(value)) {
                            update(() {
                              error =
                                  'Enter a 13-digit STRN or leave it blank.';
                            });
                            return;
                          }
                          Navigator.pop(context, true);
                        },
                        child: const Text('Save'))
                  ],
                )));
    if (saved != true) return false;
    draft
      ..mode = mode
      ..strn = strn.trim();
    return true;
  }

  Future<TaxRule?> _editRule([TaxRule? existing]) async {
    final rule = existing == null
        ? (TaxRule()
          ..key = SalesTaxService.newKey()
          ..enabled = true)
        : TaxRule.fromJson(existing.toJson());
    var amount = existing == null ? '' : (rule.value / 100).toStringAsFixed(2);
    String? error;
    return showDialog<TaxRule>(
        context: context,
        builder: (context) => StatefulBuilder(
            builder: (context, update) => AlertDialog(
                  title: Text(existing == null ? 'Add tax' : 'Edit tax'),
                  content: SizedBox(
                      width: 420,
                      child: SingleChildScrollView(
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                        TextFormField(
                            initialValue: rule.name,
                            autofocus: true,
                            decoration:
                                const InputDecoration(labelText: 'Name'),
                            onChanged: (value) => rule.name = value.trim()),
                        TextFormField(
                            initialValue: amount,
                            decoration: InputDecoration(
                                labelText:
                                    rule.fixed ? 'Amount (PKR)' : 'Rate (%)',
                                errorText: error),
                            onChanged: (value) => amount = value),
                        ExpansionTile(
                          title: const Text('More options'),
                          children: [
                            CheckboxListTile(
                                title: const Text('Federal sales tax'),
                                value: rule.federal,
                                onChanged: (value) =>
                                    update(() => rule.federal = value!)),
                            DropdownButtonFormField<bool>(
                                initialValue: rule.fixed,
                                decoration: const InputDecoration(
                                    labelText: 'Calculation'),
                                items: const [
                                  DropdownMenuItem(
                                      value: false, child: Text('Percentage')),
                                  DropdownMenuItem(
                                      value: true, child: Text('Fixed amount')),
                                ],
                                onChanged: (value) =>
                                    update(() => rule.fixed = value!)),
                            if (!rule.fixed)
                              CheckboxListTile(
                                  title: const Text(
                                      'Require verified taxable value'),
                                  value: rule.verified,
                                  onChanged: (value) =>
                                      update(() => rule.verified = value!)),
                            _scope('Bikes', rule.bikes, 'New', 'Used',
                                (value) => rule.bikes = value),
                            _scope('Sale type', rule.sales, 'Cash',
                                'Installment', (value) => rule.sales = value),
                          ],
                        ),
                      ]))),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel')),
                    FilledButton(
                        onPressed: () {
                          final value = SalesTaxService.parsePaisa(amount);
                          if (rule.name.isEmpty ||
                              value == null ||
                              (rule.fixed ? value <= 0 : value > 10000)) {
                            update(() => error =
                                'Enter a name and a valid amount or rate.');
                            return;
                          }
                          rule.value = value;
                          Navigator.pop(context, rule);
                        },
                        child: const Text('Save'))
                  ],
                )));
  }

  Widget _scope(String label, TaxScope initial, String first, String second,
          ValueChanged<TaxScope> change) =>
      DropdownButtonFormField<TaxScope>(
          initialValue: initial,
          decoration: InputDecoration(labelText: label),
          items: [
            const DropdownMenuItem(value: TaxScope.all, child: Text('Both')),
            DropdownMenuItem(value: TaxScope.first, child: Text(first)),
            DropdownMenuItem(value: TaxScope.second, child: Text(second)),
          ],
          onChanged: (value) => change(value!));
}

// Authored by: Moazzam Samoo
