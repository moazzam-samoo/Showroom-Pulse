import 'package:flutter/material.dart';

import '../theme/sp_colors.dart';
import '../theme/sp_tokens.dart';
import '../theme/sp_typography.dart';

class SpSearchField extends StatelessWidget {
  const SpSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    this.onClear,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: SpTokens.fieldHeight),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        style: SpTypography.bodyMd,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: SpTypography.bodyMd.copyWith(color: SpColors.textSecondary),
          prefixIcon: const Icon(
            Icons.search_rounded,
            size: 22,
            color: SpColors.navy,
          ),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                    onClear?.call();
                  },
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: SpColors.navy,
                  ),
                ),
        ),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
