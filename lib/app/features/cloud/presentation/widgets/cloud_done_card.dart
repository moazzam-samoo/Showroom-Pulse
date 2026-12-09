import 'package:flutter/material.dart';
import 'package:tahir_showroom/app/core/constants/app_spacing.dart';
import 'package:tahir_showroom/app/core/constants/app_typography.dart';

/// The "done" screen after a payment request is sent: a large tick that
/// pops in once, a title, what happens next, and the owner's next actions.
class CloudDoneCard extends StatelessWidget {
  const CloudDoneCard({
    super.key,
    required this.title,
    required this.message,
    this.details,
    this.note,
    this.actions = const [],
  });

  final String title;
  final String message;

  /// A short line such as "TID 123 · Rs. 6,000".
  final String? details;
  final String? note;
  final List<Widget> actions;

  static const green = Color(0xFF22C55E);

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.6, end: 1),
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeOutBack,
                builder: (_, v, child) => Transform.scale(scale: v, child: child),
                child: Container(
                  key: const Key('cloud.doneTick'),
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: green.withValues(alpha: 0.12),
                    border: Border.all(color: green.withValues(alpha: 0.45), width: 2),
                  ),
                  child: Center(
                    child: Container(
                      width: 76,
                      height: 76,
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: green),
                      child: const Icon(Icons.check_rounded, color: Colors.white, size: 52),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(title, textAlign: TextAlign.center, style: AppTypography.h2()),
              const SizedBox(height: AppSpacing.sm),
              Text(message, textAlign: TextAlign.center, style: AppTypography.body()),
              if (details != null && details!.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: SelectableText(details!, style: AppTypography.bodyBold()),
                ),
              ],
              if (note != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(note!, textAlign: TextAlign.center, style: AppTypography.caption(color: muted)),
              ],
              if (actions.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.sm,
                  children: actions,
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
