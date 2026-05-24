import 'package:flutter/services.dart';

class AppConfig {
  const AppConfig._();

  static const appDisplayName = 'Aloasta';
  static const supportEmail = 'support@kodia.com';
  static final Uri baseUri = Uri.parse('https://aloasta.teknoiq.com');
  static final Uri apiBaseUri = Uri.parse('https://apiasta.teknoiq.com/api/v1/');
  static const authBridgeHandlerName = 'aloastaAuthBridge';

  static const allowedDomains = <String>[
    'aloasta.teknoiq.com',
    'www.aloasta.teknoiq.com',
  ];

  static const primaryColor = Color(0xFF0B6E4F);
  static const splashBackgroundColor = Color(0xFFF7F9F8);

  static const supportedOrientations = <DeviceOrientation>[
    DeviceOrientation.portraitUp,
  ];

  static const featureFlags = AppFeatureFlags(
    enablePullToRefresh: true,
    enableDownloads: true,
    enablePushNotifications: false,
    enableDebugWebViewLogging: false,
  );

  static const firebase = FirebaseFeatureConfig(
    enabled: false,
    useFlutterFireGeneratedOptions: false,
  );

  static bool isAllowedUri(Uri uri) {
    final host = uri.host.toLowerCase();
    return allowedDomains.any(
      (domain) => host == domain || host.endsWith('.$domain'),
    );
  }

  static bool isHttpScheme(String? scheme) {
    return scheme == 'http' || scheme == 'https';
  }
}

class AppFeatureFlags {
  const AppFeatureFlags({
    required this.enablePullToRefresh,
    required this.enableDownloads,
    required this.enablePushNotifications,
    required this.enableDebugWebViewLogging,
  });

  final bool enablePullToRefresh;
  final bool enableDownloads;
  final bool enablePushNotifications;
  final bool enableDebugWebViewLogging;
}

class FirebaseFeatureConfig {
  const FirebaseFeatureConfig({
    required this.enabled,
    required this.useFlutterFireGeneratedOptions,
  });

  final bool enabled;
  final bool useFlutterFireGeneratedOptions;
}
