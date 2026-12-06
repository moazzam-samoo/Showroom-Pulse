import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/sp_colors.dart';
import '../theme/sp_tokens.dart';
import '../theme/sp_typography.dart';

class SpLabeledField extends StatefulWidget {
  const SpLabeledField({
    super.key,
    required this.label,
    required this.controller,
    this.hintText,
    this.errorText,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.inputFormatters,
    this.onChanged,
    this.onSubmitted,
    this.enabled = true,
  });

  final String label;
  final TextEditingController controller;
  final String? hintText;
  final String? errorText;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool enabled;

  @override
  State<SpLabeledField> createState() => _SpLabeledFieldState();
}

class _SpLabeledFieldState extends State<SpLabeledField> {
  late bool _obscured = widget.obscureText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(widget.label, style: SpTypography.bodyStrong),
        const SizedBox(height: SpTokens.space8),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: SpTokens.fieldHeight),
          child: TextField(
            controller: widget.controller,
            enabled: widget.enabled,
            obscureText: widget.obscureText && _obscured,
            keyboardType: widget.keyboardType,
            textInputAction: widget.textInputAction,
            inputFormatters: widget.inputFormatters,
            onChanged: widget.onChanged,
            onSubmitted: widget.onSubmitted,
            style: SpTypography.bodyMd,
            decoration: InputDecoration(
              hintText: widget.hintText,
              hintStyle:
                  SpTypography.bodyMd.copyWith(color: SpColors.textSecondary),
              errorText: widget.errorText,
              errorMaxLines: 2,
              suffixIcon: widget.obscureText
                  ? IconButton(
                      tooltip: _obscured ? 'Show password' : 'Hide password',
                      onPressed: () => setState(() => _obscured = !_obscured),
                      icon: Icon(
                        _obscured
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        color: SpColors.navy,
                        size: 22,
                      ),
                    )
                  : null,
            ),
          ),
        ),
      ],
    );
  }
}
// Authored by: Moazzam Samoo
