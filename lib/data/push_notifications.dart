import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Firebase push notifications: the device token, showing a notification
/// while the app is open, and the notifications the customer taps.
///
/// When the app is in the background or closed, the system shows the
/// notification by itself from the server's `notification` payload.
class PushNotifications {
  PushNotifications();

  /// Same id the server sends in `android.notification.channel_id`.
  static const _channel = AndroidNotificationChannel(
    'alwadi_default',
    'إشعارات الوادي',
    description: 'تحديثات الطلبات والعروض',
    importance: Importance.high,
  );
  static const _icon = '@drawable/ic_launcher_monochrome';

  final _local = FlutterLocalNotificationsPlugin();
  final _taps = StreamController<Map<String, dynamic>>.broadcast();
  final _received = StreamController<Map<String, dynamic>>.broadcast();
  Map<String, dynamic>? _launchData;

  /// Data of each notification the customer taps while the app is running.
  Stream<Map<String, dynamic>> get taps => _taps.stream;

  /// Data of each notification that arrives while the app is open.
  Stream<Map<String, dynamic>> get received => _received.stream;

  // The backend sends to classic FCM registration tokens. The newer
  // register()/onRegistered API returns an installation id instead.
  // ignore: deprecated_member_use
  Stream<String> get tokenRefresh => FirebaseMessaging.instance.onTokenRefresh;

  String get platform => Platform.isIOS ? 'ios' : 'android';

  /// Starts Firebase. Returns null when Firebase isn't configured for this
  /// platform (for example iOS before GoogleService-Info.plist is added), so
  /// the app keeps working without push.
  static Future<PushNotifications?> start() async {
    try {
      await Firebase.initializeApp();
      final push = PushNotifications();
      await push._listen();
      return push;
    } catch (error) {
      debugPrint('Push notifications are off: $error');
      return null;
    }
  }

  Future<void> _listen() async {
    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(_icon),
        // Permission is requested through Firebase after sign-in.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) =>
          _taps.add(_decode(response.payload)),
    );
    await _local
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_channel);
    // iOS shows the banner itself while the app is open.
    await FirebaseMessaging.instance
        .setForegroundNotificationPresentationOptions(
            alert: true, badge: true, sound: true);

    FirebaseMessaging.onMessage.listen((message) {
      _received.add(message.data);
      final notification = message.notification;
      if (notification == null || !Platform.isAndroid) return;
      _local.show(
        id: message.messageId.hashCode,
        title: notification.title,
        body: notification.body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _channel.id,
            _channel.name,
            channelDescription: _channel.description,
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        payload: jsonEncode(message.data),
      );
    });
    FirebaseMessaging.onMessageOpenedApp
        .listen((message) => _taps.add(message.data));

    _launchData = (await FirebaseMessaging.instance.getInitialMessage())?.data;
    final launch = await _local.getNotificationAppLaunchDetails();
    if (_launchData == null && launch?.didNotificationLaunchApp == true) {
      _launchData = _decode(launch!.notificationResponse?.payload);
    }
  }

  /// The notification that opened the app from closed, returned only once.
  Map<String, dynamic>? takeLaunchData() {
    final data = _launchData;
    _launchData = null;
    return data;
  }

  /// Asks for permission (Android 13+ and iOS) and returns this device's
  /// token, or null when the customer refused.
  Future<String?> deviceToken() async {
    final settings = await FirebaseMessaging.instance.requestPermission();
    if (settings.authorizationStatus == AuthorizationStatus.denied) {
      return null;
    }
    // ignore: deprecated_member_use
    return FirebaseMessaging.instance.getToken();
  }

  static Map<String, dynamic> _decode(String? payload) {
    if (payload == null || payload.isEmpty) return const {};
    try {
      return Map<String, dynamic>.from(jsonDecode(payload) as Map);
    } catch (_) {
      return const {};
    }
  }
}
