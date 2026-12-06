import 'package:flutter/material.dart';
import 'package:get/get.dart';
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
import '../widgets/cloud_pane.dart';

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
                      layoutBuilder: (current, previous) => Stack(
                          alignment: Alignment.topLeft, children: [...previous, if (current != null) current]),
                      transitionBuilder: (child, a) => FadeTransition(
                        opacity: a,
                        child: SlideTransition(
                          position: Tween(begin: const Offset(0.04, 0), end: Offset.zero).animate(a),
                          child: child,
                        ),
                      ),
                      child: KeyedSubtree(key: ValueKey(c.step.value), child: _StepBody(c.step.value)),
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
            boxShadow: active
                ? [BoxShadow(color: scheme.primary.withValues(alpha: 0.35), blurRadius: 10)]
                : const [],
          ),
          child: done
              ? Icon(Icons.check, size: 15, color: scheme.onPrimary)
              : Text('${i + 1}',
                  style: AppTypography.caption(color: active ? scheme.onPrimary : scheme.onSurface.withValues(alpha: 0.6))),
        ));
        if (i < steps.length - 1) {
          dots.add(Expanded(
            child: Container(
              height: 3,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(color: scheme.outline.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(2)),
              alignment: Alignment.centerLeft,
              child: AnimatedFractionallySizedBox(
                duration: d,
                curve: Curves.easeOut,
                widthFactor: i < current ? 1 : 0,
                child: Container(
                    decoration:
                        BoxDecoration(color: scheme.primary, borderRadius: BorderRadius.circular(2))),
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
          if (rejected) ...[
            _Note(c.reason.value.isEmpty ? 'No reason was given.' : c.reason.value, error: true),
            const SizedBox(height: AppSpacing.base),
            _para('You can choose again and send the request again.'),
          ] else
            _para('Every plan starts with ${c.trialDays.value} days free. We check every request by hand.'),
          Wrap(spacing: AppSpacing.md, runSpacing: AppSpacing.md, children: [
            _PlanCard(
              key: const Key('goOnline.plan.trial'),
              selected: c.choice.value == GoOnlineController.trialChoice,
              title: 'Free trial',
              subtitle: '${c.trialDays.value} days free',
              price: 'Rs. 0',
              lines: const ['Online copy of your showroom', '1 owner phone', 'No payment now'],
              badge: 'Start here',
              onTap: () => c.choose(GoOnlineController.trialChoice),
            ),
            if (offer != null)
              for (final p in offer.plans)
                _PlanCard(
                  key: Key('goOnline.plan.${p.id}'),
                  selected: c.choice.value == p.id,
                  title: p.name,
                  subtitle: CloudOffer.lengthLabel(p.days),
                  price: PriceFormatter.formatPKR(c.priceOf(p).toDouble()),
                  oldPrice: c.priceOf(p) != p.pricePkr ? PriceFormatter.formatPKR(p.pricePkr.toDouble()) : null,
                  lines: [
                    '${c.trialDays.value} days free first',
                    '${p.phones} owner phone${p.phones == 1 ? '' : 's'}',
                    if (c.priceOf(p) != p.pricePkr) 'Lifetime discount ${offer.lifetimeDiscountPercent}%',
                  ],
                  onTap: () => c.choose(p.id),
                ),
          ]),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            key: const Key('goOnline.requestTrial'),
            text: plan == null ? (rejected ? 'Send again' : 'Request free trial') : 'Continue with ${plan.name}',
            icon: Icons.send_outlined,
            isLoading: c.busy.value,
            onPressed: c.busy.value ? null : c.requestTrial,
          ),
        ],
      );
    });
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    super.key,
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.price,
    required this.lines,
    required this.onTap,
    this.oldPrice,
    this.badge,
  });
  final bool selected;
  final String title, subtitle, price;
  final String? oldPrice, badge;
  final List<String> lines;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          width: 180,
          padding: const EdgeInsets.all(AppSpacing.base),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
                color: selected ? scheme.primary : Theme.of(context).dividerColor, width: selected ? 2 : 1),
            color: selected ? scheme.primary.withValues(alpha: 0.07) : scheme.surface,
            boxShadow: selected
                ? [BoxShadow(color: scheme.primary.withValues(alpha: 0.18), blurRadius: 12, offset: const Offset(0, 4))]
                : const [],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(child: Text(title, style: AppTypography.bodyBold())),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off,
                      key: ValueKey(selected), size: 20, color: selected ? scheme.primary : scheme.outline),
                ),
              ]),
              Text(subtitle, style: AppTypography.caption()),
              const SizedBox(height: AppSpacing.sm),
              if (oldPrice != null)
                Text(oldPrice!, style: AppTypography.caption().copyWith(decoration: TextDecoration.lineThrough)),
              Text(price, style: AppTypography.h3().copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: AppSpacing.sm),
              for (final l in lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.check, size: 14, color: scheme.primary),
                    const SizedBox(width: 4),
                    Expanded(child: Text(l, style: AppTypography.caption())),
                  ]),
                ),
              if (badge != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Text(badge!, style: AppTypography.caption(color: scheme.primary)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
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
        _title(c.chosenPlan == null ? 'Free trial requested' : '${c.chosenPlan!.name} plan requested'),
        _waitingLine(Icons.hourglass_top_outlined, 'Waiting for approval. This page also checks by itself.'),
        _para('We check every request by hand, usually within a day. You can close this page and the app; '
            'come back to Go Online later to continue.'),
        Obx(() => Wrap(spacing: AppSpacing.md, runSpacing: AppSpacing.sm, children: [
              _checkNow(c, 'Check now'),
              _anotherAccount(c),
            ])),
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
