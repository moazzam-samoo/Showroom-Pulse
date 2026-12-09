import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:showroom_firestore/showroom_firestore.dart';
import 'package:tahir_showroom/app/features/cloud/data/cloud_connection.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_offer.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_subscription.dart';
import 'package:tahir_showroom/app/features/cloud/domain/payment_proof.dart';

/// Screen 3, Pay / Renew (plan §4.6, W2b): where to pay, the proof the
/// owner sends (`payment_proofs/<ws>`) and what the app says about it.
void main() {
  group('where to pay (billing/config, from the License Manager)', () {
    test('only the ways the developer filled in', () {
      final o = CloudOffer.from({}, {
        'jazzCash': '0300-1234567',
        'easyPaisa': ' ',
        'bankName': 'Meezan Bank',
        'accountTitle': 'Moazzam Samoo',
        'accountNumber': 'PK00MEZN0000',
      });
      expect(o.accounts.methods, [PayMethod.jazzCash, PayMethod.bank]);
      expect(o.accounts.detailsFor(PayMethod.jazzCash).map((d) => (d.label, d.value)), [
        ('JazzCash number', '0300-1234567'),
      ]);
      expect(o.accounts.detailsFor(PayMethod.bank).map((d) => (d.label, d.value)), [
        ('Bank', 'Meezan Bank'),
        ('Account title', 'Moazzam Samoo'),
        ('Account number', 'PK00MEZN0000'),
      ]);
    });

    test('JazzCash and EasyPaisa show their account title; a bank shows its IBAN too', () {
      final a = CloudOffer.from({}, {
        'jazzCash': '0300-1234567',
        'jazzCashTitle': 'Moazzam Samoo',
        'easyPaisa': '0345-7654321',
        'easyPaisaTitle': 'M. Samoo',
        'bankName': 'Meezan Bank',
        'accountTitle': 'Moazzam Samoo',
        'accountNumber': '0101-0123456',
        'iban': 'PK36MEZN0001010123456789',
      }).accounts;
      expect(a.detailsFor(PayMethod.jazzCash).map((d) => (d.label, d.value)), [
        ('JazzCash number', '0300-1234567'),
        ('Account title', 'Moazzam Samoo'),
      ]);
      expect(a.detailsFor(PayMethod.easyPaisa).map((d) => (d.label, d.value)), [
        ('EasyPaisa number', '0345-7654321'),
        ('Account title', 'M. Samoo'),
      ]);
      expect(a.detailsFor(PayMethod.bank).map((d) => d.label),
          ['Bank', 'Account title', 'Account number', 'IBAN']);
    });

    test('a bank with only an IBAN is offered', () {
      final a = CloudOffer.from({}, {'bankName': 'Meezan Bank', 'iban': 'PK36MEZN0001010123456789'}).accounts;
      expect(a.methods, [PayMethod.bank]);
      expect(a.detailsFor(PayMethod.bank).map((d) => d.label), ['Bank', 'IBAN']);
    });

    test('a bank needs its account number to be offered; nothing set: no way to pay', () {
      expect(CloudOffer.from({}, {'bankName': 'Meezan Bank'}).accounts.methods, isEmpty);
      expect(CloudOffer.from({}, null).accounts.methods, isEmpty);
    });

    test('labels', () {
      expect(PayMethod.values.map((m) => m.label), ['JazzCash', 'EasyPaisa', 'Bank transfer']);
    });
  });

  group('the proof document', () {
    test('what is sent: plan, amount, method, TID (trimmed), status sent, the picture if any', () {
      final p = PaymentProof(
          planId: 'p1', planName: 'Monthly', amountPkr: 2400, method: PayMethod.easyPaisa, tid: ' 0123456789 ');
      expect(p.toFields(), {
        'planId': 'p1',
        'planName': 'Monthly',
        'amountPkr': 2400,
        'method': 'easyPaisa',
        'tid': '0123456789',
        'status': 'sent',
      });
      final withPic = PaymentProof(
          planId: 'p1', planName: 'Monthly', amountPkr: 2400, method: PayMethod.bank, tid: 'T1', image: [1, 2, 3]);
      expect(withPic.toFields()['image'], base64Encode([1, 2, 3]));
    });

    test('read back: status and the reason of a rejection', () {
      final s = ProofState.fromDoc({'status': 'rejected', 'reason': 'TID not found', 'tid': 'T1', 'amountPkr': 3000})!;
      expect((s.status, s.reason, s.tid), (ProofStatus.rejected, 'TID not found', 'T1'));
      expect(ProofState.fromDoc(null), isNull);
      expect(ProofState.fromDoc({'status': 'odd'})!.status, ProofStatus.none);
    });
  });

  group('the plan status with the proof', () {
    CloudSubscription sub({String paidUntil = '', String trialEnds = '2026-12-21'}) => CloudSubscription.fromDoc({
          'trialEndsAt': trialEnds,
          'deleteAt': '2026-12-26',
          'paidUntil': paidUntil,
          'planName': paidUntil.isEmpty ? '' : 'Monthly',
        });

    test('a sent proof is a payment being checked, before the License Manager sees it', () {
      final s = sub(trialEnds: '2026-12-01')
          .withProof(const ProofState(status: ProofStatus.sent))
          .statusOn(DateTime(2026, 12, 6));
      expect((s.kind, s.canPay), (CloudPlanKind.paymentPending, false));
      expect(s.banner, contains('being checked'));
    });

    test('a rejected proof: the reason, and Pay again', () {
      final s = sub(trialEnds: '2026-12-01')
          .withProof(const ProofState(status: ProofStatus.rejected, reason: 'TID not found'))
          .statusOn(DateTime(2026, 12, 6));
      expect(s.canPay, isTrue);
      expect(s.banner, 'Your payment was not accepted: TID not found. Check it and send it again.');
      expect(s.severity, BannerSeverity.error);
    });

    test('a rejection is not shown once the plan is paid with weeks left', () {
      final s = sub(paidUntil: '2027-03-01')
          .withProof(const ProofState(status: ProofStatus.rejected, reason: 'old'))
          .statusOn(DateTime(2026, 12, 6));
      expect(s.banner, isNull);
    });

    test('the proof is kept with the cached subscription (offline)', () {
      final s = sub().withProof(const ProofState(status: ProofStatus.rejected, reason: 'TID not found'));
      final back = CloudSubscription.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, Object?>);
      expect((back.proof!.status, back.proof!.reason), (ProofStatus.rejected, 'TID not found'));
    });
  });

  group('the receipt picture', () {
    test('a big photo is made small enough for the proof (≤ 150 KB, ≤ 1000 px)', () {
      final r = Random(1);
      final photo = img.Image(width: 3000, height: 2000);
      for (final p in photo) {
        p.setRgb(r.nextInt(256), r.nextInt(256), r.nextInt(256));
      }
      final out = ReceiptImage.shrink(img.encodePng(photo))!;
      expect(out.length, lessThanOrEqualTo(ReceiptImage.maxBytes));
      final back = img.decodeJpg(out)!;
      expect(max(back.width, back.height), lessThanOrEqualTo(1000));
    });

    test('a file that is not a picture is refused', () {
      expect(ReceiptImage.shrink([1, 2, 3]), isNull);
    });
  });

  group('over REST as the owner', () {
    test('send: one commit, the server time as sentAt', () async {
      final seen = <http.Request>[];
      final store = CloudConnection.paymentProofsWith(({bool refresh = false}) async => 'owner-token',
          client: MockClient((r) async {
        seen.add(r);
        return http.Response('{}', 200);
      }));
      await store.send('ws-1',
          PaymentProof(planId: 'p1', planName: 'Monthly', amountPkr: 3000, method: PayMethod.jazzCash, tid: 'T1'));
      final r = seen.single;
      expect(r.headers['authorization'], 'Bearer owner-token');
      expect(r.url.path, endsWith('/documents:commit'));
      final w = ((jsonDecode(r.body) as Map)['writes'] as List).single as Map;
      expect((w['update'] as Map)['name'], endsWith('/documents/payment_proofs/ws-1'));
      expect(FirestoreCodec.decodeFields((w['update'] as Map)['fields'] as Map<String, dynamic>)['tid'], 'T1');
      expect(w['updateTransforms'], [
        {'fieldPath': 'sentAt', 'setToServerValue': 'REQUEST_TIME'}
      ]);
    });

    test('read: the proof, or null; refused is an error', () async {
      PaymentProofStore store(int code, String body) =>
          CloudConnection.paymentProofsWith(({bool refresh = false}) async => 't',
              client: MockClient((_) async => http.Response(body, code)));
      final s = await store(200, '{"fields": {"status": {"stringValue": "sent"}, "tid": {"stringValue": "T1"}}}')
          .read('ws-1');
      expect((s!.status, s.tid), (ProofStatus.sent, 'T1'));
      expect(await store(404, '{}').read('ws-1'), isNull);
      await expectLater(store(403, '{}').read('ws-1'), throwsA(isA<FirestoreException>()));
      await expectLater(
          store(403, '{}')
              .send('ws-1', PaymentProof(planId: 'p', planName: 'M', amountPkr: 1, method: PayMethod.bank, tid: 'T')),
          throwsA(isA<FirestoreException>()));
    });
  });
}
// Authored by: Moazzam Samoo
