import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tahir_showroom/app/core/constants/app_radius.dart';
import 'package:tahir_showroom/app/core/constants/app_spacing.dart';
import 'package:tahir_showroom/app/core/constants/app_typography.dart';
import 'package:tahir_showroom/app/core/widgets/app_button.dart';

import '../../domain/cloud_status_service.dart';
import '../../domain/cloud_subscription.dart';
import '../controllers/cloud_subscription_controller.dart';
import '../bindings/cloud_pane_binding.dart';
import 'cloud_pane.dart';

/// "Trial: N days left", "Sync stopped. Pay within N days…" (plan §4.6).
/// Shows nothing when the PC is not online or there is nothing to say.
class CloudBanner extends StatelessWidget {
  const CloudBanner({super.key});

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<CloudStatusService>()) return const SizedBox.shrink();
    final service = Get.find<CloudStatusService>();
    return Obx(() {
      service.subscription.value; // rebuild on change
      final s = service.status;
      final text = s?.banner;
      if (s == null || text == null) return const SizedBox.shrink();
      final scheme = Theme.of(context).colorScheme;
      final color = switch (s.severity) {
        BannerSeverity.info => scheme.primary,
        BannerSeverity.warning => Colors.orange.shade700,
        BannerSeverity.error => scheme.error,
      };
      final pay = Get.isRegistered<CloudSubscriptionController>()
          ? Get.find<CloudSubscriptionController>().onPay
          : () => ensureCloudPane().show(CloudPage.pay);
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: AppSpacing.base),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base, vertical: AppSpacing.sm),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        child: Row(children: [
          Icon(s.severity == BannerSeverity.error ? Icons.cloud_off : Icons.cloud_outlined, color: color, size: 20),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(text, style: AppTypography.bodyMedium())),
          if (s.canPay && pay != null) ...[
            const SizedBox(width: AppSpacing.sm),
            AppButton(
              key: const Key('cloud.bannerPay'),
              text: s.kind == CloudPlanKind.active || s.kind == CloudPlanKind.grace || s.kind == CloudPlanKind.expired
                  ? 'Renew'
                  : 'Pay now',
              variant: AppButtonVariant.secondary,
              onPressed: pay,
            ),
          ],
        ]),
      );
    });
  }
}
// Authored by: Moazzam Samoo
