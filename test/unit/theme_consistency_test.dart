import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/core/theme/app_theme.dart';

void main() {
  test('light and dark themes keep the custom non-M3 system and font', () {
    final ThemeData light = AppTheme.light();
    final ThemeData dark = AppTheme.dark();

    expect(AppTheme.fontFamily, 'IBMPlexSansArabic');
    expect(light.useMaterial3, isFalse);
    expect(dark.useMaterial3, isFalse);
    expect(light.textTheme.bodyMedium?.fontFamily, AppTheme.fontFamily);
    expect(dark.textTheme.bodyMedium?.fontFamily, AppTheme.fontFamily);
    expect(light.brightness, Brightness.light);
    expect(dark.brightness, Brightness.dark);
    expect(light.colorScheme.primary, AppTheme.seed);
    expect(light.colorScheme.tertiary, AppTheme.accent);
    expect(light.snackBarTheme.behavior, SnackBarBehavior.floating);
    expect(dark.snackBarTheme.behavior, SnackBarBehavior.floating);
  });
}
