import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:tahir_showroom/app/core/constants/app_radius.dart';
import 'package:tahir_showroom/app/core/constants/app_spacing.dart';
import 'package:tahir_showroom/app/core/constants/app_typography.dart';
import 'package:tahir_showroom/app/core/utils/price_formatter.dart';
import 'package:tahir_showroom/app/core/widgets/app_button.dart';
import 'package:tahir_showroom/app/core/widgets/app_text_field.dart';

import '../../domain/cloud_account.dart';
import '../../domain/cloud_offer.dart';
import '../../domain/cloud_totals.dart';
import '../../domain/cloud_upload.dart';
import '../controllers/go_online_controller.dart';
import '../controllers/upgrade_cloud_controller.dart';
import '../widgets/cloud_pane.dart';
import '../widgets/cloud_done_card.dart';
import '../widgets/cloud_plan_picker.dart';
import 'pay_view.dart';

/// Go Online as an onboarding: the step bar on top, the current step below
/// it, sliding from one step to the next. Fits the Cloud area of Settings.
class GoOnlinePanel extends StatelessWidget {
  const GoOnlinePanel({super.key});

  static const steps = ['Account', 'Verify email', 'Plan', 'Upload & check', 'Connected'];

  @override
  Widget build(BuildContext context) {
    final c = Get.find<GoOnlineController>();
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 860),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Obx(() => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _StepBar(c.stepperIndex),
                  const SizedBox(height: AppSpacing.lg),
                  if (c.offline.value) const _Banner(key: Key('goOnline.offline')),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    alignment: Alignment.topLeft,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      layoutBuilder: (current, previous) =>
                          Stack(alignment: Alignment.topLeft, children: [...previous, if (current != null) current]),
                      transitionBuilder: (child, a) => FadeTransition(
                        opacity: a,
                        child: SlideTransition(
                          position: Tween(begin: const Offset(0.04, 0), end: Offset.zero).animate(a),
                          child: child,
                        ),
                      ),
                      child: c.paying.value
                          ? const KeyedSubtree(key: ValueKey('pay'), child: _PayStep())
                          : KeyedSubtree(key: ValueKey(c.step.value), child: _StepBody(c.step.value)),
                    ),
                  ),
                  if (c.error.value.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.base),
                    _Note(c.error.value, error: true),
                  ],
                  if (c.info.value.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.base),
                    _Note(c.info.value),
                  ],
                ],
              )),
        ),
      ),
    );
  }
}

/// Numbered dots joined by lines that fill in as the owner moves on. When
/// narrow only the current step is named, with "Step n of 5".
class _StepBar extends StatelessWidget {
  const _StepBar(this.current);
  final int current;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const steps = GoOnlinePanel.steps;
    const d = Duration(milliseconds: 300);
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 560;
      final dots = <Widget>[];
      for (var i = 0; i < steps.length; i++) {
        final done = i < current, active = i == current;
        dots.add(AnimatedContainer(
          duration: d,
          curve: Curves.easeOut,
          width: active ? 30 : 26,
          height: active ? 30 : 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: done || active ? scheme.primary : Colors.transparent,
            border: Border.all(color: done || active ? scheme.primary : scheme.outline, width: 1.5),
            boxShadow: active ? [BoxShadow(color: scheme.primary.withValues(alpha: 0.35), blurRadius: 10)] : const [],
          ),
          child: done
              ? Icon(Icons.check, size: 15, color: scheme.onPrimary)
              : Text('${i + 1}',
                  style: AppTypography.caption(
                      color: active ? scheme.onPrimary : scheme.onSurface.withValues(alpha: 0.6))),
        ));
        if (i < steps.length - 1) {
          dots.add(Expanded(
            child: Container(
              height: 3,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              decoration:
                  BoxDecoration(color: scheme.outline.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(2)),
              alignment: Alignment.centerLeft,
              child: AnimatedFractionallySizedBox(
                duration: d,
                curve: Curves.easeOut,
                widthFactor: i < current ? 1 : 0,
                child:
                    Container(decoration: BoxDecoration(color: scheme.primary, borderRadius: BorderRadius.circular(2))),
              ),
            ),
          ));
        }
      }
      Widget label(int i) {
        final active = i == current;
        final color = i <= current ? scheme.primary : scheme.onSurface.withValues(alpha: 0.5);
        return Text(steps[i],
            textAlign: TextAlign.center,
            style: active ? AppTypography.bodyBold(color: color) : AppTypography.caption(color: color));
      }

      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: dots),
        const SizedBox(height: AppSpacing.sm),
        if (wide)
          Row(children: [
            for (var i = 0; i < steps.length; i++)
              Expanded(
                child: Align(
                  alignment: i == 0
                      ? Alignment.centerLeft
                      : i == steps.length - 1
                          ? Alignment.centerRight
                          : Alignment.center,
                  child: label(i),
                ),
              ),
          ])
        else
          Text('Step ${current + 1} of ${steps.length} · ${steps[current]}',
              style: AppTypography.bodyBold(color: scheme.primary)),
      ]);
    });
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
        GoOnlineStep.requestTrial || GoOnlineStep.rejected => const _PlanStep(),
        GoOnlineStep.waitingApproval => const _WaitingStep(),
        GoOnlineStep.upload => const _UploadStep(),
        GoOnlineStep.connected => const _ConnectedStep(),
      };
}

Widget _title(String text) =>
    Padding(padding: const EdgeInsets.only(bottom: AppSpacing.sm), child: Text(text, style: AppTypography.h2()));

Widget _para(String text) =>
    Padding(padding: const EdgeInsets.only(bottom: AppSpacing.base), child: Text(text, style: AppTypography.body()));

/// What the page is waiting for, with an icon (no endless spinner: the
/// page still checks quietly, and Check now asks at once).
Widget _waitingLine(IconData icon, String text) => Builder(
      builder: (context) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.base),
        child: Row(children: [
          Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(text, style: AppTypography.bodyMedium())),
        ]),
      ),
    );

Widget _checkNow(GoOnlineController c, String text) => AppButton(
      key: const Key('goOnline.checkNow'),
      text: text,
      icon: Icons.refresh,
      isLoading: c.checking.value,
      onPressed: c.checking.value || c.busy.value ? null : c.checkNow,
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

  /// Set once from [GoOnlineController.returning] (read a moment after the
  /// page opens): a returning owner gets Sign in with the email filled in.
  bool _returningApplied = false;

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
      c.signUp(OwnerDetails(showroom: showroom.text, owner: owner.text, phone: phone.text, email: email.text),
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
  Widget build(BuildContext context) => Obx(() {
        final back = c.returning.value;
        if (back != null && !_returningApplied) {
          _returningApplied = true;
          signIn = true;
          if (email.text.isEmpty) email.text = back.email;
        }
        return _build(context, back);
      });

  Widget _build(BuildContext context, RememberedPlan? back) {
    final welcome = signIn && back != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title(welcome
            ? 'Welcome back'
            : signIn
                ? 'Sign in'
                : 'Create your online account'),
        if (c.reason.value.isNotEmpty) _Note(c.reason.value),
        _para(welcome
            ? 'Sign in to turn Cloud on again. Your ${back.plan} plan and your online copy carry on; '
                'nothing is set up again.'
            : signIn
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
            _waitingLine(Icons.mark_email_unread_outlined,
                'After you click the link, press "I have verified" (this page also checks by itself).'),
            Wrap(spacing: AppSpacing.md, runSpacing: AppSpacing.sm, children: [
              _checkNow(c, 'I have verified'),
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

// ---- 3 Plan ----

/// The free trial and the paid plans as cards, as real apps show them. A
/// paid plan also starts with the free trial; it is paid for once the PC
/// is connected (or later in Settings → Cloud).
/// "2026-12-05" as "5 Dec 2026".
String _deletedOn(String iso) {
  final d = DateTime.tryParse(iso);
  return d == null ? iso : DateFormat('d MMM yyyy').format(d);
}

class _PlanStep extends StatelessWidget {
  const _PlanStep();

  @override
  Widget build(BuildContext context) {
    final c = Get.find<GoOnlineController>();
    return Obx(() {
      final rejected = c.step.value == GoOnlineStep.rejected;
      final offer = c.offer.value;
      final plan = c.chosenPlan;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title(rejected ? 'Your request was not approved' : 'Choose your plan'),
          if (!c.trialAllowed) ...[
            _Note('Your online copy was deleted on ${_deletedOn(c.copyDeletedOn.value)} because it was not paid. '
                'The data on this PC is safe. Choose a plan and pay to go online again: everything is uploaded again.'),
            const SizedBox(height: AppSpacing.base),
          ],
          if (rejected) ...[
            _Note(c.reason.value.isEmpty ? 'No reason was given.' : c.reason.value, error: true),
            const SizedBox(height: AppSpacing.base),
            _para('You can choose again and send the request again.'),
          ] else
            _para(plan == null
                ? '${c.trialDays.value} days free, no payment now. We check every request by hand.'
                : 'Pay for ${plan.name} (${c.shownPeriod.label}) first; then we check the payment and approve. '
                    'We check every request by hand.'),
          if (offer == null)
            CloudPlanPicker(
              offer: const CloudOffer(plans: []),
              period: c.period.value,
              onPeriod: c.choosePeriod,
              selected: c.choice.value,
              onSelect: c.choose,
              lifetime: c.lifetime,
              keyPrefix: 'goOnline',
              trialDays: c.trialAllowed ? c.trialDays.value : null,
            )
          else ...[
            CloudPlanPicker(
              offer: offer,
              period: c.period.value,
              onPeriod: c.choosePeriod,
              selected: c.choice.value,
              onSelect: c.choose,
              lifetime: c.lifetime,
              keyPrefix: 'goOnline',
              trialDays: c.trialAllowed ? c.trialDays.value : null,
            ),
            if (c.lifetime && offer.plans.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text('Lifetime license: ${offer.lifetimeDiscountPercent}% off every plan.',
                  style: AppTypography.caption(color: Colors.green.shade700)),
            ],
          ],
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            key: const Key('goOnline.requestTrial'),
            text: plan == null
                ? (rejected ? 'Send again' : 'Request free trial')
                : c.makePay != null
                    ? 'Continue to payment'
                    : 'Continue with ${plan.name}',
            icon: plan == null || c.makePay == null ? Icons.send_outlined : Icons.payments_outlined,
            isLoading: c.busy.value,
            onPressed: c.busy.value ? null : c.requestTrial,
          ),
        ],
      );
    });
  }
}

/// A paid plan is paid first: the Pay form inside the wizard. Its Send
/// sends the request with the payment.
class _PayStep extends StatelessWidget {
  const _PayStep();

  @override
  Widget build(BuildContext context) {
    final c = Get.find<GoOnlineController>();
    return Obx(() {
      final plan = c.chosenPlan;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppButton(
            key: const Key('goOnline.backToPlans'),
            text: 'Back to plans',
            icon: Icons.arrow_back,
            variant: AppButtonVariant.text,
            onPressed: c.cancelPayment,
          ),
          const SizedBox(height: AppSpacing.sm),
          _title(plan == null ? 'Pay for your plan' : 'Pay for ${plan.name}'),
          _para('Pay from your phone or bank, then send the transaction ID (TID) here. '
              'We check the payment and approve your showroom, usually within a day.'),
          const PayPanel(embedded: true),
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
    // All of it inside Obx: the plans arrive after the page is first built.
    return Obx(() {
      final paid = c.paidPlan.value;
      final plan = c.chosenPlan;
      final unpaid = paid.isEmpty && plan != null && c.makePay != null;
      if (paid.isNotEmpty) {
        return CloudDoneCard(
          title: 'Payment request sent',
          message: 'Your request has been sent. When we approve it, your $paid plan starts '
              'and your showroom goes online.',
          note: 'We check every payment by hand, usually within a day. This page checks by itself; '
              'you can also close it and the app, and come back to Go Online later.',
          actions: [_checkNow(c, 'Check now'), _anotherAccount(c)],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title(paid.isNotEmpty
              ? '$paid plan requested'
              : plan == null
                  ? 'Free trial requested'
                  : '${plan.name} plan chosen'),
          _waitingLine(
              Icons.hourglass_top_outlined,
              paid.isNotEmpty
                  ? 'Payment sent. We check it and approve your showroom; this page also checks by itself.'
                  : 'Waiting for approval. This page also checks by itself.'),
          if (unpaid)
            _para('Your request was sent as a free trial. To start ${plan.name} now, pay '
                '${PriceFormatter.formatPKR(c.priceOf(plan).toDouble())} and send the transaction ID.'),
          _para('We check every request by hand, usually within a day. You can close this page and the app; '
              'come back to Go Online later to continue.'),
          Wrap(spacing: AppSpacing.md, runSpacing: AppSpacing.sm, children: [
            if (unpaid)
              AppButton(
                key: const Key('goOnline.payNow'),
                text: 'Pay now',
                icon: Icons.payments_outlined,
                onPressed: c.startPayment,
              ),
            _checkNow(c, 'Check now'),
            _anotherAccount(c),
          ]),
        ],
      );
    });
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
    final pay = Get.find<GoOnlineController>().planToPay;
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
        if (pay != null)
          _para('You chose ${pay.name}. Your free days have started; pay now or later from Settings → Cloud.'),
        Wrap(spacing: AppSpacing.md, runSpacing: AppSpacing.sm, children: [
          if (pay != null)
            AppButton(
              key: const Key('goOnline.payNow'),
              text: 'Pay for ${pay.name}',
              icon: Icons.payments_outlined,
              onPressed: () => CloudPane.pay(pay.id),
            ),
          AppButton(
            key: const Key('goOnline.pairPhone'),
            text: 'Pair a phone',
            icon: Icons.qr_code_2,
            variant: pay == null ? AppButtonVariant.primary : AppButtonVariant.secondary,
            onPressed: CloudPane.pair,
          ),
          const AppButton(
            key: Key('goOnline.done'),
            text: 'Done',
            variant: AppButtonVariant.secondary,
            onPressed: CloudPane.home,
          ),
        ]),
      ],
    );
  }
}
// Authored by: Moazzam Samoo
