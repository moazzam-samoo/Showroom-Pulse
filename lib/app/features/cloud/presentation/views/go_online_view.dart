import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tahir_showroom/app/core/constants/app_radius.dart';
import 'package:tahir_showroom/app/core/constants/app_spacing.dart';
import 'package:tahir_showroom/app/core/constants/app_typography.dart';
import 'package:tahir_showroom/app/core/utils/price_formatter.dart';
import 'package:tahir_showroom/app/core/widgets/app_button.dart';
import 'package:tahir_showroom/app/core/widgets/app_text_field.dart';

import '../../domain/cloud_account.dart';
import '../../domain/cloud_totals.dart';
import '../../domain/cloud_upload.dart';
import '../controllers/go_online_controller.dart';
import 'pair_phone_view.dart';

/// Screen 2, the Go Online wizard (plan §4.6, W2), as a page.
class GoOnlineView extends StatelessWidget {
  const GoOnlineView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Go Online'),
        leading: IconButton(
          tooltip: 'Close',
          icon: const Icon(Icons.close),
          onPressed: () => Get.offNamed('/settings'),
        ),
      ),
      body: const SingleChildScrollView(
        padding: EdgeInsets.all(AppSpacing.lg),
        child: GoOnlinePanel(),
      ),
    );
  }
}

/// The stepper on the left and the current step on the right.
class GoOnlinePanel extends StatelessWidget {
  const GoOnlinePanel({super.key});

  static const steps = ['Account', 'Verify email', 'Free trial', 'Upload & check', 'Connected'];

  @override
  Widget build(BuildContext context) {
    final c = Get.find<GoOnlineController>();
    return Obx(() {
      final current = c.stepperIndex;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 200,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [for (var i = 0; i < steps.length; i++) _StepperItem(i, steps[i], current)],
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Align(
              alignment: Alignment.topLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (c.offline.value) const _Banner(key: Key('goOnline.offline')),
                        _StepBody(c.step.value),
                        if (c.error.value.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.base),
                          _Note(c.error.value, error: true),
                        ],
                        if (c.info.value.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.base),
                          _Note(c.info.value),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    });
  }
}

class _StepperItem extends StatelessWidget {
  const _StepperItem(this.index, this.label, this.current);
  final int index;
  final String label;
  final int current;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final done = index < current;
    final active = index == current;
    final color = active || done ? scheme.primary : scheme.onSurface.withValues(alpha: 0.4);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          CircleAvatar(
            radius: 13,
            backgroundColor: active || done ? scheme.primary : Colors.transparent,
            foregroundColor: scheme.onPrimary,
            child: done
                ? const Icon(Icons.check, size: 15)
                : Text('${index + 1}',
                    style: AppTypography.caption(color: active ? scheme.onPrimary : color)),
          ),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(label,
                style: active ? AppTypography.bodyBold(color: color) : AppTypography.body(color: color)),
          ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.only(bottom: AppSpacing.base),
        child: _Note('You are offline. This is the last step we know; it updates when the internet is back.',
            icon: Icons.wifi_off),
      );
}

/// A tinted box with a message.
class _Note extends StatelessWidget {
  const _Note(this.text, {this.error = false, this.icon});
  final String text;
  final bool error;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = error ? scheme.error : scheme.primary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon ?? (error ? Icons.error_outline : Icons.info_outline), size: 18, color: color),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(text, style: AppTypography.body())),
        ],
      ),
    );
  }
}

class _StepBody extends StatelessWidget {
  const _StepBody(this.step);
  final GoOnlineStep step;

  @override
  Widget build(BuildContext context) => switch (step) {
        GoOnlineStep.account => const _AccountStep(),
        GoOnlineStep.wrongPc => const _WrongPcStep(),
        GoOnlineStep.verifyEmail => const _VerifyStep(),
        GoOnlineStep.requestTrial || GoOnlineStep.rejected => const _TrialStep(),
        GoOnlineStep.waitingApproval => const _WaitingStep(),
        GoOnlineStep.upload => const _UploadStep(),
        GoOnlineStep.connected => const _ConnectedStep(),
      };
}

Widget _title(String text) =>
    Padding(padding: const EdgeInsets.only(bottom: AppSpacing.sm), child: Text(text, style: AppTypography.h2()));

Widget _para(String text) =>
    Padding(padding: const EdgeInsets.only(bottom: AppSpacing.base), child: Text(text, style: AppTypography.body()));

Widget _waitingLine(String text) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.base),
      child: Row(children: [
        const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: Text(text, style: AppTypography.bodyMedium())),
      ]),
    );

Widget _anotherAccount(GoOnlineController c) => AppButton(
      key: const Key('goOnline.anotherAccount'),
      text: 'Use another account',
      variant: AppButtonVariant.text,
      onPressed: c.busy.value ? null : c.useAnotherAccount,
    );

// ---- 1 Account ----

class _AccountStep extends StatefulWidget {
  const _AccountStep();

  @override
  State<_AccountStep> createState() => _AccountStepState();
}

class _AccountStepState extends State<_AccountStep> {
  final c = Get.find<GoOnlineController>();
  late final showroom = TextEditingController(text: c.fallbackDetails?.showroom ?? '');
  late final owner = TextEditingController(text: c.fallbackDetails?.owner ?? '');
  late final phone = TextEditingController(text: c.fallbackDetails?.phone ?? '');
  final email = TextEditingController();
  final password = TextEditingController();
  bool signIn = false;
  bool hide = true;

  @override
  void dispose() {
    for (final t in [showroom, owner, phone, email, password]) {
      t.dispose();
    }
    super.dispose();
  }

  void _submit() {
    if (signIn) {
      c.signIn(email.text, password.text);
    } else {
      c.signUp(
          OwnerDetails(showroom: showroom.text, owner: owner.text, phone: phone.text, email: email.text),
          password.text);
    }
  }

  Widget _field(String key, String label, TextEditingController t,
          {IconData? icon, TextInputType? type, bool secret = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: AppTextField(
          key: Key('goOnline.$key'),
          label: label,
          controller: t,
          prefixIcon: icon,
          keyboardType: type,
          obscureText: secret && hide,
          suffixIcon: secret ? (hide ? Icons.visibility : Icons.visibility_off) : null,
          onSuffixTap: secret ? () => setState(() => hide = !hide) : null,
          onSubmitted: secret ? (_) => _submit() : null,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title(signIn ? 'Sign in' : 'Create your online account'),
        _para(signIn
            ? 'Sign in with the email and password of your online account.'
            : 'Your data stays on this PC and keeps working offline. The online copy lets you see it on your phone.'),
        if (!signIn) ...[
          _field('showroom', 'Showroom name', showroom, icon: Icons.storefront),
          _field('owner', "Owner's name", owner, icon: Icons.person_outline),
          _field('phone', 'Phone', phone, icon: Icons.phone_outlined, type: TextInputType.phone),
        ],
        _field('email', 'Email', email, icon: Icons.email_outlined, type: TextInputType.emailAddress),
        _field('password', signIn ? 'Password' : 'Password (at least ${CloudAccount.minPasswordLength} characters)',
            password,
            icon: Icons.lock_outline, secret: true),
        const SizedBox(height: AppSpacing.sm),
        Obx(() => Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                AppButton(
                  key: Key(signIn ? 'goOnline.signIn' : 'goOnline.createAccount'),
                  text: signIn ? 'Sign in' : 'Create account',
                  isLoading: c.busy.value,
                  onPressed: c.busy.value ? null : _submit,
                ),
                AppButton(
                  key: Key(signIn ? 'goOnline.toSignUp' : 'goOnline.toSignIn'),
                  text: signIn ? 'New here? Create an account' : 'Already have an account? Sign in',
                  variant: AppButtonVariant.text,
                  onPressed: () => setState(() {
                    signIn = !signIn;
                    c.error.value = '';
                  }),
                ),
              ],
            )),
      ],
    );
  }
}

class _WrongPcStep extends StatelessWidget {
  const _WrongPcStep();

  @override
  Widget build(BuildContext context) {
    final c = Get.find<GoOnlineController>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title('This account belongs to another PC'),
        _para('The online account ${c.email.value} was approved for another computer. '
            'Sign in with this PC\'s account, or contact your provider to move it here.'),
        Obx(() => _anotherAccount(c)),
      ],
    );
  }
}

// ---- 2 Verify email ----

class _VerifyStep extends StatelessWidget {
  const _VerifyStep();

  @override
  Widget build(BuildContext context) {
    final c = Get.find<GoOnlineController>();
    return Obx(() => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _title('Verify your email'),
            _para('We sent a link to ${c.email.value}. Open your email and click the link '
                '(look in Spam if it is not there).'),
            _waitingLine('Waiting for the click. This page moves on by itself.'),
            Wrap(spacing: AppSpacing.md, runSpacing: AppSpacing.sm, children: [
              AppButton(
                key: const Key('goOnline.sendAgain'),
                text: 'Send again',
                icon: Icons.refresh,
                variant: AppButtonVariant.secondary,
                isLoading: c.busy.value,
                onPressed: c.busy.value ? null : c.sendLinkAgain,
              ),
              _anotherAccount(c),
            ]),
          ],
        ));
  }
}

// ---- 3 Free trial ----

class _TrialStep extends StatelessWidget {
  const _TrialStep();

  @override
  Widget build(BuildContext context) {
    final c = Get.find<GoOnlineController>();
    return Obx(() {
      final rejected = c.step.value == GoOnlineStep.rejected;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title(rejected ? 'Your request was not approved' : 'Free trial'),
          if (rejected) ...[
            _Note(c.reason.value.isEmpty ? 'No reason was given.' : c.reason.value, error: true),
            const SizedBox(height: AppSpacing.base),
            _para('You can send the request again.'),
          ] else
            _para('${c.trialDays.value} days free: the online copy of your showroom and the phone app. '
                'We check every request by hand.'),
          AppButton(
            key: const Key('goOnline.requestTrial'),
            text: rejected ? 'Send again' : 'Request free trial',
            icon: Icons.send_outlined,
            isLoading: c.busy.value,
            onPressed: c.busy.value ? null : c.requestTrial,
          ),
        ],
      );
    });
  }
}

class _WaitingStep extends StatelessWidget {
  const _WaitingStep();

  @override
  Widget build(BuildContext context) {
    final c = Get.find<GoOnlineController>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title('Free trial requested'),
        _waitingLine('Waiting for approval. This page moves on by itself.'),
        _para('We check every request by hand, usually within a day. You can close this page and the app; '
            'come back to Go Online later to continue.'),
        Obx(() => _anotherAccount(c)),
      ],
    );
  }
}

// ---- 4 Upload & check ----

class _UploadStep extends StatelessWidget {
  const _UploadStep();

  static String _stage(UploadStage? s) => switch (s) {
        UploadStage.backup => 'Saving a backup of this PC first…',
        UploadStage.checking => 'Reading the online copy back to check it…',
        _ => 'Uploading your data…',
      };

  @override
  Widget build(BuildContext context) {
    final c = Get.find<GoOnlineController>();
    return Obx(() {
      final result = c.uploadResult.value;
      final rows = result?.rows ?? const <TotalsRow>[];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title('Upload & check'),
          if (result == null && !c.uploading.value)
            _para('Your free trial is approved. First a backup of this PC is saved, then your data is copied '
                'online and read back so you can check the totals. Nothing on this PC is changed.'),
          if (c.uploading.value) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: AppSpacing.sm),
            _para(_stage(c.uploadStage.value)),
          ],
          if (result?.backupPath != null) _para('Backup saved: ${result!.backupPath}'),
          if (rows.isNotEmpty) ...[
            _para('Check that the online copy matches this PC:'),
            _TotalsTable(rows),
            const SizedBox(height: AppSpacing.base),
          ],
          if (c.uploadError.value.isNotEmpty) ...[
            _Note(c.uploadError.value, error: true),
            const SizedBox(height: AppSpacing.base),
          ],
          if (!c.uploading.value)
            Wrap(spacing: AppSpacing.md, runSpacing: AppSpacing.sm, children: [
              if (result == null)
                AppButton(
                  key: const Key('goOnline.startUpload'),
                  text: 'Start upload',
                  icon: Icons.cloud_upload_outlined,
                  onPressed: c.startUpload,
                )
              else ...[
                if (rows.isNotEmpty)
                  AppButton(
                    key: const Key('goOnline.approve'),
                    text: 'Approve',
                    icon: Icons.check,
                    onPressed: c.canApprove ? c.approveTotals : null,
                  ),
                if (c.heldAfterRestore)
                  AppButton(
                    key: const Key('goOnline.sendRestored'),
                    text: 'Send this data',
                    icon: Icons.cloud_upload_outlined,
                    onPressed: c.sendRestoredData,
                  ),
                if (c.uploadError.value.isNotEmpty && !c.heldAfterRestore)
                  AppButton(
                    key: const Key('goOnline.retry'),
                    text: 'Retry',
                    icon: Icons.refresh,
                    variant: AppButtonVariant.secondary,
                    onPressed: c.startUpload,
                  ),
              ],
            ]),
        ],
      );
    });
  }
}

class _TotalsTable extends StatelessWidget {
  const _TotalsTable(this.rows);
  final List<TotalsRow> rows;

  static String _value(TotalsRow r, int v) => r.money ? PriceFormatter.formatPKR(v / 100) : '$v';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget cell(String t, {bool bold = false, TextAlign align = TextAlign.left}) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.sm),
          child: Text(t, textAlign: align, style: bold ? AppTypography.tableHeader() : AppTypography.tableCell()),
        );
    return Table(
      columnWidths: const {
        0: FlexColumnWidth(3),
        1: FlexColumnWidth(2),
        2: FlexColumnWidth(2),
        3: FixedColumnWidth(36),
      },
      border: TableBorder(horizontalInside: BorderSide(color: scheme.outlineVariant)),
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(children: [
          cell('Item', bold: true),
          cell('This PC', bold: true, align: TextAlign.right),
          cell('Online', bold: true, align: TextAlign.right),
          const SizedBox(),
        ]),
        for (final r in rows)
          TableRow(children: [
            cell(r.label),
            cell(_value(r, r.pc), align: TextAlign.right),
            cell(_value(r, r.cloud), align: TextAlign.right),
            Icon(r.matches ? Icons.check_circle : Icons.cancel,
                size: 18, color: r.matches ? Colors.green : scheme.error),
          ]),
      ],
    );
  }
}

// ---- 5 Connected ----

class _ConnectedStep extends StatelessWidget {
  const _ConnectedStep();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          const Icon(Icons.cloud_done, color: Colors.green, size: 32),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: _title('Your showroom is online')),
        ]),
        _para('Your data is copied online and keeps working offline on this PC. '
            'Pair your phone to see the showroom on it.'),
        Wrap(spacing: AppSpacing.md, runSpacing: AppSpacing.sm, children: [
          const AppButton(
            key: Key('goOnline.pairPhone'),
            text: 'Pair a phone',
            icon: Icons.qr_code_2,
            onPressed: PairPhoneView.open,
          ),
          AppButton(
            key: const Key('goOnline.done'),
            text: 'Done',
            variant: AppButtonVariant.secondary,
            onPressed: () => Get.offNamed('/settings'),
          ),
        ]),
      ],
    );
  }
}
// Authored by: Moazzam Samoo
