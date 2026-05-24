import 'package:aloasta/config/app_config.dart';
import 'package:aloasta/core/app_theme.dart';
import 'package:aloasta/features/webview/presentation/webview_shell_page.dart';
import 'package:aloasta/services/app_info_service.dart';
import 'package:aloasta/services/app_navigation_service.dart';
import 'package:aloasta/services/connectivity_service.dart';
import 'package:aloasta/services/mobile_device_registration_service.dart';
import 'package:aloasta/services/notification_service.dart';
import 'package:flutter/material.dart';

import '../features/downloads/download_service.dart';

class AppRoot extends StatelessWidget {
  const AppRoot({
    required this.appInfo,
    required this.connectivityService,
    required this.downloadService,
    required this.mobileDeviceRegistrationService,
    required this.navigationService,
    required this.notificationService,
    super.key,
  });

  final AppInfoService appInfo;
  final ConnectivityService connectivityService;
  final DownloadService downloadService;
  final MobileDeviceRegistrationService mobileDeviceRegistrationService;
  final AppNavigationService navigationService;
  final NotificationService notificationService;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConfig.appDisplayName,
      debugShowCheckedModeBanner: false,
      navigatorKey: navigationService.navigatorKey,
      scaffoldMessengerKey: navigationService.scaffoldMessengerKey,
      theme: buildAppTheme(),
      home: WebViewShellPage(
        appInfo: appInfo,
        connectivityService: connectivityService,
        downloadService: downloadService,
        mobileDeviceRegistrationService: mobileDeviceRegistrationService,
        navigationService: navigationService,
        notificationService: notificationService,
      ),
    );
  }
}
