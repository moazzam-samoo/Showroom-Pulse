import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:showroom_domain/showroom_domain.dart' show BillingPeriod, PaymentKind;

/// How the owner paid (Screen 3, plan §4.6). The names are stored.
enum PayMethod {
  jazzCash('JazzCash'),
  easyPaisa('EasyPaisa'),
  bank('Bank transfer');

  const PayMethod(this.label);
  final String label;

  static PayMethod? byName(Object? v) => values.where((m) => m.name == v).firstOrNull;
}

/// Where to send the money (`billing/config`, set in the License Manager's
/// Plans tab). A way left empty is not offered.
/// One line of where to pay: a label ("IBAN") and the value to copy.
typedef PayDetail = ({String label, String value});

class PaymentAccounts {
  const PaymentAccounts({
    this.jazzCash = '',
    this.jazzCashTitle = '',
    this.easyPaisa = '',
    this.easyPaisaTitle = '',
    this.bankName = '',
    this.accountTitle = '',
    this.accountNumber = '',
    this.iban = '',
  });

  final String jazzCash;

  /// The name the JazzCash / EasyPaisa account is registered in.
  final String jazzCashTitle;
  final String easyPaisa;
  final String easyPaisaTitle;
  final String bankName;
  final String accountTitle;
  final String accountNumber;

  /// The bank account's IBAN (with or instead of the account number).
  final String iban;

  static PaymentAccounts fromConfig(Map<String, Object?>? c) {
    String s(String k) => c?[k] is String ? (c![k] as String).trim() : '';
    return PaymentAccounts(
      jazzCash: s('jazzCash'),
      jazzCashTitle: s('jazzCashTitle'),
      easyPaisa: s('easyPaisa'),
      easyPaisaTitle: s('easyPaisaTitle'),
      bankName: s('bankName'),
      accountTitle: s('accountTitle'),
      accountNumber: s('accountNumber'),
      iban: s('iban'),
    );
  }

  List<PayMethod> get methods => [
        if (jazzCash.isNotEmpty) PayMethod.jazzCash,
        if (easyPaisa.isNotEmpty) PayMethod.easyPaisa,
        if (accountNumber.isNotEmpty || iban.isNotEmpty) PayMethod.bank,
      ];

  /// The lines shown under the chosen way; empty ones are left out.
  List<PayDetail> detailsFor(PayMethod m) {
    final lines = switch (m) {
      PayMethod.jazzCash => [('JazzCash number', jazzCash), ('Account title', jazzCashTitle)],
      PayMethod.easyPaisa => [('EasyPaisa number', easyPaisa), ('Account title', easyPaisaTitle)],
      PayMethod.bank => [
          ('Bank', bankName),
          ('Account title', accountTitle),
          ('Account number', accountNumber),
          ('IBAN', iban),
        ],
    };
    return [
      for (final (label, value) in lines)
        if (value.isNotEmpty) (label: label, value: value),
    ];
  }
}

/// What the owner sends: `payment_proofs/<ws>`. The License Manager marks
/// it paid or rejected (`PaymentProofRepository`).
class PaymentProof {
  const PaymentProof({
    required this.planId,
    required this.planName,
    required this.amountPkr,
    required this.method,
    required this.tid,
    this.image,
    this.period,
    this.kind,
    this.creditPkr = 0,
  });

  /// The period paid for, and what the app worked out (the License Manager
  /// works it out again on Accept).
  final BillingPeriod? period;
  final PaymentKind? kind;

  /// The upgrade credit taken off [amountPkr].
  final int creditPkr;

  final String planId;
  final String planName;
  final int amountPkr;
  final PayMethod method;

  /// The transaction id from the JazzCash/EasyPaisa/bank message.
  final String tid;

  /// The receipt picture as a small JPEG ([ReceiptImage.shrink]), optional.
  final List<int>? image;

  /// The fields written (the server adds `sentAt`).
  Map<String, Object?> toFields() => {
        'planId': planId,
        'planName': planName,
        if (period != null) 'period': period!.name,
        if (kind != null) 'kind': kind!.name,
        if (kind == PaymentKind.upgrade) 'creditPkr': creditPkr,
        'amountPkr': amountPkr,
        'method': method.name,
        'tid': tid.trim(),
        if (image != null) 'image': base64Encode(image!),
        'status': 'sent',
      };
}

enum ProofStatus { none, sent, paid, rejected }

/// The proof as read back: is it waiting, accepted or rejected (and why).
class ProofState {
  const ProofState({required this.status, this.reason = '', this.tid = '', this.amountPkr = 0});

  final ProofStatus status;
  final String reason;
  final String tid;
  final int amountPkr;

  static ProofState? fromDoc(Map<String, Object?>? d) {
    if (d == null) return null;
    final status = ProofStatus.values.where((s) => s != ProofStatus.none && s.name == d['status']).firstOrNull;
    return ProofState(
      status: status ?? ProofStatus.none,
      reason: d['reason'] is String ? d['reason'] as String : '',
      tid: d['tid'] is String ? d['tid'] as String : '',
      amountPkr: d['amountPkr'] is int ? d['amountPkr'] as int : 0,
    );
  }

  Map<String, Object?> toJson() => {'status': status.name, 'reason': reason, 'tid': tid, 'amountPkr': amountPkr};
}

/// `payment_proofs/<ws>` for the signed-in owner (REST in the app).
abstract interface class PaymentProofStore {
  Future<ProofState?> read(String workspace);
  Future<void> send(String workspace, PaymentProof proof);
}

/// The receipt picture, made small enough for one Firestore document.
abstract final class ReceiptImage {
  static const maxBytes = 150 * 1024;
  static const maxSide = 1000;

  /// A JPEG of at most [maxBytes] and [maxSide] px, or null when [bytes] is
  /// not a picture (or cannot be made that small).
  static Uint8List? shrink(List<int> bytes) {
    img.Image? photo;
    try {
      photo = img.decodeImage(Uint8List.fromList(bytes));
    } catch (_) {
      return null;
    }
    if (photo == null) return null;
    var side = maxSide;
    while (side >= 300) {
      final big = max(photo.width, photo.height);
      final scaled = big > side
          ? img.copyResize(photo,
              width: photo.width >= photo.height ? side : null, height: photo.height > photo.width ? side : null)
          : photo;
      for (final q in [80, 65, 50, 35]) {
        final out = img.encodeJpg(scaled, quality: q);
        if (out.length <= maxBytes) return out;
      }
      side = (side * 0.75).round();
    }
    return null;
  }
}
// Authored by: Moazzam Samoo
