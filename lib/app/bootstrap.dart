import 'package:aloasta/app/app.dart';
import 'package:aloasta/config/app_config.dart';
import 'package:aloasta/features/downloads/download_service.dart';
import 'package:aloasta/services/app_info_service.dart';
import 'package:aloasta/services/app_navigation_service.dart';
import 'package:aloasta/services/connectivity_service.dart';
import 'package:aloasta/services/mobile_device_registration_service.dart';
import 'package:aloasta/services/notification_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations(AppConfig.supportedOrientations);
  await _configureSystemUi();
  await DownloadService.initializePlugin();

  final appInfo = await AppInfoService.create();
  final navigationService = AppNavigationService(defaultUrl: AppConfig.baseUri);
  final connectivityService = ConnectivityService();
  final downloadService = await DownloadService.create(appInfo: appInfo);
  final mobileDeviceRegistrationService = MobileDeviceRegistrationService(
    appInfo: appInfo,
  );
  final notificationService = NotificationService(
    navigationService: navigationService,
  );

  await notificationService.initialize();
  await mobileDeviceRegistrationService.initialize();

  runApp(
    AppRoot(
      appInfo: appInfo,
      connectivityService: connectivityService,
      downloadService: downloadService,
      mobileDeviceRegistrationService: mobileDeviceRegistrationService,
      navigationService: navigationService,
      notificationService: notificationService,
    ),
  );
}

Future<void> _configureSystemUi() async {
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
    ),
  );

  if (kDebugMode) {
    debugPrint('Bootstrapping ${AppConfig.appDisplayName}');
  }
}
