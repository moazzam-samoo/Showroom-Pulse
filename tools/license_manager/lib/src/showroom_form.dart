import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:license_admin/showroom_repository.dart';
import 'package:showroom_license/showroom_license.dart';

import 'manager_controller.dart';

/// New or edit showroom. [existing] null means new; [prefillDevices] is used
/// when moving an old PC into a showroom.
Future<Showroom?> showShowroomForm(BuildContext context, ManagerController controller,
        {Showroom? existing, List<String> prefillDevices = const []}) =>
    showDialog<Showroom>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ShowroomForm(
          controller: controller, existing: existing, prefillDevices: prefillDevices),
    );

class ShowroomForm extends StatefulWidget {
  const ShowroomForm(
      {super.key, required this.controller, this.existing, this.prefillDevices = const []});

  final ManagerController controller;
  final Showroom? existing;
  final List<String> prefillDevices;

  @override
  State<ShowroomForm> createState() => _ShowroomFormState();
}

class _ShowroomFormState extends State<ShowroomForm> {
  late final TextEditingController name, owner, phone, city, devices, branches, features,
      notes, amount, note;
  LicensePlan plan = LicensePlan.offline;
  String period = '+12m';
  String? error;
  bool saving = false;

  bool get isNew => widget.existing == null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    name = TextEditingController(text: e?.name ?? '');
    owner = TextEditingController(text: e?.owner ?? '');
    phone = TextEditingController(text: e?.phone ?? '');
    city = TextEditingController(text: e?.city ?? '');
    devices = TextEditingController(
        text: (e?.devices ?? widget.prefillDevices).join('\n'));
    branches = TextEditingController(text: '${e?.branches ?? 1}');
    features = TextEditingController(text: (e?.features ?? const []).join(', '));
    notes = TextEditingController(text: e?.notes ?? '');
    amount = TextEditingController();
    note = TextEditingController();
    plan = e?.plan ?? LicensePlan.offline;
  }

  @override
  void dispose() {
    for (final c in [name, owner, phone, city, devices, branches, features, notes, amount, note]) {
      c.dispose();
    }
    super.dispose();
  }

  ShowroomInput _input() => ShowroomInput(
        name: name.text,
        owner: owner.text,
        phone: phone.text,
        city: city.text,
        notes: notes.text,
        devices: devices.text.split(RegExp(r'[\n,;]')).map((d) => d.trim()).where((d) => d.isNotEmpty).toList(),
        plan: plan,
        branches: int.tryParse(branches.text.trim()) ?? 0,
        features: features.text.split(',').map((f) => f.trim()).where((f) => f.isNotEmpty).toList(),
      );

  Future<void> _save() async {
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final c = widget.controller;
      final result = isNew
          ? await c.create(_input(),
              period: period,
              amount: int.tryParse(amount.text.replaceAll(',', '').trim()) ?? 0,
              note: note.text.trim())
          : await c.update(widget.existing!.id, _input());
      if (mounted) Navigator.of(context).pop(result);
    } catch (e) {
      if (mounted) setState(() => error = e is ArgumentError ? '${e.message}' : '$e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget _field(String key, String label, TextEditingController c,
          {String? hint, int lines = 1, TextInputType? type, List<TextInputFormatter>? fmt}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          key: Key(key),
          controller: c,
          minLines: lines,
          maxLines: lines,
          keyboardType: type,
          inputFormatters: fmt,
          decoration: InputDecoration(
              labelText: label, hintText: hint, border: const OutlineInputBorder()),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final digits = [FilteringTextInputFormatter.digitsOnly];
    return AlertDialog(
      title: Text(isNew ? 'New showroom' : 'Edit ${widget.existing!.name}'),
      content: SizedBox(
        width: 640,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _field('f-name', 'Showroom name *', name),
              Row(children: [
                Expanded(child: _field('f-owner', 'Owner', owner)),
                const SizedBox(width: 12),
                Expanded(child: _field('f-phone', 'Phone (WhatsApp)', phone, hint: '0300-1234567')),
                const SizedBox(width: 12),
                Expanded(child: _field('f-city', 'City', city)),
              ]),
              _field('f-devices', 'PC IDs * (one per line)', devices,
                  hint: 'The client copies it from Settings → License or the blocked screen',
                  lines: 3),
              Row(children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: DropdownButtonFormField<LicensePlan>(
                      key: const Key('f-plan'),
                      initialValue: plan,
                      decoration: const InputDecoration(
                          labelText: 'Plan', border: OutlineInputBorder()),
                      items: const [
                        DropdownMenuItem(value: LicensePlan.offline, child: Text('Offline')),
                        DropdownMenuItem(value: LicensePlan.online, child: Text('Online (sync, branches)')),
                      ],
                      onChanged: (v) => setState(() => plan = v ?? plan),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                    width: 120,
                    child: _field('f-branches', 'Branches', branches,
                        type: TextInputType.number, fmt: digits)),
              ]),
              _field('f-features', 'Extra features (comma separated)', features,
                  hint: 'custom-report, ...'),
              _field('f-notes', 'Notes', notes, lines: 2),
              if (isNew) ...[
                const Divider(),
                Row(children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: DropdownButtonFormField<String>(
                        key: const Key('f-period'),
                        initialValue: period,
                        decoration: const InputDecoration(
                            labelText: 'License period', border: OutlineInputBorder()),
                        items: const [
                          DropdownMenuItem(value: '+15d', child: Text('15 days (trial)')),
                          DropdownMenuItem(value: '+1m', child: Text('1 month')),
                          DropdownMenuItem(value: '+6m', child: Text('6 months')),
                          DropdownMenuItem(value: '+12m', child: Text('1 year')),
                        ],
                        onChanged: (v) => setState(() => period = v ?? period),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                      child: _field('f-amount', 'Payment received (Rs)', amount,
                          type: TextInputType.number, fmt: digits)),
                ]),
                _field('f-note', 'Payment note', note, hint: 'Cash, JazzCash, bank ...'),
              ],
              if (error != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(error!,
                      key: const Key('f-error'),
                      style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: saving ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel')),
        FilledButton(
          key: const Key('f-save'),
          onPressed: saving ? null : _save,
          child: Text(isNew ? 'Create & publish' : 'Save & publish'),
        ),
      ],
    );
  }
}
// Authored by: Moazzam Samoo
