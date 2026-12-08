import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'payment_proof.dart';

/// Why a Firebase call failed, in the few kinds the app shows differently.
enum CloudAuthErrorKind {
  network,
  emailInUse,
  failed,
  weakPassword,
  invalidEmail,
  tooManyRequests,

  /// The security rules said no (the rules are not published yet, or the
  /// login has no access).
  refused,

  /// The login no longer exists or was disabled (deleted online).
  loginGone,
  other,
}

/// A Firebase Auth or Firestore failure, translated by the adapters.
class CloudAuthError implements Exception {
  const CloudAuthError(this.kind, [this.detail = '', this.code = '']);
  final CloudAuthErrorKind kind;
  final String detail;

  /// Firebase's own error code, when there is one.
  final String code;

  @override
  String toString() => 'CloudAuthError($kind${detail.isEmpty ? '' : ': $detail'})';
}

/// A message for the owner. [message] is shown as it is.
class CloudAccountException implements Exception {
  const CloudAccountException(this.message);
  final String message;

  @override
  String toString() => message;
}

class CloudUser {
  const CloudUser({required this.uid, required this.email, required this.emailVerified});
  final String uid;
  final String email;
  final bool emailVerified;
}

/// Firebase Auth as the Go Online flow needs it (`FirebaseCloudAuth` in the
/// app, a fake in tests).
abstract interface class CloudAuth {
  CloudUser? get currentUser;
  Future<CloudUser> signUp(String email, String password);
  Future<CloudUser> signIn(String email, String password);
  Future<void> sendVerificationLink();

  /// Reads the login again (the verified flag changes when the link is clicked).
  Future<CloudUser?> reload();

  /// The claims inside the ID token; [refresh] gets a new token first.
  Future<Map<String, dynamic>> tokenClaims({bool refresh = false});
  Future<void> signOut();
}

/// `trial_requests/<Auth uid>` (plan §4.6). The Firestore adapter adds
/// `createdAt` (server time) on every write.
abstract interface class TrialRequestStore {
  Future<Map<String, dynamic>?> read(String uid);
  Future<void> write(String uid, Map<String, dynamic> data);
}

/// What the owner types on the Account step; sent with the trial request.
class OwnerDetails {
  const OwnerDetails({required this.showroom, required this.owner, required this.phone, required this.email});
  final String showroom;
  final String owner;
  final String phone;
  final String email;

  Map<String, dynamic> toJson() => {'showroom': showroom, 'owner': owner, 'phone': phone, 'email': email};

  static OwnerDetails fromJson(Map<String, dynamic> m) => OwnerDetails(
        showroom: '${m['showroom'] ?? ''}',
        owner: '${m['owner'] ?? ''}',
        phone: '${m['phone'] ?? ''}',
        email: '${m['email'] ?? ''}',
      );

  OwnerDetails trimmed() => OwnerDetails(
      showroom: showroom.trim(), owner: owner.trim(), phone: phone.trim(), email: email.trim().toLowerCase());

  /// The first problem, or null.
  String? problem() {
    if (showroom.trim().isEmpty) return 'Enter the showroom name.';
    if (owner.trim().isEmpty) return "Enter the owner's name.";
    if (phone.trim().isEmpty) return 'Enter a phone number.';
    if (!_email.hasMatch(email.trim())) return 'Enter a valid email address.';
    return null;
  }

  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
}

/// Where the Go Online wizard is.
enum GoOnlineStep {
  account,
  verifyEmail,
  requestTrial,
  waitingApproval,
  rejected,

  /// The login's workspace belongs to another PC.
  wrongPc,

  /// Approved: the first upload and the totals check are next.
  upload,
  connected,
}

class GoOnlineStatus {
  const GoOnlineStatus(this.step,
      {this.email = '',
      this.reason = '',
      this.workspace,
      this.offline = false,
      this.paidPlan = '',
      this.copyDeletedOn = ''});
  final GoOnlineStep step;
  final String email;

  /// Why the request was rejected (written by the developer).
  final String reason;
  final String? workspace;

  /// No connection: [step] is the last one known.
  final bool offline;

  /// The paid plan sent with the request (paid first), or empty.
  final String paidPlan;

  /// The online copy was deleted on this day (yyyy-MM-dd; an unpaid trial
  /// or plan): the owner may go online again with a paid plan, which makes
  /// a new online showroom. Empty otherwise.
  final String copyDeletedOn;

  @override
  String toString() => 'GoOnlineStatus($step${offline ? ', offline' : ''})';
}

/// The Windows side of option A (plan §4.6): sign up, verify the email by
/// link, ask for the free trial, wait for the developer's approval in the
/// License Manager, then take the workspace from the login's claims.
///
/// Everything is re-read from Firebase by [status], so the wizard can be
/// closed and opened again at any step.
class CloudAccount {
  CloudAccount(this.auth, this.requests, {required this.pcId, required this.branchId, DateTime Function()? clock})
      : clock = clock ?? DateTime.now;

  final CloudAuth auth;
  final TrialRequestStore requests;

  /// This PC's id (the same id as its license).
  final String pcId;

  /// `AppSettings.mainBranchUid`.
  final String branchId;
  final DateTime Function() clock;

  static const workspaceKey = 'cloud_workspace';
  static const detailsKey = 'cloud_owner_details';

  /// The workspace whose first upload the owner approved. A workspace id,
  /// not a yes/no: a new workspace (paid again after a delete) is checked again.
  static const uploadApprovedKey = 'cloud_upload_approved_ws';

  /// The old yes/no flag of the same name, forgotten on sign out.
  static const _oldUploadApprovedKey = 'cloud_upload_approved';

  /// Whether the owner approved the first upload of [workspace] on this PC.
  static bool uploadApprovedFor(SharedPreferences prefs, String workspace) =>
      workspace.isNotEmpty && prefs.getString(uploadApprovedKey) == workspace;
  static const lastStepKey = 'cloud_last_step';
  static const linkSentKey = 'cloud_link_sent_ms';

  /// The paid plan sent with the request (paid first), kept on this PC.
  static const paidPlanKey = 'cloud_paid_plan';

  /// Told once when a waiting request is approved or rejected (a Windows
  /// notification, also with the wizard closed). Set at startup.
  static void Function(GoOnlineStep step, String reason)? onDecision;

  static const minPasswordLength = 8;
  static const linkWait = Duration(seconds: 60);

  /// The workspace this PC publishes to, once approved.
  static Future<String?> savedWorkspace() async => (await SharedPreferences.getInstance()).getString(workspaceKey);

  /// The claims inside a Firebase ID token. On Windows
  /// `IdTokenResult.claims` is always null (spike S3, Q7), so the token is
  /// read here. Display and routing only: the rules check the token.
  static Map<String, dynamic> tokenClaims(String idToken) {
    final parts = idToken.split('.');
    if (parts.length != 3) throw const FormatException('Not a JWT');
    return jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1])))) as Map<String, dynamic>;
  }

  /// Plain words for a Firebase failure.
  static String messageFor(CloudAuthError e) => switch (e.kind) {
        CloudAuthErrorKind.network => 'No internet connection. Connect to the internet and try again.',
        CloudAuthErrorKind.emailInUse => 'This email already has an account. Use Sign in instead.',
        // On Windows a wrong password, an unknown user and Auth not set up
        // all look the same (spike S3, Q7).
        CloudAuthErrorKind.failed => 'Sign-in failed. Check the email and password.',
        CloudAuthErrorKind.weakPassword =>
          'This password is too easy to guess. Use at least $minPasswordLength characters.',
        CloudAuthErrorKind.invalidEmail => 'Enter a valid email address.',
        CloudAuthErrorKind.tooManyRequests => 'Too many tries. Wait a few minutes and try again.',
        CloudAuthErrorKind.refused =>
          'The online service did not allow this. Try again later, or contact your provider.',
        CloudAuthErrorKind.loginGone => 'This online account no longer exists. Create it again or sign in.',
        CloudAuthErrorKind.other => 'Something went wrong with the online account. Try again.',
      };

  Future<T> _call<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on CloudAuthError catch (e) {
      throw CloudAccountException(messageFor(e));
    }
  }

  /// Creates the login and sends the verification link.
  Future<void> signUp(OwnerDetails details, String password) async {
    final problem = details.problem();
    if (problem != null) throw CloudAccountException(problem);
    if (password.length < minPasswordLength) {
      throw const CloudAccountException('Use a password of at least $minPasswordLength characters.');
    }
    final d = details.trimmed();
    await _call(() => auth.signUp(d.email, password));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(detailsKey, jsonEncode(d.toJson()));
    await _call(auth.sendVerificationLink);
    await prefs.setInt(linkSentKey, clock().millisecondsSinceEpoch);
  }

  Future<void> signIn(String email, String password) async {
    if (!OwnerDetails._email.hasMatch(email.trim())) {
      throw const CloudAccountException('Enter a valid email address.');
    }
    if (password.isEmpty) throw const CloudAccountException('Enter the password.');
    await _call(() => auth.signIn(email.trim().toLowerCase(), password));
  }

  /// A new verification link, at most once a minute.
  Future<void> sendLinkAgain() async {
    final prefs = await SharedPreferences.getInstance();
    final last = prefs.getInt(linkSentKey);
    final now = clock();
    if (last != null && now.difference(DateTime.fromMillisecondsSinceEpoch(last)) < linkWait) {
      throw const CloudAccountException('A link was just sent. Wait a minute before sending another.');
    }
    await _call(auth.sendVerificationLink);
    await prefs.setInt(linkSentKey, now.millisecondsSinceEpoch);
  }

  /// Writes the trial request. [details] are needed when this PC signed in
  /// to a login that never asked; otherwise the ones from sign up are used.
  /// Sends the request: a free trial, or with [payment] a paid plan paid
  /// first (the License Manager checks the payment, then approves). A
  /// request still waiting can get its payment later.
  Future<void> requestTrial({OwnerDetails? details, PaymentProof? payment}) async {
    final prefs = await SharedPreferences.getInstance();
    if (auth.currentUser == null) throw const CloudAccountException('Sign in first.');
    final user = await _call(auth.reload);
    if (user == null) throw const CloudAccountException('Sign in first.');
    if (!user.emailVerified) {
      throw const CloudAccountException('Verify your email first: open the link we sent and click it.');
    }
    var d = details;
    if (d == null) {
      final saved = prefs.getString(detailsKey);
      if (saved != null) d = OwnerDetails.fromJson(jsonDecode(saved) as Map<String, dynamic>);
    }
    if (d == null) throw const CloudAccountException('Enter the showroom details.');
    d = OwnerDetails(showroom: d.showroom, owner: d.owner, phone: d.phone, email: user.email).trimmed();
    final problem = d.problem();
    if (problem != null) throw CloudAccountException(problem);

    final existing = await _call(() => requests.read(user.uid));
    switch (existing?['status']) {
      case 'pending' when payment == null:
        return;
      case 'approved':
        throw const CloudAccountException('Your free trial is already approved.');
    }
    // The rules need email_verified inside the token, and the token was
    // made before the link was clicked.
    await _call(() => auth.tokenClaims(refresh: true));
    await _call(() => requests.write(user.uid, {
          ...d!.toJson(),
          'pcId': pcId,
          'branchId': branchId,
          'status': 'pending',
          if (payment != null) ...{
            'planId': payment.planId,
            'planName': payment.planName,
            if (payment.period != null) 'period': payment.period!.name,
            'amountPkr': payment.amountPkr,
            'method': payment.method.name,
            'tid': payment.tid.trim(),
            if (payment.image != null) 'image': base64Encode(payment.image!),
          },
        }));
    await prefs.setString(detailsKey, jsonEncode(d.toJson()));
    await prefs.setString(lastStepKey, GoOnlineStep.waitingApproval.name);
    if (payment != null) await prefs.setString(paidPlanKey, payment.planName);
  }

  /// Where the owner is now. Safe to call again and again (the wizard polls
  /// it while waiting for approval).
  Future<GoOnlineStatus> status() async {
    final prefs = await SharedPreferences.getInstance();
    final first = auth.currentUser;
    if (first == null) return _accountStep(prefs);
    try {
      final before = prefs.getString(lastStepKey);
      final s = await _status(prefs);
      await prefs.setString(lastStepKey, s.step.name);
      await prefs.setString(paidPlanKey, s.paidPlan);
      final decided =
          s.step == GoOnlineStep.upload || s.step == GoOnlineStep.connected || s.step == GoOnlineStep.rejected;
      if (before == GoOnlineStep.waitingApproval.name && decided) onDecision?.call(s.step, s.reason);
      return s;
    } on CloudAuthError catch (e) {
      if (e.kind == CloudAuthErrorKind.loginGone) {
        final deleted = e.code == 'user-not-found' || prefs.getBool(_deletedAccountKey) == true;
        await signOut();
        if (deleted) await prefs.setBool(_deletedAccountKey, true);
        return _accountStep(prefs);
      }
      if (e.kind != CloudAuthErrorKind.network) throw CloudAccountException(messageFor(e));
      final last = GoOnlineStep.values.asNameMap()[prefs.getString(lastStepKey)] ?? GoOnlineStep.verifyEmail;
      return GoOnlineStatus(last,
          email: first.email,
          workspace: prefs.getString(workspaceKey),
          offline: true,
          paidPlan: prefs.getString(paidPlanKey) ?? '');
    }
  }

  static const _deletedAccountKey = 'cloud_deleted_account_notice';
  static GoOnlineStatus _accountStep(SharedPreferences prefs) => GoOnlineStatus(GoOnlineStep.account,
      reason: prefs.getBool(_deletedAccountKey) == true
          ? 'Your online account was deleted. All data on this PC is safe. You can Go Online again with a new account.'
          : '');

  Future<GoOnlineStatus> _status(SharedPreferences prefs) async {
    final user = await auth.reload() ?? auth.currentUser;
    if (user == null) return const GoOnlineStatus(GoOnlineStep.account);
    Map<String, dynamic>? req;
    GoOnlineStatus at(GoOnlineStep s, {String reason = '', String? ws}) =>
        GoOnlineStatus(s, email: user.email, reason: reason, workspace: ws, paidPlan: '${req?['planName'] ?? ''}');

    if (!user.emailVerified) return at(GoOnlineStep.verifyEmail);
    req = await requests.read(user.uid);
    switch (req?['status']) {
      case null:
        return at(GoOnlineStep.requestTrial);
      case 'rejected':
        return at(GoOnlineStep.rejected, reason: '${req!['reason'] ?? ''}');
      case 'closed':
        // The License Manager deleted the online copy: the old workspace is
        // forgotten here (sync stops asking for it), the PC data stays.
        await forgetWorkspace();
        if (req?['deletedOnRequest'] == true) await prefs.setBool(_deletedAccountKey, true);
        return GoOnlineStatus(GoOnlineStep.requestTrial,
            email: user.email, copyDeletedOn: '${req!['deletedOn'] ?? ''}');
      case 'approved':
        final claims = await auth.tokenClaims(refresh: true);
        final ws = claims['ws'];
        // The License Manager marks the request after it sets the claims;
        // a token made in between has none yet.
        if (ws is! String || ws.isEmpty || ws != req!['workspace']) return at(GoOnlineStep.waitingApproval);
        if (claims['device'] != pcId) return at(GoOnlineStep.wrongPc);
        await prefs.setString(workspaceKey, ws);
        final uploaded = uploadApprovedFor(prefs, ws);
        return at(uploaded ? GoOnlineStep.connected : GoOnlineStep.upload, ws: ws);
      default:
        return at(GoOnlineStep.waitingApproval);
    }
  }

  /// The owner approved the totals after the first upload.
  /// The owner approved the totals after the first upload of the workspace
  /// this PC has now.
  Future<void> markUploadApproved() async {
    final prefs = await SharedPreferences.getInstance();
    final ws = prefs.getString(workspaceKey) ?? '';
    if (ws.isEmpty) throw StateError('No workspace to approve.');
    await prefs.setString(uploadApprovedKey, ws);
  }

  /// Forgets the online workspace on this PC (deleted online), keeping the
  /// login, so Go Online can start a new one.
  static Future<void> forgetWorkspace() async {
    final prefs = await SharedPreferences.getInstance();
    for (final k in [workspaceKey, uploadApprovedKey, _oldUploadApprovedKey]) {
      await prefs.remove(k);
    }
  }

  /// Signs out of the online account on this PC. The PC data is not touched.
  /// [keepUploadApproval] (Turn off Cloud): the workspace's first upload
  /// stays checked, so signing in again later goes straight to Connected.
  Future<void> signOut({bool keepUploadApproval = false}) async {
    await auth.signOut();
    final prefs = await SharedPreferences.getInstance();
    for (final k in [
      workspaceKey,
      if (!keepUploadApproval) uploadApprovedKey,
      _oldUploadApprovedKey,
      lastStepKey,
      detailsKey,
      linkSentKey,
      paidPlanKey,
      _deletedAccountKey,
    ]) {
      await prefs.remove(k);
    }
  }
}
// Authored by: Moazzam Samoo
