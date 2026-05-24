import 'package:aloasta/config/app_config.dart';
import 'package:flutter/material.dart';

ThemeData buildAppTheme() {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: AppConfig.primaryColor,
    primary: AppConfig.primaryColor,
    surface: Colors.white,
  );

  return ThemeData(
    colorScheme: colorScheme,
    scaffoldBackgroundColor: Colors.white,
    useMaterial3: true,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    dividerColor: Colors.transparent,
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: AppConfig.primaryColor,
      linearTrackColor: AppConfig.primaryColor.withValues(alpha: 0.12),
    ),
  );
}
