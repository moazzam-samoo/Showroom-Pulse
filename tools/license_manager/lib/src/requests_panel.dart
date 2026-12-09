import 'dart:math';

import 'package:flutter/material.dart';
import 'package:license_admin/showroom_repository.dart'
    show Showroom, formatDisplayDate, trialFollowUpUrl;
import 'package:license_admin/license_request_repository.dart';
import 'package:url_launcher/url_launcher.dart';

import 'format.dart';
import 'manager_controller.dart';

/// LM01 · Requests: trial, extension and Lifetime requests sent from the
/// website (`license_requests`). Approve issues or renews the signed license;
/// the app on that PC opens by itself at its next check.
class RequestsPanel extends StatefulWidget {
  const RequestsPanel({super.key, required this.controller});
  final ManagerController controller;

  @override
  State<RequestsPanel> createState() => _RequestsPanelState();
}

class _RequestsPanelState extends State<RequestsPanel> {
  /// 0: to decide, 1: done, 2: follow up (trials ending in 3 days).
  int view = 0;

  ManagerController get c => widget.controller;

  @override
  Widget build(BuildContext context) {
    final open = c.licenseRequests.where((r) => r.isOpen).toList();
    final done = c.licenseRequests.where((r) => !r.isOpen).toList();
    final follow = c.followUps;
    final rows = view == 1 ? done : open;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Requests from the website',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            SegmentedButton<int>(
              segments: [
                ButtonSegment(value: 0, label: Text('To decide (${open.length})', key: const Key('requests-open'))),
                ButtonSegment(value: 1, label: Text('Done (${done.length})', key: const Key('requests-done'))),
                ButtonSegment(
                    value: 2, label: Text('Follow up (${follow.length})', key: const Key('requests-followup'))),
              ],
              selected: {view},
              onSelectionChanged: (v) => setState(() => view = v.first),
            ),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'A free trial is 15 days and gets no grace: the app turns read-only the day after. '
          'For an extension or Lifetime, check the TID in your account before you approve. '
          'The app on that PC opens by itself within a minute of Approve.',
          style: TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 12),
        if (view == 2) ...[
          if (follow.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('No free trial ends in the next 3 days.', key: Key('followup-empty')),
              ),
            ),
          for (final s in follow) _FollowUpRow(key: Key('followup-${s.id}'), controller: c, showroom: s),
        ] else ...[
          if (rows.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(view == 1 ? 'No decided requests yet.' : 'No requests to decide.'),
              ),
            ),
          for (final r in rows) _RequestRow(key: Key('lic-request-${r.id}'), controller: c, request: r),
        ],
      ],
    );
  }
}

/// A free trial ending soon: WhatsApp the owner, or open the showroom.
class _FollowUpRow extends StatelessWidget {
  const _FollowUpRow({super.key, required this.controller, required this.showroom});
  final ManagerController controller;
  final Showroom showroom;

  @override
  Widget build(BuildContext context) {
    final s = showroom;
    final days = controller.repo.daysLeft(s);
    final url = trialFollowUpUrl(s, days);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(
                    'Trial ends ${formatDisplayDate(s.validUntil)} · '
                    '${days == 0 ? 'last day today' : '$days day${days == 1 ? '' : 's'} left'}'
                    '${s.phone.isEmpty ? '' : ' · ${s.phone}'}',
                    style: const TextStyle(color: Color(0xFFF59E0B)),
                  ),
                  Text(s.devices.join(', '), style: const TextStyle(fontSize: 12, color: Colors.black54)),
                ],
              ),
            ),
            OutlinedButton.icon(
              key: Key('followup-open-${s.id}'),
              onPressed: () async {
                controller.setTab(0);
                await controller.select(s.id);
              },
              icon: const Icon(Icons.store_outlined),
              label: const Text('Open showroom'),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              key: Key('followup-whatsapp-${s.id}'),
              onPressed: url == null ? null : () => launchUrl(url),
              icon: const Icon(Icons.chat_outlined),
              label: const Text('WhatsApp follow-up'),
            ),
          ],
        ),
      ),
    );
  }
}

String kindLabel(LicenseRequestKind k) => switch (k) {
      LicenseRequestKind.trial => 'Free trial',
      LicenseRequestKind.extend => 'Extension',
      LicenseRequestKind.lifetime => 'Lifetime',
    };

class _RequestRow extends StatelessWidget {
  const _RequestRow({super.key, required this.controller, required this.request});
  final ManagerController controller;
  final LicenseRequest request;

  Uri _whatsApp() {
    final r = request;
    final text = 'Assalam o Alaikum ${r.name}, this is Showroom Pulse about your ${kindLabel(r.kind).toLowerCase()} '
        'request for ${r.showroom.isEmpty ? 'your showroom' : r.showroom} (PC ID ${r.pcId}).';
    return Uri.parse('https://wa.me/${r.phoneE164}?text=${Uri.encodeComponent(text)}');
  }

  Future<void> _approve(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final s = await showDialog<Object>(
      context: context,
      builder: (_) => ApproveRequestDialog(controller: controller, request: request),
    );
    if (s == null) return;
    messenger.showSnackBar(SnackBar(content: Text('$s')));
  }

  Future<void> _reject(BuildContext context) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _ReasonDialog(showroom: request.showroom.isEmpty ? request.name : request.showroom),
    );
    if (reason == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await controller.rejectLicenseRequest(request, reason);
      messenger.showSnackBar(SnackBar(content: Text('Rejected. Tell ${request.name} on WhatsApp: $reason')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e is ArgumentError ? '${e.message}' : '$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = request;
    final holder = controller.showroomForPc(r.pcId);
    final statusText = switch (r.status) {
      'approving' => 'Approval not finished: press Approve again to finish it',
      'approved' => 'Approved',
      'rejected' => 'Rejected: ${r.reason}',
      'closed' => 'Closed on the website admin',
      'open' => 'Opened on the website admin',
      _ => 'New',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(r.showroom.isEmpty ? r.name : r.showroom,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                      Chip(label: Text(kindLabel(r.kind)), visualDensity: VisualDensity.compact),
                      if (!r.fromApp)
                        const Chip(
                          key: Key('typedPc'),
                          label: Text('PC ID typed by hand: confirm it on WhatsApp'),
                          backgroundColor: Color(0xFFFFF7ED),
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                  SelectableText('${r.name} · ${r.whatsApp}${r.city.isEmpty ? '' : ' · ${r.city}'}',
                      style: const TextStyle(fontSize: 13)),
                  SelectableText('PC ID ${r.pcId}', style: const TextStyle(fontSize: 12, fontFamily: 'Consolas')),
                  Text(
                    'Sent ${formatDisplayDate(r.createdAt.toLocal())}'
                    '${r.pricePkr > 0 ? ' · price shown ${formatRs(r.pricePkr)}' : ''}'
                    '${holder == null ? ' · new PC' : ' · this PC: ${holder.name}, ${daysText(controller.repo, holder)}'}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  Text(statusText,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: r.status == 'approving' ? const Color(0xFFB45309) : null)),
                ],
              ),
            ),
            TextButton.icon(
              key: const Key('requestWhatsApp'),
              onPressed: () => launchUrl(_whatsApp()),
              icon: const Icon(Icons.chat_outlined),
              label: const Text('WhatsApp'),
            ),
            if (r.status == 'pending' || r.status == 'open')
              TextButton(
                key: const Key('rejectLicenseRequest'),
                onPressed: controller.busy ? null : () => _reject(context),
                child: const Text('Reject'),
              ),
            if (r.isOpen) ...[
              const SizedBox(width: 8),
              FilledButton(
                key: const Key('approveLicenseRequest'),
                onPressed: controller.busy ? null : () => _approve(context),
                child: Text(r.kind == LicenseRequestKind.trial ? 'Approve trial' : 'Payment OK, approve'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Approve dialog: a trial needs only a look at the PC ID; a payment needs
/// the period, the amount, the way it was paid and the TID.
class ApproveRequestDialog extends StatefulWidget {
  const ApproveRequestDialog({super.key, required this.controller, required this.request});
  final ManagerController controller;
  final LicenseRequest request;

  @override
  State<ApproveRequestDialog> createState() => _ApproveRequestDialogState();
}

class _ApproveRequestDialogState extends State<ApproveRequestDialog> {
  static final _random = Random.secure();

  /// One per dialog (or the one an unfinished approval already has).
  late final String approvalId = widget.request.approvalId ??
      'ap-${DateTime.now().microsecondsSinceEpoch}-${_random.nextInt(1 << 32).toRadixString(36)}';
  late String period = widget.request.kind == LicenseRequestKind.lifetime ? 'lifetime' : '+1m';
  String method = 'jazzcash';
  final amount = TextEditingController();
  final tid = TextEditingController();
  final note = TextEditingController();
  String? error;
  bool saving = false;

  bool get paid => widget.request.kind != LicenseRequestKind.trial;

  int _priceOf(String p) {
    final b = widget.controller.billing;
    return switch (p) {
      'lifetime' => b.lifetimePricePkr,
      '+1m' => b.extensionMonthly,
      '+6m' => b.extensionSixMonths,
      '+12m' => b.extensionYearly,
      _ => 0,
    };
  }

  @override
  void initState() {
    super.initState();
    final shown = widget.request.pricePkr > 0 ? widget.request.pricePkr : _priceOf(period);
    if (shown > 0) amount.text = '$shown';
  }

  @override
  void dispose() {
    amount.dispose();
    tid.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final s = await widget.controller.approveLicenseRequest(
        widget.request,
        approvalId: approvalId,
        period: paid ? period : null,
        amountPkr: paid ? int.tryParse(amount.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0 : 0,
        method: paid ? method : '',
        tid: paid ? tid.text : '',
        note: note.text,
      );
      if (!mounted) return;
      Navigator.pop(
        context,
        '${s.name}: ${s.trial ? 'free trial' : 'license'} until ${formatDisplayDate(s.validUntil)}. '
        'The app on that PC opens by itself within a minute.',
      );
    } catch (e) {
      setState(() => error = e is ArgumentError ? '${e.message}' : '$e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    return AlertDialog(
      title: Text('Approve ${kindLabel(r.kind).toLowerCase()} for ${r.showroom.isEmpty ? r.name : r.showroom}?'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SelectableText('PC ID ${r.pcId}', style: const TextStyle(fontFamily: 'Consolas')),
              Text(
                r.fromApp ? 'The PC ID came from the app\'s link.' : 'The PC ID was typed by hand. Confirm it on WhatsApp first.',
                style: TextStyle(fontSize: 12, color: r.fromApp ? null : const Color(0xFFB45309)),
              ),
              const SizedBox(height: 12),
              if (!paid)
                const Text('Issues a 15-day free trial license. No grace: read-only the day after it ends.')
              else ...[
                if (r.kind == LicenseRequestKind.extend)
                  DropdownButtonFormField<String>(
                    key: const Key('approvePeriod'),
                    initialValue: period,
                    decoration: const InputDecoration(labelText: 'Period paid for', border: OutlineInputBorder()),
                    items: [
                      for (final p in const [('+1m', '1 month'), ('+6m', '6 months'), ('+12m', '1 year')])
                        DropdownMenuItem(
                          value: p.$1,
                          child: Text('${p.$2}${_priceOf(p.$1) > 0 ? ' · ${formatRs(_priceOf(p.$1))}' : ''}'),
                        ),
                    ],
                    onChanged: (v) => setState(() {
                      period = v!;
                      if (_priceOf(period) > 0) amount.text = '${_priceOf(period)}';
                    }),
                  )
                else
                  const Text('Lifetime license (no end date).'),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('approveAmount'),
                  controller: amount,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Amount received (Rs)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: const Key('approveMethod'),
                  initialValue: method,
                  decoration: const InputDecoration(labelText: 'Paid by', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: 'jazzcash', child: Text('JazzCash')),
                    DropdownMenuItem(value: 'easypaisa', child: Text('EasyPaisa')),
                    DropdownMenuItem(value: 'bank', child: Text('Bank transfer')),
                    DropdownMenuItem(value: 'cash', child: Text('Cash')),
                  ],
                  onChanged: (v) => setState(() => method = v!),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('approveTid'),
                  controller: tid,
                  decoration: const InputDecoration(
                    labelText: 'TID / receipt number',
                    helperText: 'A TID can pay for one request only.',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                key: const Key('approveNote'),
                controller: note,
                decoration: const InputDecoration(labelText: 'Note (optional)', border: OutlineInputBorder()),
              ),
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(error!, key: const Key('approveError'), style: const TextStyle(color: Color(0xFFB91C1C))),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          key: const Key('confirmApprove'),
          onPressed: saving ? null : _save,
          child: Text(saving ? 'Approving…' : 'Approve'),
        ),
      ],
    );
  }
}

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({required this.showroom});
  final String showroom;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final reason = TextEditingController();

  @override
  void dispose() {
    reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Reject ${widget.showroom}?'),
        content: SizedBox(
          width: 420,
          child: TextField(
            key: const Key('licenseRejectReason'),
            controller: reason,
            autofocus: true,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Reason (tell the customer on WhatsApp)',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            key: const Key('confirmLicenseReject'),
            onPressed: reason.text.trim().isEmpty ? null : () => Navigator.pop(context, reason.text.trim()),
            child: const Text('Reject'),
          ),
        ],
      );
}

// Authored by: Moazzam Samoo
