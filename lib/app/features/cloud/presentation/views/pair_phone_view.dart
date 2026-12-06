import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:tahir_showroom/app/core/constants/app_radius.dart';
import 'package:tahir_showroom/app/core/constants/app_spacing.dart';
import 'package:tahir_showroom/app/core/constants/app_typography.dart';
import 'package:tahir_showroom/app/core/widgets/app_button.dart';

import '../controllers/pair_phone_controller.dart';

/// Screen 4, Pair a phone (plan §4.6, W3), as a page.
class PairPhoneView extends StatelessWidget {
  const PairPhoneView({super.key});

  static const route = '/cloud/pair';

  static void open() => Get.toNamed(route);

  @override
  Widget build(BuildContext context) {
    void back() => Navigator.of(context).canPop() ? Get.back() : Get.offNamed('/settings');
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pair a phone'),
        leading: IconButton(tooltip: 'Back', icon: const Icon(Icons.arrow_back), onPressed: back),
      ),
      body: const SingleChildScrollView(
        padding: EdgeInsets.all(AppSpacing.lg),
        child: Align(alignment: Alignment.topLeft, child: PairPhonePanel()),
      ),
    );
  }
}

class PairPhonePanel extends StatelessWidget {
  const PairPhonePanel({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<PairPhoneController>();
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 720),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Obx(() => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Pair a phone', style: AppTypography.h3()),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Your phone shows this showroom read only: stock, installments, customers and reports.',
                    style: AppTypography.bodyMedium(),
                  ),
                  const SizedBox(height: AppSpacing.base),
                  switch (c.stage.value) {
                    PairStage.creating => const Center(child: CircularProgressIndicator()),
                    PairStage.waiting => _Waiting(c),
                    PairStage.requested => _Requested(c),
                    PairStage.paired => _Result(
                        key: const Key('pair.paired'),
                        icon: Icons.check_circle,
                        color: Colors.green,
                        title: '${c.phoneName.value} is paired',
                        text: 'It can now see this showroom. You can remove it any time in Settings → Cloud.',
                        action: AppButton(key: const Key('pair.done'), text: 'Done', onPressed: () => Get.back()),
                      ),
                    PairStage.denied => _Result(
                        icon: Icons.block,
                        color: Theme.of(context).colorScheme.error,
                        title: 'Not allowed',
                        text: 'The phone was not added.',
                        action: _newCode(c),
                      ),
                    PairStage.expired => _Result(
                        icon: Icons.timer_off_outlined,
                        color: Colors.orange.shade700,
                        title: 'This code has expired',
                        text: 'Make a new one and scan it within 10 minutes.',
                        action: _newCode(c),
                      ),
                    PairStage.full => _Result(
                        icon: Icons.smartphone,
                        color: Colors.orange.shade700,
                        title: 'No more phones on this plan',
                        text: c.message.value,
                        action: AppButton(
                            key: const Key('pair.back'),
                            text: 'Back',
                            variant: AppButtonVariant.secondary,
                            onPressed: () => Get.back()),
                      ),
                    PairStage.error => _Result(
                        icon: Icons.error_outline,
                        color: Theme.of(context).colorScheme.error,
                        title: 'Pairing did not start',
                        text: c.message.value,
                        action: AppButton(key: const Key('pair.retry'), text: 'Try again', onPressed: c.start),
                      ),
                  },
                ],
              )),
        ),
      ),
    );
  }

  static Widget _newCode(PairPhoneController c) =>
      AppButton(key: const Key('pair.newCode'), text: 'New code', icon: Icons.refresh, onPressed: c.newCode);
}

class _Waiting extends StatelessWidget {
  const _Waiting(this.c);
  final PairPhoneController c;

  @override
  Widget build(BuildContext context) => Obx(() => _build(context));

  Widget _build(BuildContext context) {
    final code = c.code.value;
    final steps = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('On your phone', style: AppTypography.bodyBold()),
        const SizedBox(height: AppSpacing.xs),
        Text('1. Open the Showroom Pulse app.', style: AppTypography.body()),
        Text('2. Tap Enter Pairing Code.', style: AppTypography.body()),
        Text('3. Tap Scan QR and point the camera here, or type the code.', style: AppTypography.body()),
        const SizedBox(height: AppSpacing.base),
        Text('Code', style: AppTypography.caption()),
        SelectableText(
          '${code.substring(0, 3)} ${code.substring(3)}',
          key: const Key('pair.code'),
          style: AppTypography.h1().copyWith(letterSpacing: 4),
        ),
        // Its own Obx: the panel's Obx does not see what this widget reads.
        Obx(() => Text('Valid for ${c.countdown}',
            key: const Key('pair.countdown'), style: AppTypography.bodyMedium())),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'You will be asked to allow the phone here before it can see anything.',
          style: AppTypography.caption(),
        ),
        const SizedBox(height: AppSpacing.sm),
        PairPhonePanel._newCode(c),
      ],
    );
    final qr = Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: QrImageView(data: c.qrText, size: 200, backgroundColor: Colors.white),
    );
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth >= 520
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              qr,
              const SizedBox(width: AppSpacing.lg),
              Expanded(child: steps),
            ])
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              qr,
              const SizedBox(height: AppSpacing.base),
              steps,
            ]),
    );
  }
}

class _Requested extends StatelessWidget {
  const _Requested(this.c);
  final PairPhoneController c;

  @override
  Widget build(BuildContext context) => Obx(() => _build(context));

  Widget _build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.smartphone),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: Text('"${c.phoneName.value}" wants to join', style: AppTypography.bodyBold())),
          ]),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Allow it only if this is your phone and you just scanned or typed the code.',
            style: AppTypography.body(),
          ),
          const SizedBox(height: AppSpacing.base),
          Wrap(spacing: AppSpacing.md, runSpacing: AppSpacing.sm, children: [
            AppButton(
              key: const Key('pair.allow'),
              text: 'Allow',
              icon: Icons.check,
              isLoading: c.busy.value,
              onPressed: c.busy.value ? null : c.allow,
            ),
            AppButton(
              key: const Key('pair.deny'),
              text: 'Deny',
              variant: AppButtonVariant.secondary,
              onPressed: c.busy.value ? null : c.deny,
            ),
          ]),
        ],
      ),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.text,
    required this.action,
  });
  final IconData icon;
  final Color color;
  final String title;
  final String text;
  final Widget action;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: Text(title, style: AppTypography.bodyBold())),
          ]),
          const SizedBox(height: AppSpacing.sm),
          Text(text, style: AppTypography.body()),
          const SizedBox(height: AppSpacing.base),
          action,
        ],
      );
}
// Authored by: Moazzam Samoo
