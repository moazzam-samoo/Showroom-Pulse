import 'package:flutter/material.dart';
import 'package:tahir_showroom/app/core/constants/app_radius.dart';
import 'package:tahir_showroom/app/core/constants/app_spacing.dart';
import 'package:tahir_showroom/app/core/constants/app_typography.dart';

/// One selectable plan (the free trial or a paid plan), as on the Upgrade
/// card and in Go Online: a tap selects it, with a soft animation.
class CloudPlanCard extends StatelessWidget {
  const CloudPlanCard({
    super.key,
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.price,
    required this.lines,
    required this.onTap,
    this.oldPrice,
    this.badge,
    this.note,
  });

  /// A line under the price, such as "Rs 27,250 today, Rs 750 credit".
  final String? note;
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
            border:
                Border.all(color: selected ? scheme.primary : Theme.of(context).dividerColor, width: selected ? 2 : 1),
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
              if (note != null) Text(note!, style: AppTypography.caption(color: scheme.primary)),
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
// Authored by: Moazzam Samoo
