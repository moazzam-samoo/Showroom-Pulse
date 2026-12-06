import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tahir_showroom/app/core/constants/app_spacing.dart';
import 'package:tahir_showroom/app/core/widgets/app_button.dart';

import '../../domain/cloud_offer.dart' show BillingPeriod;

/// What Settings → Cloud shows in its area: the Cloud card, or one of the
/// Cloud flows (Go Online, Pay / Renew, Pair a phone) in the same place,
/// like an onboarding, never as a separate page.
enum CloudPage { home, goOnline, pay, pair }

class CloudPane extends GetxController {
  CloudPane({
    required this.enter,
    required this.leave,
    required this.pageFor,
    required this.ensureVisible,
    this.onHome,
    this.ready,
    this.leaveDelay = const Duration(milliseconds: 400),
  });

  /// Gets the flow's controller ready (a pay page gets the chosen plan).
  final void Function(CloudPage page, String? planId, BillingPeriod? period) enter;

  /// Closes the flow's controller once its page has faded out.
  final void Function(CloudPage page) leave;

  /// The panel of a flow.
  final Widget Function(CloudPage page) pageFor;

  /// Brings Settings → Cloud to the front (from the Dashboard banner).
  final void Function() ensureVisible;

  /// Before a flow is built: makes its controller again when GetX removed
  /// it (Settings left for another screen and opened again).
  final void Function(CloudPage page)? ready;

  /// Back on the Cloud card (it reloads where Go Online is).
  final void Function()? onHome;
  final Duration leaveDelay;

  final page = CloudPage.home.obs;

  static void goOnline() => Get.find<CloudPane>().show(CloudPage.goOnline);
  static void pay([String? planId, BillingPeriod? period]) =>
      Get.find<CloudPane>().show(CloudPage.pay, planId: planId, period: period);
  static void pair() => Get.find<CloudPane>().show(CloudPage.pair);
  static void home() => Get.find<CloudPane>().show(CloudPage.home);

  void show(CloudPage next, {String? planId, BillingPeriod? period}) {
    final old = page.value;
    if (next != CloudPage.home) enter(next, planId, period);
    page.value = next;
    if (old != next && old != CloudPage.home) {
      // The old page is still fading out: close its controller afterwards,
      // unless the owner went straight back to it.
      Timer(leaveDelay, () {
        if (page.value != old) leave(old);
      });
    }
    if (next == CloudPage.home) onHome?.call();
    ensureVisible();
  }
}

/// The Cloud area: [home] or the open flow, sliding and fading between them.
class CloudPaneHost extends StatelessWidget {
  const CloudPaneHost({super.key, required this.home});
  final Widget home;

  @override
  Widget build(BuildContext context) {
    final pane = Get.find<CloudPane>();
    return Obx(() {
      final p = pane.page.value;
      return AnimatedSwitcher(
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
        child: KeyedSubtree(
          key: ValueKey(p),
          child: p == CloudPage.home
              ? home
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppButton(
                      key: const Key('cloud.back'),
                      text: 'Back to Cloud',
                      icon: Icons.arrow_back,
                      variant: AppButtonVariant.text,
                      onPressed: CloudPane.home,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _Flow(pane, p),
                  ],
                ),
        ),
      );
    });
  }
}

/// Builds a flow once its controller is there.
class _Flow extends StatelessWidget {
  const _Flow(this.pane, this.page);
  final CloudPane pane;
  final CloudPage page;

  @override
  Widget build(BuildContext context) {
    pane.ready?.call(page);
    return pane.pageFor(page);
  }
}
// Authored by: Moazzam Samoo
