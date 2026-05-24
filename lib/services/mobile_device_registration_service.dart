import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:aloasta/config/app_config.dart';
import 'package:aloasta/services/app_info_service.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class MobileDeviceRegistrationService {
  MobileDeviceRegistrationService({
    required AppInfoService appInfo,
  }) : _appInfo = appInfo;

  final AppInfoService _appInfo;
  final DeviceInfoPlugin _deviceInfo = DeviceInfoPlugin();

  static const _deviceIdKey = 'mobile_device_id';
  static const _authTokenKey = 'mobile_api_auth_token';

  SharedPreferences? _preferences;
  String? _authToken;

  Future<void> initialize() async {
    _preferences = await SharedPreferences.getInstance();
    _authToken = _preferences?.getString(_authTokenKey);
    await _ensureDeviceId();

    if (AppConfig.firebase.enabled &&
        AppConfig.featureFlags.enablePushNotifications) {
      FirebaseMessaging.instance.onTokenRefresh.listen((_) {
        final authToken = _authToken;
        if (authToken == null || authToken.isEmpty) {
          return;
        }

        registerAuthenticatedDevice(authToken);
      });
    }
  }

  Future<void> registerAuthenticatedDevice(String authToken) async {
    _authToken = authToken;
    await _preferences?.setString(_authTokenKey, authToken);
    await _post(
      endpoint: 'devices/register',
      body: await _buildPayload(notificationEnabled: true),
      authToken: authToken,
    );
  }

  Future<void> unregisterDevice() async {
    final authToken = _authToken;
    if (authToken == null || authToken.isEmpty) {
      return;
    }

    final payload = await _buildPayload(notificationEnabled: false);

    await _post(
      endpoint: 'devices/unregister',
      body: {
        'platform': payload['platform'],
        'device_id': payload['device_id'],
        'push_token': payload['push_token'],
        'token_type': payload['token_type'],
      },
      authToken: authToken,
    );

    _authToken = null;
    await _preferences?.remove(_authTokenKey);
  }

  Future<Map<String, dynamic>> _buildPayload({
    required bool notificationEnabled,
  }) async {
    final deviceId = await _ensureDeviceId();
    final locale = PlatformDispatcher.instance.locales.isNotEmpty
        ? PlatformDispatcher.instance.locales.first.toLanguageTag()
        : null;
    final pushToken = await _resolvePushToken();
    final platform = Platform.isIOS ? 'ios' : 'android';
    final deviceInfo = await _resolveDeviceInfo();

    return {
      'platform': platform,
      'device_type': 'mobile',
      'device_id': deviceId,
      'device_name': deviceInfo.deviceName,
      'device_model': deviceInfo.deviceModel,
      'os_name': deviceInfo.osName,
      'os_version': deviceInfo.osVersion,
      'app_version': '${_appInfo.version}+${_appInfo.buildNumber}',
      'push_token': pushToken,
      'token_type': 'fcm',
      'notification_enabled': notificationEnabled && pushToken != null,
      'locale': locale,
      'timezone': DateTime.now().timeZoneName,
    };
  }

  Future<void> _post({
    required String endpoint,
    required Map<String, dynamic> body,
    required String authToken,
  }) async {
    try {
      final response = await http.post(
        AppConfig.apiBaseUri.resolve(endpoint),
        headers: {
          HttpHeaders.authorizationHeader: 'Bearer $authToken',
          HttpHeaders.contentTypeHeader: 'application/json',
          HttpHeaders.acceptHeader: 'application/json',
        },
        body: jsonEncode(body),
      );

      if (kDebugMode) {
        debugPrint('Device registration [$endpoint] => ${response.statusCode}');
        if (response.body.isNotEmpty) {
          debugPrint(response.body);
        }
      }
    } catch (error) {
      if (kDebugMode) {
        debugPrint('Device registration [$endpoint] failed: $error');
      }
    }
  }

  Future<String> _ensureDeviceId() async {
    final stored = _preferences?.getString(_deviceIdKey);
    if (stored != null && stored.isNotEmpty) {
      return stored;
    }

    final generated = await _generateDeviceId();
    await _preferences?.setString(_deviceIdKey, generated);

    return generated;
  }

  Future<String> _generateDeviceId() async {
    final random = Random.secure();
    final suffix =
        List.generate(24, (_) => random.nextInt(16).toRadixString(16)).join();

    if (Platform.isIOS) {
      final info = await _deviceInfo.iosInfo;
      final vendorId = info.identifierForVendor;

      if (vendorId != null && vendorId.isNotEmpty) {
        return 'ios-$vendorId';
      }
    }

    if (Platform.isAndroid) {
      final info = await _deviceInfo.androidInfo;
      return 'android-${info.brand}-${info.model}-$suffix'
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9\-]+'), '-');
    }

    return 'mobile-$suffix';
  }

  Future<String?> _resolvePushToken() async {
    if (!AppConfig.firebase.enabled ||
        !AppConfig.featureFlags.enablePushNotifications) {
      return null;
    }

    return FirebaseMessaging.instance.getToken();
  }

  Future<_ResolvedDeviceInfo> _resolveDeviceInfo() async {
    if (Platform.isIOS) {
      final info = await _deviceInfo.iosInfo;
      return _ResolvedDeviceInfo(
        deviceName: info.name,
        deviceModel: info.utsname.machine,
        osName: 'iOS',
        osVersion: info.systemVersion,
      );
    }

    final info = await _deviceInfo.androidInfo;
    return _ResolvedDeviceInfo(
      deviceName: '${info.brand} ${info.model}',
      deviceModel: info.model,
      osName: 'Android',
      osVersion: info.version.release,
    );
  }
}

class _ResolvedDeviceInfo {
  const _ResolvedDeviceInfo({
    required this.deviceName,
    required this.deviceModel,
    required this.osName,
    required this.osVersion,
  });

  final String? deviceName;
  final String? deviceModel;
  final String? osName;
  final String? osVersion;
}
