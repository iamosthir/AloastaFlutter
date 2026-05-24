import 'package:aloasta/config/app_config.dart';
import 'package:aloasta/features/notifications/notification_payload.dart';
import 'package:aloasta/services/app_navigation_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (!AppConfig.firebase.enabled ||
      !AppConfig.featureFlags.enablePushNotifications) {
    return;
  }

  await Firebase.initializeApp();

  if (kDebugMode) {
    debugPrint('Background notification: ${message.messageId}');
  }
}

@pragma('vm:entry-point')
void onDidReceiveBackgroundNotificationResponse(NotificationResponse response) {
  if (kDebugMode) {
    debugPrint(
        'Background local notification tap payload: ${response.payload}');
  }
}

class NotificationService {
  NotificationService({
    required AppNavigationService navigationService,
  }) : _navigationService = navigationService;

  final AppNavigationService _navigationService;
  final FlutterLocalNotificationsPlugin _localNotificationsPlugin =
      FlutterLocalNotificationsPlugin();
  FirebaseMessaging? _messaging;

  static const AndroidNotificationChannel _defaultChannel =
      AndroidNotificationChannel(
    'web_shell_high_importance',
    'High Importance Notifications',
    description: 'Foreground push notifications for website events.',
    importance: Importance.high,
  );

  Future<void> initialize() async {
    if (!AppConfig.firebase.enabled ||
        !AppConfig.featureFlags.enablePushNotifications) {
      if (kDebugMode) {
        debugPrint('Push notifications are disabled in AppConfig.');
      }
      return;
    }

    await Firebase.initializeApp();
    _messaging = FirebaseMessaging.instance;
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    await _initializeLocalNotifications();
    await _requestPermissions();
    await _configureForegroundPresentation();
    await _listenToMessages();
    await _logToken();
  }

  Future<void> _initializeLocalNotifications() async {
    const initializationSettings = InitializationSettings(
      android: AndroidInitializationSettings('ic_notification'),
      iOS: DarwinInitializationSettings(),
    );

    await _localNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (response) {
        if (response.payload == null || response.payload!.isEmpty) {
          _navigationService.openDefaultUrl();
          return;
        }

        final payload = NotificationPayload.fromJson(response.payload!);
        _routeFromPayload(payload);
      },
      onDidReceiveBackgroundNotificationResponse:
          onDidReceiveBackgroundNotificationResponse,
    );

    final androidPlugin =
        _localNotificationsPlugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(_defaultChannel);
  }

  Future<void> _requestPermissions() async {
    await _messaging!.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    await Permission.notification.request();
  }

  Future<void> _configureForegroundPresentation() async {
    await _messaging!.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );
  }

  Future<void> _listenToMessages() async {
    FirebaseMessaging.onMessage.listen((message) async {
      final payload = NotificationPayload.fromRemoteMessage(message);
      await _showForegroundNotification(payload);
    });

    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      _routeFromPayload(NotificationPayload.fromRemoteMessage(message));
    });

    final initialMessage = await _messaging!.getInitialMessage();
    if (initialMessage != null) {
      _routeFromPayload(NotificationPayload.fromRemoteMessage(initialMessage));
    }

    _messaging!.onTokenRefresh.listen((token) {
      if (kDebugMode) {
        debugPrint('FCM token refreshed: $token');
      }
    });
  }

  Future<void> _showForegroundNotification(NotificationPayload payload) async {
    final notificationDetails = NotificationDetails(
      android: AndroidNotificationDetails(
        _defaultChannel.id,
        _defaultChannel.name,
        channelDescription: _defaultChannel.description,
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: const DarwinNotificationDetails(),
    );

    await _localNotificationsPlugin.show(
      payload.hashCode,
      payload.title ?? AppConfig.appDisplayName,
      payload.body ?? '',
      notificationDetails,
      payload: payload.toJson(),
    );
  }

  Future<void> _logToken() async {
    final token = await _messaging!.getToken();
    if (kDebugMode) {
      debugPrint('FCM token: $token');
    }
  }

  void _routeFromPayload(NotificationPayload payload) {
    if (payload.url != null && payload.url!.isNotEmpty) {
      _navigationService.openUrl(payload.url);
      return;
    }

    _navigationService.openDefaultUrl();
  }
}
