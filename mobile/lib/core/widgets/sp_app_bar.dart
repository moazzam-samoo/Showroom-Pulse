import 'package:flutter/material.dart';

import '../theme/sp_colors.dart';
import '../theme/sp_tokens.dart';
import '../theme/sp_typography.dart';

class SpAppBar extends StatelessWidget implements PreferredSizeWidget {
  const SpAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.subtitleWidget,
    this.showBack = false,
    this.onBack,
    this.actions,
  });

  final String title;
  final String? subtitle;
  final Widget? subtitleWidget;
  final bool showBack;
  final VoidCallback? onBack;
  final List<Widget>? actions;

  @override
  Size get preferredSize => const Size.fromHeight(SpTokens.appBarHeight + 12);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: SpColors.white,
        border: Border(
          bottom: BorderSide(color: SpColors.borderSubtle),
        ),
      ),
      child: AppBar(
        toolbarHeight: SpTokens.appBarHeight + 12,
        automaticallyImplyLeading: false,
        leading: showBack
            ? IconButton(
                onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back_rounded, size: 24),
                tooltip: 'Back',
              )
            : null,
        titleSpacing: showBack ? 4 : SpTokens.space16,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: SpTypography.headlineMd,
            ),
            if (subtitleWidget != null)
              subtitleWidget!
            else if (subtitle != null)
              Text(
                subtitle!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: SpTypography.labelSm,
              ),
          ],
        ),
        actions: actions,
      ),
    );
  }
}
// Authored by: Moazzam Samoo
