import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:license_admin/showroom_repository.dart';
import 'package:showroom_license/showroom_license.dart';
import 'package:url_launcher/url_launcher.dart';

import 'brand.dart';
import 'config.dart';
import 'format.dart';
import 'manager_controller.dart';
import 'move_dialog.dart';
import 'online_panel.dart';
import 'payments_panel.dart';
import 'plans_panel.dart';
import 'requests_panel.dart';
import 'renew_dialog.dart';
import 'setup_screen.dart';
import 'showroom_form.dart';

class MainScreen extends StatelessWidget {
  const MainScreen({super.key, required this.controller, required this.config});
  final ManagerController controller;
  final ManagerConfig config;

  void _toast(BuildContext context, String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final counts = c.counts;
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            AdminBrandMark(size: 40),
            SizedBox(width: 8),
            Flexible(child: Text(adminAppName, overflow: TextOverflow.ellipsis)),
          ],
        ),
        actions: [
          if (c.busy)
            const Padding(
              padding: EdgeInsets.only(right: 12),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: c.busy ? null : c.refresh,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Settings',
            onPressed: c.busy ? null : () => showSettingsDialog(context, c, config),
            icon: const Icon(Icons.settings_outlined),
          ),
          const SizedBox(width: 8),
          if (c.tab == 0)
            FilledButton.icon(
              key: const Key('newShowroom'),
              onPressed: c.busy ? null : () async {
                final s = await showShowroomForm(context, c);
                if (s != null && context.mounted) {
                  _toast(context, '${s.name} created and published.');
                }
              },
              icon: const Icon(Icons.add),
              label: const Text('New showroom'),
            ),
          const SizedBox(width: 16),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(44),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: SegmentedButton<int>(
                segments: [
                  const ButtonSegment(
                    value: 0,
                    label: Text('Showrooms', key: Key('tab-showrooms')),
                    icon: Icon(Icons.store_outlined),
                  ),
                  const ButtonSegment(
                    value: 1,
                    label: Text('Plans', key: Key('tab-plans')),
                    icon: Icon(Icons.sell_outlined),
                  ),
                  const ButtonSegment(
                    value: 2,
                    label: Text('Online', key: Key('tab-online')),
                    icon: Icon(Icons.cloud_outlined),
                  ),
                  ButtonSegment(
                    value: 3,
                    label: Text(
                      c.openLicenseRequests == 0 ? 'Requests' : 'Requests (${c.openLicenseRequests})',
                      key: const Key('tab-requests'),
                    ),
                    icon: const Icon(Icons.inbox_outlined),
                  ),
                  const ButtonSegment(
                    value: 4,
                    label: Text('Payments', key: Key('tab-payments')),
                    icon: Icon(Icons.payments_outlined),
                  ),
                ],
                selected: {c.tab},
                onSelectionChanged: (v) => c.setTab(v.first),
              ),
            ),
          ),
        ),
      ),
      body: c.tab != 0
          ? Column(
              children: [
                if (c.error != null)
                  MaterialBanner(
                    content: Text(c.error!),
                    actions: [
                      TextButton(
                        onPressed: c.busy ? null : c.refresh,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                Expanded(
                  child: switch (c.tab) {
                    1 => PlansPanel(controller: c),
                    3 => RequestsPanel(controller: c),
                    4 => PaymentsPanel(controller: c),
                    _ => OnlinePanel(controller: c),
                  },
                ),
              ],
            )
          : Column(
              children: [
                if (c.rulesOk == false) _RulesBanner(controller: c),
                if (c.error != null)
                  MaterialBanner(
                    content: Text(c.error!),
                    actions: [
                      TextButton(
                        onPressed: c.busy ? null : c.refresh,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      _Count(
                        'total',
                        'Total',
                        c.showrooms.length,
                        Colors.blueGrey,
                      ),
                      for (final st in [
                        ShowroomStatus.active,
                        ShowroomStatus.expiringSoon,
                        ShowroomStatus.grace,
                        ShowroomStatus.readOnly,
                        ShowroomStatus.disabled,
                      ])
                        _Count(
                          st.name,
                          statusLabel(st),
                          counts[st] ?? 0,
                          statusColor(st),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(width: 480, child: _ListPanel(controller: c)),
                      const VerticalDivider(width: 1),
                      Expanded(
                        child: c.selected == null
                            ? const Center(
                                child: Text(
                                  'Select a showroom, or add a new one.',
                                ),
                              )
                            : _DetailPanel(
                                controller: c,
                                showroom: c.selected!,
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count(this.id, this.label, this.value, this.color);
  final String id;
  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    key: Key('count-$id'),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$value',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(width: 8),
        Text(label),
      ],
    ),
  );
}

class _RulesBanner extends StatelessWidget {
  const _RulesBanner({required this.controller});
  final ManagerController controller;

  @override
  Widget build(BuildContext context) => MaterialBanner(
    backgroundColor: const Color(0xFFFFF4E5),
    leading: const Icon(Icons.warning_amber_rounded, color: Color(0xFFF59E0B)),
    content: const Text(
      'Client apps cannot read their licenses yet, so online renewal does not reach them. '
      'Add the Firestore rule for "licenses" (Firestore → Rules), then Refresh. '
      'Codes sent by WhatsApp still work.',
    ),
    actions: [
      TextButton(
        onPressed: () =>
            Clipboard.setData(const ClipboardData(text: licensesRule)),
        child: const Text('Copy rule'),
      ),
      TextButton(
        onPressed: () => launchUrl(
          Uri.parse(
            'https://console.firebase.google.com/project/${controller.projectId}/firestore/rules',
          ),
        ),
        child: const Text('Open Firebase rules'),
      ),
    ],
  );
}

class _ListPanel extends StatelessWidget {
  const _ListPanel({required this.controller});
  final ManagerController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final rows = c.visible;
    Widget filter(ShowroomFilter f, String label) => ChoiceChip(
      key: Key('filter-${f.name}'),
      label: Text(label),
      selected: c.filter == f,
      onSelected: (_) => c.setFilter(f),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            key: const Key('search'),
            onChanged: c.setSearch,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search name, owner, phone, city or PC ID',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              filter(ShowroomFilter.all, 'All'),
              filter(ShowroomFilter.renewalDue, 'Renewal due'),
              filter(ShowroomFilter.expired, 'Expired'),
              filter(ShowroomFilter.active, 'Active'),
              filter(ShowroomFilter.disabled, 'Disabled'),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ListView(
            children: [
              if (rows.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'No showrooms here.',
                    textAlign: TextAlign.center,
                  ),
                ),
              for (final s in rows)
                ListTile(
                  key: Key('row-${s.id}'),
                  selected: s.id == c.selectedId,
                  leading: CircleAvatar(
                    radius: 6,
                    backgroundColor: statusColor(c.repo.statusOf(s)),
                  ),
                  title: Text(s.name),
                  subtitle: Text(
                    [
                      if (s.owner.isNotEmpty) s.owner,
                      if (s.city.isNotEmpty) s.city,
                      '${s.devices.length} PC${s.devices.length == 1 ? '' : 's'}',
                      s.plan == LicensePlan.online ? 'Online' : 'Offline',
                    ].join(' · '),
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(formatDisplayDate(s.validUntil)),
                      Text(
                        daysText(c.repo, s),
                        style: TextStyle(
                          fontSize: 12,
                          color: statusColor(c.repo.statusOf(s)),
                        ),
                      ),
                    ],
                  ),
                  onTap: () => c.select(s.id),
                ),
              if (c.legacy.isNotEmpty) _LegacyPanel(controller: c),
            ],
          ),
        ),
      ],
    );
  }
}

class _LegacyPanel extends StatelessWidget {
  const _LegacyPanel({required this.controller});
  final ManagerController controller;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.all(12),
    color: const Color(0xFFF1F5F9),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Old PCs (${controller.legacy.length})',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const Text(
            'Activated with the old system (allowed_devices) and not in any showroom yet. '
            'Move each one into a showroom to give it a signed license.',
            style: TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 8),
          for (final d in controller.legacy)
            Row(
              key: Key('legacy-${d.id}'),
              children: [
                Icon(
                  d.active ? Icons.check_circle_outline : Icons.block,
                  size: 16,
                  color: d.active ? Colors.green : Colors.grey,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SelectableText(
                    d.id,
                    style: const TextStyle(fontFamily: 'Consolas'),
                  ),
                ),
                TextButton(
                  key: Key('move-${d.id}'),
                  onPressed: () => showShowroomForm(
                    context,
                    controller,
                    prefillDevices: [d.id],
                  ),
                  child: const Text('Move'),
                ),
              ],
            ),
        ],
      ),
    ),
  );
}

class _DetailPanel extends StatelessWidget {
  const _DetailPanel({required this.controller, required this.showroom});
  final ManagerController controller;
  final Showroom showroom;

  void _toast(BuildContext context, String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _saveLic(BuildContext context) async {
    final safe = showroom.name.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_');
    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Save license file',
      fileName: '${safe}_${showroom.licenseId}.lic',
      type: FileType.custom,
      allowedExtensions: const ['lic'],
    );
    if (path == null) return;
    await File(path).writeAsString(showroom.lastToken);
    if (context.mounted) _toast(context, 'Saved $path');
  }

  Future<void> _disable(BuildContext context) async {
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Disable ${showroom.name}?'),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Its PCs turn read-only at their next online check and show "suspended by '
                'your provider" (data stays viewable and exportable). The end date is kept. '
                'A PC that stays offline keeps its current license until it expires. '
                'Renew later to enable it again.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: note,
                decoration: const InputDecoration(
                  labelText: 'Reason',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('d-confirm'),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Disable'),
          ),
        ],
      ),
    );
    final reason = note.text.trim();
    note.dispose();
    if (ok == true) await controller.disable(showroom.id, note: reason);
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => _DeleteDialog(showroom: showroom),
    );
    if (ok != true) return;
    await controller.delete(showroom.id);
    if (context.mounted) _toast(context, '${showroom.name} deleted.');
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final s = showroom;
    final status = c.repo.statusOf(s);
    Widget info(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(label, style: const TextStyle(color: Colors.black54)),
          ),
          Expanded(child: SelectableText(value.isEmpty ? '-' : value)),
        ],
      ),
    );
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                s.name,
                key: const Key('detail-name'),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            KeyedSubtree(
              key: const Key('detail-status'),
              child: StatusChip(status),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '${formatDisplayDate(s.validUntil)} · ${daysText(c.repo, s)}',
          style: TextStyle(color: statusColor(status)),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              key: const Key('renew'),
              onPressed: () async {
                final r = await showRenewDialog(context, c, s);
                if (r != null && context.mounted) {
                  _toast(
                    context,
                    'License published until ${formatDisplayDate(r.validUntil)}.',
                  );
                }
              },
              icon: const Icon(Icons.autorenew),
              label: const Text('Renew'),
            ),
            OutlinedButton.icon(
              key: const Key('edit'),
              onPressed: () => showShowroomForm(context, c, existing: s),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit'),
            ),
            OutlinedButton.icon(
              key: const Key('moveLicense'),
              onPressed: () async {
                final r = await showMoveDialog(context, c, s);
                if (r != null && context.mounted) {
                  _toast(context, 'License moved to ${r.devices.join(', ')}. The old PC turns read-only at its next online check.');
                }
              },
              icon: const Icon(Icons.swap_horiz),
              label: const Text('Move license'),
            ),
            OutlinedButton.icon(
              key: const Key('copyCode'),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: s.lastToken));
                if (context.mounted) _toast(context, 'License code copied.');
              },
              icon: const Icon(Icons.copy),
              label: const Text('Copy code'),
            ),
            OutlinedButton.icon(
              key: const Key('whatsapp'),
              onPressed: whatsAppUrl(s) == null
                  ? null
                  : () => launchUrl(whatsAppUrl(s)!),
              icon: const Icon(Icons.chat_outlined),
              label: const Text('Send on WhatsApp'),
            ),
            OutlinedButton.icon(
              key: const Key('saveLic'),
              onPressed: () => _saveLic(context),
              icon: const Icon(Icons.save_alt),
              label: const Text('Save .lic file'),
            ),
            TextButton.icon(
              key: const Key('delete'),
              onPressed: () => _delete(context),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Delete'),
            ),
            if (!s.disabled)
              TextButton.icon(
                key: const Key('disable'),
                onPressed: () => _disable(context),
                style: TextButton.styleFrom(foregroundColor: Colors.red),
                icon: const Icon(Icons.block),
                label: const Text('Disable'),
              ),
          ],
        ),
        const SizedBox(height: 24),
        info('Owner', s.owner),
        info('Phone', s.phone),
        info('City', s.city),
        info(
          'Plan',
          '${s.plan == LicensePlan.online ? 'Online' : 'Offline'} · ${s.branches} branch${s.branches == 1 ? '' : 'es'}',
        ),
        info('License type', s.trial
            ? 'Free trial (no grace)'
            : !s.validUntil.isBefore(LicenseData.lifetimeUntil)
                ? 'Lifetime'
                : 'Paid'),
        info('Extra features', s.features.join(', ')),
        info('License ID', s.licenseId),
        info('Valid until', formatDisplayDate(s.validUntil)),
        info('PCs', s.devices.join('\n')),
        info('Notes', s.notes),
        info('Customer since', formatDisplayDate(s.createdAt)),
        info('Moved', () {
          final n = c.repo.movesInLastYear(c.history);
          return n == 0 ? '' : '$n time${n == 1 ? '' : 's'} in the last 12 months';
        }()),
        info('Cloud', [
          for (final x in c.cloudFor(s))
            '${x.planName.isEmpty ? 'Trial' : x.planName} · ${subscriptionLabel(c.subsRepo.stateOf(x))}'
                '${x.paidUntil == null ? '' : ' · paid until ${formatDisplayDate(x.paidUntil!)}'}',
        ].join('\n')),

        const SizedBox(height: 24),
        Text('History', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Table(
          columnWidths: const {
            0: FixedColumnWidth(120),
            1: FixedColumnWidth(110),
            2: FixedColumnWidth(130),
            3: FixedColumnWidth(110),
          },
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: [
            const TableRow(
              children: [
                Text('Date', style: TextStyle(fontWeight: FontWeight.bold)),
                Text('Action', style: TextStyle(fontWeight: FontWeight.bold)),
                Text(
                  'Valid until',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text('Payment', style: TextStyle(fontWeight: FontWeight.bold)),
                Text('Note', style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            for (final h in c.history)
              TableRow(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(formatDisplayDate(h.at.toLocal())),
                  ),
                  Text(actionLabel(h.action)),
                  Text(
                    h.validUntil == null
                        ? '-'
                        : formatDisplayDate(h.validUntil!),
                  ),
                  Text(h.amount == 0 ? '-' : formatRs(h.amount)),
                  Text(h.note.isEmpty ? '-' : h.note),
                ],
              ),
          ],
        ),
        const SizedBox(height: 24),
        Text('Payments', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        ShowroomPayments(entries: c.paymentsFor(s)),
      ],
    );
  }
}

class _DeleteDialog extends StatefulWidget {
  const _DeleteDialog({required this.showroom});
  final Showroom showroom;

  @override
  State<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<_DeleteDialog> {
  final name = TextEditingController();

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  bool get _matches =>
      name.text.trim().toLowerCase() ==
      widget.showroom.name.trim().toLowerCase();

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Delete ${widget.showroom.name}?'),
    content: SizedBox(
      width: 480,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'This removes the showroom, its history and the online licenses of its PCs. '
            'It cannot be undone.\n\n'
            'A PC keeps the license it already has until that expires. To stop a paying '
            'client sooner, use Disable instead.',
          ),
          const SizedBox(height: 12),
          Text('Type "${widget.showroom.name}" to confirm:'),
          const SizedBox(height: 6),
          TextField(
            key: const Key('del-name'),
            controller: name,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        key: const Key('del-confirm'),
        style: FilledButton.styleFrom(backgroundColor: Colors.red),
        onPressed: _matches ? () => Navigator.pop(context, true) : null,
        child: const Text('Delete'),
      ),
    ],
  );
}

// Authored by: Moazzam Samoo
