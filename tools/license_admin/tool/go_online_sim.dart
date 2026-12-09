// Live simulation of Go Online (option A) with a dummy owner, the
// developer's side. The Windows side is integration_test/go_online_live_test.dart
// in the app. Only touches logins whose email is sim-…@example.com (no
// email is ever sent there), and cleanup removes everything they made.
//
//   dart run tool/go_online_sim.dart verify  <uid>   the owner clicks the link
//   dart run tool/go_online_sim.dart ask     <uid>   writes the request as the app would (rules not published yet)
//   dart run tool/go_online_sim.dart approve <uid>   the License Manager's Approve
//   dart run tool/go_online_sim.dart reject  <uid>   the License Manager's Reject (with a reason)
//   dart run tool/go_online_sim.dart expire  <uid>   the trial ended yesterday, unpaid (sync stops)
//   dart run tool/go_online_sim.dart paid    <uid>   the License Manager's Mark paid (first active plan)
//   dart run tool/go_online_sim.dart proofreject <uid>  the License Manager rejects the payment proof (with a reason)
//   dart run tool/go_online_sim.dart proofaccept <uid>  the License Manager accepts it (Mark paid for the plan sent)
//   dart run tool/go_online_sim.dart deletephone <uid>  removes a simulated phone (anonymous login only)
//   dart run tool/go_online_sim.dart show    <uid>   what Firebase holds for this login
//   dart run tool/go_online_sim.dart cleanup <uid>   deletes it all and checks nothing is left
import 'dart:io';

import 'package:license_admin/auth_admin.dart';
import 'package:license_admin/license_admin.dart';
import 'package:license_admin/payment_proof_repository.dart';
import 'package:license_admin/plan_repository.dart';
import 'package:license_admin/subscription_repository.dart';
import 'package:license_admin/trial_request_repository.dart';

final _simEmail = RegExp(r'^sim-[a-z0-9]+@example\.com$');

Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln('usage: go_online_sim.dart <verify|ask|approve|reject|expire|paid|proofreject|proofaccept|deletephone|show|cleanup> <uid>');
    exit(64);
  }
  final (cmd, uid) = (args[0], args[1]);
  final home = Platform.environment['USERPROFILE']!;
  final c = await connectFirestore(File('$home/.showroom_pulse/firebase-admin.json'));
  final store = c.store;
  final auth = AuthAdmin(c.client, projectId: c.projectId);
  final subs = SubscriptionRepository(store, PlanRepository(store), auth: auth);
  final requests = TrialRequestRepository(store, subs, auth);
  try {
    if (cmd == 'deletephone') {
      // A simulated phone: only an anonymous login (no email) is deleted.
      final phone = await auth.user(uid);
      if (phone == null) return print('no login $uid');
      if (phone.email.isNotEmpty) {
        stderr.writeln('Refused: $uid has an email, it is not a simulated phone.');
        exit(65);
      }
      await auth.deleteUser(uid);
      return print('deleted phone login $uid');
    }
    final user = await auth.user(uid);
    final email = user?.email ?? (await store.get('trial_requests/$uid'))?['email'] as String? ?? '';
    if (!_simEmail.hasMatch(email)) {
      stderr.writeln('Refused: $uid ($email) is not a simulation login.');
      exit(65);
    }
    switch (cmd) {
      case 'verify':
        await auth.markEmailVerified(uid);
        print('verified $email');
      case 'ask':
        await store.set('trial_requests/$uid', {
          'showroom': 'Sim Motors',
          'owner': 'Sim Owner',
          'phone': '0300-0000000',
          'email': email,
          'pcId': 'SIM-PC-${uid.substring(0, 6).toUpperCase()}',
          'branchId': 'sim-branch',
          'status': 'pending',
          'createdAt': DateTime.now().toUtc(),
        });
        print('asked for $email');
      case 'approve':
        final s = await requests.approve(uid);
        print('approved: workspace ${s.id}, trial until ${s.trialEndsAt}, lifetime ${s.lifetime}');
      case 'reject':
        await requests.reject(uid, 'Sim: please call us first');
        print('rejected $email');
      case 'expire':
        final ws = (await store.get('trial_requests/$uid'))!['workspace'] as String;
        final doc = (await store.get('subscriptions/$ws'))!;
        final today = subs.today;
        String iso(DateTime d) => d.toIso8601String().substring(0, 10);
        final ended = today.subtract(const Duration(days: 1));
        await store.set('subscriptions/$ws', {
          ...doc,
          'trialStartedOn': iso(today.subtract(const Duration(days: 16))),
          'trialEndsAt': iso(ended),
          'deleteAt': iso(today.add(const Duration(days: 4))),
          'syncUntil': ended,
        });
        print('expired the trial of $ws (ended ${iso(ended)})');
      case 'paid':
        final ws = (await store.get('trial_requests/$uid'))!['workspace'] as String;
        final plan = (await PlanRepository(store).list(activeOnly: true)).first;
        final s = await subs.markPaid(ws, plan.id);
        print('paid $ws: ${plan.name} until ${s.paidUntil}');
      case 'proofreject' || 'proofaccept':
        final ws = (await store.get('trial_requests/$uid'))!['workspace'] as String;
        final proofs = PaymentProofRepository(store, subs);
        final p = (await proofs.waiting()).where((p) => p.workspace == ws).single;
        print('proof: ${p.planName} Rs ${p.amountPkr} by ${p.methodLabel}, TID ${p.tid}, '
            'picture ${p.imageBytes?.length ?? 0} bytes');
        if (cmd == 'proofreject') {
          await proofs.reject(ws, 'Sim: TID not found');
          print('rejected the payment of $ws');
        } else {
          final s = await proofs.markPaid(ws);
          print('accepted: ${s.planName} until ${s.paidUntil}');
        }
      case 'show':
        final r = await store.get('trial_requests/$uid');
        print('login: ${user?.email} verified=${user?.emailVerified}');
        print('request: $r');
        final ws = r?['workspace'] as String?;
        if (ws != null) {
          print('subscription: ${await store.get('subscriptions/$ws')}');
          print('cloud documents: ${await subs.cloudDocCount(ws)}');
          print('workspace doc: ${await store.get('workspaces/$ws')}');
        }
      case 'cleanup':
        // The workspace from the request, or (an Approve cut off before the
        // request was marked) the subscription this login owns.
        final ws = (await store.get('trial_requests/$uid'))?['workspace'] as String? ??
            (await subs.list()).where((s) => s.ownerUid == uid).firstOrNull?.id;
        if (ws != null) {
          // Phones the sim paired: anonymous logins only (never one with an email).
          for (final m in await store.list('workspaces/$ws/members')) {
            final phone = await auth.user(m.id);
            if (phone != null && phone.email.isEmpty) await auth.deleteUser(m.id);
          }
          for (final p in await store.list('pairings')) {
            if (p.data['ws'] == ws) await store.delete('pairings/${p.id}');
          }
          if (await store.get('subscriptions/$ws') != null) await subs.removeEntry(ws);
          await store.delete('payment_proofs/$ws');
          for (final d in await store.list('billing_log')) {
            if (d.data.values.contains(ws)) await store.delete('billing_log/${d.id}');
          }
        }
        await store.delete('trial_requests/$uid');
        if (user != null) await auth.deleteUser(uid);
        final left = [
          if (await auth.user(uid) != null) 'login',
          if (await store.get('trial_requests/$uid') != null) 'request',
          if (ws != null && await store.get('subscriptions/$ws') != null) 'subscription',
          if (ws != null && await subs.cloudDocCount(ws) > 0) 'workspace data',
          if (ws != null && await store.get('payment_proofs/$ws') != null) 'payment proof',
          if (ws != null && (await store.list('pairings')).any((p) => p.data['ws'] == ws)) 'pairing code',
        ];
        print(left.isEmpty ? 'cleaned: nothing left for $email' : 'LEFT: $left');
        if (left.isNotEmpty) exit(1);
      default:
        stderr.writeln('unknown command $cmd');
        exit(64);
    }
  } finally {
    c.client.close();
  }
}
// Authored by: Moazzam Samoo
