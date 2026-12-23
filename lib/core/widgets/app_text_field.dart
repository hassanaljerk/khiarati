import 'package:flutter/material.dart';

import '../theme/app_palette.dart';

/// Borderless filled input from the approved design.
class AppTextField extends StatelessWidget {
  const AppTextField(
    this.hint, {
    super.key,
    this.lines = 1,
    this.ltr = false,
    this.onChanged,
    this.controller,
    this.keyboardType,
    this.textInputAction,
    this.autofocus = false,
  });

  final String hint;
  final int lines;
  final bool ltr;
  final ValueChanged<String>? onChanged;
  final TextEditingController? controller;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return TextField(
      controller: controller,
      maxLines: lines,
      onChanged: onChanged,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      autofocus: autofocus,
      textDirection: ltr ? TextDirection.ltr : null,
      style: TextStyle(color: palette.text, fontSize: 15, height: 1.5),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: palette.sub, fontSize: 15),
        filled: true,
        fillColor: palette.surface,
        contentPadding: const EdgeInsets.all(16),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: palette.primary, width: 2),
        ),
      ),
    );
  }
}
