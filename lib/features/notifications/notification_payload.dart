import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';

class NotificationPayload {
  const NotificationPayload({
    this.title,
    this.body,
    this.url,
    this.type,
    this.image,
  });

  final String? title;
  final String? body;
  final String? url;
  final String? type;
  final String? image;

  factory NotificationPayload.fromRemoteMessage(RemoteMessage message) {
    final data = message.data;
    return NotificationPayload(
      title: data['title'] as String? ?? message.notification?.title,
      body: data['body'] as String? ?? message.notification?.body,
      url: data['url'] as String?,
      type: data['type'] as String?,
      image:
          data['image'] as String? ?? message.notification?.android?.imageUrl,
    );
  }

  factory NotificationPayload.fromJson(String source) {
    final map = jsonDecode(source) as Map<String, dynamic>;
    return NotificationPayload(
      title: map['title'] as String?,
      body: map['body'] as String?,
      url: map['url'] as String?,
      type: map['type'] as String?,
      image: map['image'] as String?,
    );
  }

  String toJson() {
    return jsonEncode(
      <String, String?>{
        'title': title,
        'body': body,
        'url': url,
        'type': type,
        'image': image,
      },
    );
  }
}
