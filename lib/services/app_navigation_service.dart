import 'package:flutter/material.dart';

class AppNavigationService {
  AppNavigationService({
    required this.defaultUrl,
  });

  final Uri defaultUrl;
  final navigatorKey = GlobalKey<NavigatorState>();
  final scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();
  final ValueNotifier<Uri?> pendingUrl = ValueNotifier(null);

  void openDefaultUrl() {
    openUrl(defaultUrl.toString());
  }

  void openUrl(String? url) {
    final target = Uri.tryParse(url ?? '') ?? defaultUrl;
    pendingUrl.value = null;
    pendingUrl.value = target;
  }

  void clearPendingUrl() {
    pendingUrl.value = null;
  }
}
