import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:license_admin/payment_proof_repository.dart';
import 'package:license_admin/plan_repository.dart';
import 'package:license_admin/showroom_repository.dart' show formatDisplayDate;
import 'package:license_admin/subscription_repository.dart';
import 'package:license_admin/trial_request_repository.dart';

import 'close_route.dart';
import 'format.dart';
import 'manager_controller.dart';

String _err(Object e) => e is ArgumentError ? '${e.message}' : '$e';

String subscriptionLabel(SubscriptionState s) => switch (s) {
  SubscriptionState.trial => 'Trial',
  SubscriptionState.trialEnding => 'Trial ending',
  SubscriptionState.unpaid => 'Unpaid',
  SubscriptionState.deleteDue => 'Due for delete',
  SubscriptionState.active => 'Paid',
  SubscriptionState.grace => 'Grace (renew)',
  SubscriptionState.expired => 'Expired',
  SubscriptionState.deleted => 'Deleted',
};

Color subscriptionColor(SubscriptionState s) => switch (s) {
  SubscriptionState.trial => const Color(0xFF0078D4),
  SubscriptionState.trialEnding => const Color(0xFFF59E0B),
  SubscriptionState.unpaid => const Color(0xFFEF4444),
  SubscriptionState.deleteDue => const Color(0xFFB91C1C),
  SubscriptionState.active => const Color(0xFF16A34A),
  SubscriptionState.grace => const Color(0xFFF59E0B),
  SubscriptionState.expired => const Color(0xFFB45309),
  SubscriptionState.deleted => const Color(0xFF64748B),
};

/// The "Online" tab: showrooms on the Cloud, their trial and payment, and
/// the delete of an unpaid trial's online copy (plan §4.6).
class OnlinePanel extends StatelessWidget {
  const OnlinePanel({super.key, required this.controller});
  final ManagerController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('Online showrooms', style: Theme.of(context).textTheme.titleLarge),
              const Spacer(),
              FilledButton.icon(
                key: const Key('startTrial'),
                onPressed: c.busy ? null : () => _showTrialDialog(context, c),
                icon: const Icon(Icons.add),
                label: const Text('Start trial'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Unpaid trial copies can be removed after the payment window. Check pending receipts before deleting a workspace.',
          ),
          if (c.trialRequests.isNotEmpty) ...[const SizedBox(height: 12), _RequestsCard(controller: c)],
          if (c.payments.isNotEmpty) ...[const SizedBox(height: 12), _PaymentsCard(controller: c)],
          if (c.autoDeleted.isNotEmpty) ...[
            const SizedBox(height: 12),
            MaterialBanner(
              backgroundColor: const Color(0xFFFEF3C7),
              leading: const Icon(Icons.delete_sweep_outlined, color: Color(0xFFB45309)),
              content: Text(
                'Deleted automatically: '
                '${c.autoDeleted.map((d) => '${d.showroom} (${d.documents} documents)').join(', ')}',
              ),
              actions: [TextButton(onPressed: c.clearAutoDeleted, child: const Text('OK'))],
            ),
          ],
          const SizedBox(height: 12),
          if (c.deletedCount > 0)
            Align(
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Checkbox(
                    key: const Key('showDeleted'),
                    value: c.showDeleted,
                    onChanged: (v) => c.setShowDeleted(v ?? false),
                  ),
                  Text('Show deleted (${c.deletedCount})'),
                ],
              ),
            ),
          Expanded(
            child: c.visibleSubscriptions.isEmpty
                ? const Center(child: Text('No online showrooms yet.'))
                : ListView(
                    children: [for (final s in c.visibleSubscriptions) _SubscriptionRow(controller: c, s: s)],
                  ),
          ),
        ],
      ),
    );
  }
}

/// Trials asked for from Windows apps (option A): Approve or Reject.
class _RequestsCard extends StatelessWidget {
  const _RequestsCard({required this.controller});
  final ManagerController controller;

  Future<void> _approve(BuildContext context, TrialRequest r) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final s = await controller.approveRequest(r.id);
      final days = s.trialEndsAt.difference(s.trialStartedOn).inDays;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            s.paidUntil != null
                ? '${r.showroom} approved: ${s.planName} paid until ${formatDisplayDate(s.paidUntil!)}.'
                : '${r.showroom} approved: $days-day trial started.',
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(_err(e))));
    }
  }

  Future<void> _reject(BuildContext context, TrialRequest r) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _RejectDialog(showroom: r.showroom),
    );
    if (reason == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await controller.rejectRequest(r.id, reason);
      messenger.showSnackBar(SnackBar(content: Text('${r.showroom} rejected.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(_err(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Card(
      color: const Color(0xFFEFF6FF),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Trial requests (${c.trialRequests.length})',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
            ),
            const SizedBox(height: 4),
            const Text(
              'Approve starts the free trial and connects the owner\'s login. '
              'A request paid first: check the TID in your account; Payment OK starts the paid plan. '
              'Lifetime customers are found from their offline license.',
              style: TextStyle(fontSize: 12),
            ),
            for (final r in c.trialRequests)
              Padding(
                key: Key('request-${r.showroom}'),
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r.showroom, style: const TextStyle(fontWeight: FontWeight.w600)),
                          SelectableText(
                            '${r.owner} · ${r.phone} · ${r.email} · ${r.pcId}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          Text(
                            'Asked ${formatDisplayDate(r.createdAt.toLocal())}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          if (r.paid)
                            SelectableText(
                              'Paid first: ${r.planName}${r.period == null ? '' : ' ${r.period!.label}'} · ${formatRs(r.amountPkr)} · '
                              '${r.payment.methodLabel} · TID ${r.tid}',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                        ],
                      ),
                    ),
                    if (r.paid)
                      TextButton.icon(
                        key: const Key('viewRequestReceipt'),
                        onPressed: () => showDialog<void>(
                          context: context,
                          builder: (_) => _ReceiptDialog(proof: r.payment),
                        ),
                        icon: const Icon(Icons.receipt_long_outlined),
                        label: const Text('View receipt'),
                      ),
                    TextButton(
                      key: const Key('rejectRequest'),
                      onPressed: c.busy ? null : () => _reject(context, r),
                      child: const Text('Reject'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const Key('approveRequest'),
                      onPressed: c.busy ? null : () => _approve(context, r),
                      child: Text(r.paid ? 'Payment OK, approve' : 'Approve'),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Payment proofs from the app's Pay / Renew: View receipt, Mark paid, Reject.
class _PaymentsCard extends StatelessWidget {
  const _PaymentsCard({required this.controller});
  final ManagerController controller;

  Future<void> _accept(BuildContext context, PaymentProof p) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final s = await controller.acceptPayment(p.workspace);
      messenger.showSnackBar(
        SnackBar(content: Text('${p.showroom} paid: ${s.planName} until ${formatDisplayDate(s.paidUntil!)}.')),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(_err(e))));
    }
  }

  Future<void> _reject(BuildContext context, PaymentProof p) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _RejectDialog(showroom: '${p.showroom}\'s payment'),
    );
    if (reason == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await controller.rejectPayment(p.workspace, reason);
      messenger.showSnackBar(SnackBar(content: Text('${p.showroom}: payment rejected.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(_err(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Card(
      color: const Color(0xFFECFDF5),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Payments to check (${c.payments.length})',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
            ),
            const SizedBox(height: 4),
            const Text(
              'Check the transaction ID in your JazzCash, EasyPaisa or bank account first. '
              'Mark paid gives the plan the owner chose; a waiting payment is never deleted.',
              style: TextStyle(fontSize: 12),
            ),
            for (final p in c.payments)
              Padding(
                key: Key('payment-${p.showroom}'),
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.showroom.isEmpty ? p.workspace : p.showroom,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          SelectableText(
                            [
                              p.planName,
                              if (p.termsText.isNotEmpty) p.termsText,
                              formatRs(p.amountPkr),
                              p.methodLabel,
                              'TID ${p.tid}',
                            ].join(' · '),
                            style: const TextStyle(fontSize: 12),
                          ),
                          if (p.sentAt != null)
                            Text(
                              'Sent ${formatDisplayDate(p.sentAt!.toLocal())}',
                              style: const TextStyle(fontSize: 12),
                            ),
                        ],
                      ),
                    ),
                    TextButton.icon(
                      key: const Key('viewReceipt'),
                      onPressed: () => showDialog<void>(
                        context: context,
                        builder: (_) => _ReceiptDialog(proof: p),
                      ),
                      icon: const Icon(Icons.receipt_long_outlined),
                      label: const Text('View receipt'),
                    ),
                    TextButton(
                      key: const Key('rejectPayment'),
                      onPressed: c.busy ? null : () => _reject(context, p),
                      child: const Text('Reject'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const Key('acceptPayment'),
                      onPressed: c.busy ? null : () => _accept(context, p),
                      child: const Text('Mark paid'),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The receipt the owner attached, with what was typed.
class _ReceiptDialog extends StatelessWidget {
  const _ReceiptDialog({required this.proof});
  final PaymentProof proof;

  @override
  Widget build(BuildContext context) {
    final p = proof;
    final bytes = p.imageBytes;
    return AlertDialog(
      title: Text('Receipt: ${p.showroom.isEmpty ? p.workspace : p.showroom}'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              SelectableText(
                'Plan: ${p.planName}\n'
                'Amount: ${formatRs(p.amountPkr)}\n'
                'Paid by: ${p.methodLabel}\n'
                'Transaction ID: ${p.tid}'
                '${p.sentAt == null ? '' : '\nSent: ${formatDisplayDate(p.sentAt!.toLocal())}'}',
              ),
              const SizedBox(height: 12),
              if (bytes == null)
                const Text('No picture was attached.')
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 560),
                  child: Image.memory(
                    Uint8List.fromList(bytes),
                    key: const Key('receiptImage'),
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Text('The picture could not be shown.'),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
    );
  }
}

class _RejectDialog extends StatefulWidget {
  const _RejectDialog({required this.showroom});
  final String showroom;

  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> {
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
        key: const Key('rejectReason'),
        controller: reason,
        autofocus: true,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(
          labelText: 'Reason (the owner sees it in the app)',
          border: OutlineInputBorder(),
        ),
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(
        key: const Key('confirmReject'),
        onPressed: reason.text.trim().isEmpty ? null : () => Navigator.pop(context, reason.text.trim()),
        child: const Text('Reject'),
      ),
    ],
  );
}

class _SubscriptionRow extends StatelessWidget {
  const _SubscriptionRow({required this.controller, required this.s});
  final ManagerController controller;
  final Subscription s;

  Future<void> _try(BuildContext context, Future<Object?> Function() action, [String? done]) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      if (done != null) messenger.showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(_err(e))));
    }
  }

  Future<void> _deleteNow(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete the online copy of ${s.showroom}?'),
        content: const Text(
          'Its online data and the phone view go now. The showroom PC keeps all its data, '
          'and everything is uploaded again if it pays later.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            key: const Key('confirmDelete'),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB91C1C)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await _try(context, () => controller.deleteNow(s.id), 'Online copy of ${s.showroom} deleted.');
    }
  }

  Future<void> _remove(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _RemoveDialog(showroom: s.showroom),
    );
    if (ok == true && context.mounted) {
      await _try(context, () => controller.removeEntry(s.id), '${s.showroom} removed.');
    }
  }

  Future<void> _deleteOnRequest(BuildContext context) async {
    var reference = '';
    var name = '';
    final confirmed = await showDialog<bool>(context: context, builder: (dialog) => StatefulBuilder(
      builder: (_, setState) => AlertDialog(
        title: const Text('Delete on owner’s request'),
        content: SizedBox(width: 440, child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('This removes the online account and its cloud copy. The PC keeps its data. Type ${s.showroom} to confirm.'),
          if (s.paymentPending || controller.payments.any((proof) => proof.workspace == s.id))
            const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('A payment proof is waiting and will be removed with the online copy.'),
          ),
          TextField(key: const Key('deleteRequestRef'), decoration: const InputDecoration(labelText: 'Owner request reference'),
            onChanged: (text) => setState(() => reference = text),),
          TextField(key: const Key('deleteRequestName'), decoration: const InputDecoration(labelText: 'Exact showroom name'),
            onChanged: (text) => setState(() => name = text),),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancel')),
          FilledButton(key: const Key('confirmOwnerDeletion'),
            onPressed: reference.trim().isNotEmpty && name == s.showroom ? () => Navigator.pop(dialog, true) : null,
            child: const Text('Delete online account')),
        ],
      ),
    ));
    if (confirmed == true && context.mounted) {
      await _try(context, () => controller.deleteOnRequest(s.id, reference, name), '${s.showroom} online account deleted.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final st = c.subsRepo.stateOf(s);
    final canDelete = !s.paymentPending && (st == SubscriptionState.unpaid || st == SubscriptionState.deleteDue);
    final canMarkReceipt = st != SubscriptionState.deleted && st != SubscriptionState.active;
    return Card(
      key: Key('sub-${s.showroom}'),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final identity = _identity(context);
                final plan = _cloudPlan(context, st);
                if (constraints.maxWidth < 660) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [identity, const SizedBox(height: 12), plan],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: identity),
                    const SizedBox(width: 20),
                    Expanded(child: plan),
                  ],
                );
              },
            ),
            const Divider(height: 20),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 4,
              children: [
                TextButton.icon(
                  onPressed: () => _showDetails(context),
                  icon: const Icon(Icons.info_outline),
                  label: const Text('Details'),
                ),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    if (s.requestedDeletionPending)
                      OutlinedButton(
                        key: const Key('resumeOwnerDeletion'),
                        onPressed: c.busy ? null : () => _try(context, () => c.resumeRequestedDelete(s.id), 'Online account deleted.'),
                        child: const Text('Deletion in progress — Resume'),
                      )
                    else if (s.deletedAt == null && !s.deleting)
                      TextButton(
                        key: const Key('deleteOnOwnerRequest'),
                        onPressed: c.busy ? null : () => _deleteOnRequest(context),
                        child: const Text('Delete on owner’s request'),
                      ),
                    if (canMarkReceipt)
                      Tooltip(
                        message: 'A payment receipt came and waits for checking: never deleted meanwhile',
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Checkbox(
                              key: const Key('receipt'),
                              value: s.paymentPending,
                              onChanged: c.busy ? null : (v) => _try(context, () => c.setPaymentPending(s.id, v ?? false)),
                            ),
                            const Text('Receipt received'),
                          ],
                        ),
                      ),
                    OutlinedButton.icon(
                      key: const Key('markPaid'),
                      onPressed: c.busy || s.deleting || s.deletedAt != null
                          ? null
                          : () => _showPaidDialog(context, c, s),
                      icon: const Icon(Icons.payments_outlined),
                      label: const Text('Mark paid'),
                    ),
                    TextButton(
                      key: const Key('deleteNow'),
                      style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                      onPressed: canDelete && !c.busy ? () => _deleteNow(context) : null,
                      child: const Text('Delete now'),
                    ),
                    IconButton(
                      key: const Key('removeEntry'),
                      tooltip: 'Remove from the list for good',
                      onPressed: c.busy || s.requestedDeletionRef != null ? null : () => _remove(context),
                      icon: const Icon(Icons.delete_forever_outlined),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _identity(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        CircleAvatar(
          radius: 22,
          backgroundColor: theme.colorScheme.primaryContainer,
          foregroundColor: theme.colorScheme.onPrimaryContainer,
          child: const Icon(Icons.storefront_outlined),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  Text(s.showroom, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  if (s.lifetime)
                    const Tooltip(
                      message: 'Windows Lifetime license',
                      child: Chip(label: Text('Lifetime'), visualDensity: VisualDensity.compact),
                    ),
                ],
              ),
              if (s.email.isNotEmpty)
                SelectableText(s.email, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }

  Widget _cloudPlan(BuildContext context, SubscriptionState state) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final color = subscriptionColor(state);
    final paid = s.paidUntil != null;
    final deleted = state == SubscriptionState.deleted;
    final planName = s.planName.trim();
    final period = paid ? BillingPeriod.parse(s.period)?.label : null;
    final title = paid
        ? (planName.isEmpty ? 'Cloud subscription' : planName)
        : (deleted ? 'No active plan' : 'Free trial');
    final heading = state == SubscriptionState.expired || (deleted && paid) ? 'Last Cloud plan' : 'Current Cloud plan';
    return Container(
      key: const Key('onlineCloudPlan'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 4,
            children: [
              Icon(Icons.cloud_outlined, size: 16, color: colors.primary),
              Text(heading, style: theme.textTheme.labelMedium?.copyWith(color: colors.onSurfaceVariant)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(subscriptionLabel(state), style: theme.textTheme.labelSmall),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 9,
            runSpacing: 4,
            children: [
              Text(title, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              if (period != null && title.toLowerCase() != period.toLowerCase())
                Text(period, style: theme.textTheme.labelLarge?.copyWith(color: colors.primary)),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              Text(controller.subsRepo.daysText(s), style: theme.textTheme.bodyMedium),
              if (paid) Text(formatRs(s.pricePaidPkr), style: theme.textTheme.bodyMedium),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showDetails(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(s.showroom),
      content: SizedBox(
        width: 380,
        child: SelectionArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Workspace ID'),
              Text(s.id),
              const SizedBox(height: 12),
              const Text('PC ID'),
              Text(s.pcId),
            ],
          ),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
    ),
  );
}

class _RemoveDialog extends StatefulWidget {
  const _RemoveDialog({required this.showroom});
  final String showroom;

  @override
  State<_RemoveDialog> createState() => _RemoveDialogState();
}

class _RemoveDialogState extends State<_RemoveDialog> {
  final name = TextEditingController();

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ok = name.text.trim() == widget.showroom;
    return AlertDialog(
      title: Text('Remove ${widget.showroom} for good?'),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'This removes the entry, its online data and its trial record. The same PC and email can then '
              'start a free trial again. Use it for test entries and mistakes. The showroom PC keeps its data.',
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('removeName'),
              controller: name,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Type "${widget.showroom}" to confirm',
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(
          key: const Key('confirmRemove'),
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB91C1C)),
          onPressed: ok ? () => Navigator.pop(context, true) : null,
          child: const Text('Remove'),
        ),
      ],
    );
  }
}

Future<void> _showTrialDialog(BuildContext context, ManagerController c) => showDialog<void>(
  context: context,
  builder: (_) => _TrialDialog(controller: c),
);

class _TrialDialog extends StatefulWidget {
  const _TrialDialog({required this.controller});
  final ManagerController controller;

  @override
  State<_TrialDialog> createState() => _TrialDialogState();
}

class _TrialDialogState extends State<_TrialDialog> {
  final name = TextEditingController();
  final email = TextEditingController();
  final pc = TextEditingController();
  bool lifetime = false;
  late DateTime startedOn = widget.controller.subsRepo.today;
  String? error;
  bool saving = false;

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    pc.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.controller.startTrial(
        showroom: name.text,
        email: email.text,
        pcId: pc.text,
        lifetime: lifetime,
        startedOn: startedOn,
      );
      if (mounted) closeOwnRoute(context);
    } catch (e) {
      if (mounted) setState(() => error = _err(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget _field(String key, String label, TextEditingController c) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      key: Key(key),
      controller: c,
      autofocus: key == 'trial-name',
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      onSubmitted: (_) => _save(),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final days = widget.controller.billing.trialDays;
    return AlertDialog(
      title: Text('Start a $days-day free trial'),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _field('trial-name', 'Showroom name', name),
            _field('trial-email', 'Owner email (cloud login)', email),
            _field('trial-pc', 'PC ID', pc),
            CheckboxListTile(
              key: const Key('trial-lifetime'),
              contentPadding: EdgeInsets.zero,
              value: lifetime,
              onChanged: (v) => setState(() => lifetime = v ?? false),
              title: Text('Lifetime customer (${widget.controller.billing.lifetimeDiscountPercent}% off plans)'),
            ),
            Row(
              children: [
                Text('Trial started on ${formatDisplayDate(startedOn)}'),
                const Spacer(),
                TextButton(
                  key: const Key('trial-date'),
                  onPressed: () async {
                    final now = widget.controller.subsRepo.today;
                    final d = await showDatePicker(
                      context: context,
                      initialDate: startedOn,
                      firstDate: now.subtract(const Duration(days: 365)),
                      lastDate: now,
                    );
                    if (d != null) setState(() => startedOn = d);
                  },
                  child: const Text('Change'),
                ),
              ],
            ),
            if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: saving ? null : () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(key: const Key('trial-save'), onPressed: saving ? null : _save, child: const Text('Start trial')),
      ],
    );
  }
}

Future<void> _showPaidDialog(BuildContext context, ManagerController c, Subscription s) => showDialog<void>(
  context: context,
  builder: (_) => _PaidDialog(controller: c, s: s),
);

class _PaidDialog extends StatefulWidget {
  const _PaidDialog({required this.controller, required this.s});
  final ManagerController controller;
  final Subscription s;

  @override
  State<_PaidDialog> createState() => _PaidDialogState();
}

class _PaidDialogState extends State<_PaidDialog> {
  late final plans = widget.controller.plans.where((p) => p.active).toList();
  late String? planId = _startPlan();
  late BillingPeriod? period = _plan?.periods.firstOrNull;
  final amount = TextEditingController();
  PaymentQuote? quote;
  String? error;
  bool saving = false;

  /// One payment per dialog: Save again after an error credits it once.
  final paymentId = 'manual_${DateTime.now().microsecondsSinceEpoch}';

  CloudPlan? get _plan => plans.where((p) => p.id == planId).firstOrNull;

  /// The showroom's own plan if it is still offered (a renewal), else the first.
  String? _startPlan() => plans.where((p) => p.id == widget.s.planId).firstOrNull?.id ?? plans.firstOrNull?.id;

  @override
  void initState() {
    super.initState();
    final p = _plan;
    final own = BillingPeriod.parse(widget.s.period);
    if (p != null && own != null && p.periods.contains(own)) period = own;
    _fillPrice();
  }

  Future<void> _fillPrice() async {
    final p = _plan;
    final per = period;
    if (p == null || per == null) {
      amount.text = '';
      return;
    }
    amount.text = '${widget.controller.billing.priceFor(p.priceFor(per), lifetime: widget.s.lifetime)}';
    try {
      final q = await widget.controller.quote(widget.s.id, p.id, per);
      if (!mounted || p.id != planId || per != period) return;
      setState(() {
        quote = q;
        amount.text = '${q.duePkr}';
      });
    } catch (e) {
      if (mounted) setState(() => quote = null);
    }
  }

  String? get _quoteText {
    final q = quote;
    if (q == null) return null;
    final until = formatDisplayDate(q.until);
    return switch (q.kind) {
      PaymentKind.firstPlan => 'Paid from today until $until.',
      PaymentKind.renew => 'Renew: paid until $until.',
      PaymentKind.upgrade =>
        'Upgrade from ${widget.s.planName}: credit ${formatRs(q.creditPkr)}, '
            'due ${formatRs(q.duePkr)}. Starts today, paid until $until.',
      PaymentKind.lowerTooEarly =>
        'A lower plan than ${widget.s.planName}: it can start only after $until, at the renewal.',
    };
  }

  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (planId == null) {
      setState(() => error = 'Add a plan in the Plans tab first.');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.controller.markPaid(
        widget.s.id,
        planId!,
        period: period,
        amountPkr: int.tryParse(amount.text.replaceAll(',', '').trim()),
        paymentId: paymentId,
      );
      if (mounted) closeOwnRoute(context);
    } catch (e) {
      if (mounted) setState(() => error = _err(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Payment from ${widget.s.showroom}'),
    content: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (plans.isEmpty)
            const Text('No active plan. Add one in the Plans tab.')
          else
            DropdownButtonFormField<String>(
              key: const Key('paid-plan'),
              initialValue: planId,
              decoration: const InputDecoration(labelText: 'Plan', border: OutlineInputBorder()),
              items: [for (final p in plans) DropdownMenuItem(value: p.id, child: Text(p.name))],
              onChanged: (v) {
                setState(() {
                  planId = v;
                  final ps = _plan?.periods ?? const [];
                  if (!ps.contains(period)) period = ps.firstOrNull;
                  quote = null;
                });
                _fillPrice();
              },
            ),
          if (_plan != null) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                for (final per in _plan!.periods)
                  ChoiceChip(
                    key: Key('paid-period-${per.name}'),
                    label: Text('${per.label} · ${formatRs(_plan!.priceFor(per))}'),
                    selected: per == period,
                    onSelected: (_) {
                      setState(() {
                        period = per;
                        quote = null;
                      });
                      _fillPrice();
                    },
                  ),
              ],
            ),
          ],
          if (_quoteText != null) ...[
            const SizedBox(height: 12),
            Text(
              _quoteText!,
              key: const Key('paid-quote'),
              style: TextStyle(
                color: quote!.kind == PaymentKind.lowerTooEarly ? Theme.of(context).colorScheme.error : null,
              ),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            key: const Key('paid-amount'),
            controller: amount,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9,]'))],
            decoration: InputDecoration(
              labelText: 'Amount received',
              suffixText: 'PKR',
              helperText: widget.s.lifetime ? 'Lifetime discount included' : null,
              border: const OutlineInputBorder(),
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: 8),
            Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: saving ? null : () => Navigator.of(context).pop(), child: const Text('Cancel')),
      FilledButton(key: const Key('paid-save'), onPressed: saving ? null : _save, child: const Text('Save payment')),
    ],
  );
}

// Authored by: Moazzam Samoo
