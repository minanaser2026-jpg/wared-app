import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// معالج رسائل FCM وهي جاية والتطبيق في الخلفية أو مقفول.
/// لازم يكون دالة top-level ومتعلّمة بـpragma vm:entry-point.
@pragma('vm:entry-point')
Future<void> firebaseBackgroundHandler(RemoteMessage message) async {
  // النظام بيعرض الإشعار بنفسه لما الرسالة فيها notification payload
  debugPrint('FCM background: ${message.messageId}');
}

/// الإشعارات: قناة أندرويد + إشعارات محلية + استقبال FCM.
class Notifications {
  Notifications._();
  static final Notifications instance = Notifications._();

  final FlutterLocalNotificationsPlugin _local = FlutterLocalNotificationsPlugin();
  static const String channelId = 'wared_default';
  static const String channelName = 'إشعارات وارد ون';
  static const String reminderChannelId = 'wared_reminders';
  static const String reminderChannelName = 'تذكيرات وارد ون';

  bool ready = false;
  bool permissionGranted = false;
  String? token;
  String? lastError;

  Future<void> init() async {
    try {
      const android = AndroidInitializationSettings('ic_stat_wared');
      await _local.initialize(const InitializationSettings(android: android));

      final androidPlugin = _local.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(const AndroidNotificationChannel(
        channelId,
        channelName,
        description: 'إشعارات الفواتير والمخزون والمزامنة',
        importance: Importance.high,
      ));
      await androidPlugin?.createNotificationChannel(const AndroidNotificationChannel(
        reminderChannelId,
        reminderChannelName,
        description: 'تذكير يومي بتسجيل فواتير اليوم',
        importance: Importance.defaultImportance,
      ));
      ready = true;

      if (Firebase.apps.isNotEmpty) {
        FirebaseMessaging.onBackgroundMessage(firebaseBackgroundHandler);
        try {
          token = await FirebaseMessaging.instance.getToken();
          // للفحص فقط — الرمز مش ظاهر للمستخدم في أي شاشة
          debugPrint('FCM-TOKEN=$token');
        } catch (e) {
          // الفشل هنا معناه إن تسجيل الجهاز على Firebase اترفض — الرسالة الخام
          // في اللوج، والمستخدم يشوف جملة عربية قصيرة.
          debugPrint('FCM token failed: $e');
          lastError = 'إشعارات السحابة غير متاحة على هذا الجهاز حاليًا';
        }
        FirebaseMessaging.onMessage.listen((m) {
          final n = m.notification;
          if (n != null) {
            show(n.title ?? 'وارد ون', n.body ?? '', id: m.messageId.hashCode);
          }
        });
        FirebaseMessaging.instance.onTokenRefresh.listen((t) => token = t);
      }
    } catch (e) {
      lastError = '$e';
      debugPrint('notifications init failed: $e');
    }
  }

  /// طلب إذن الإشعارات — بيتنادى من شاشة الإشعارات نفسها (مش من أول تشغيل
  /// التطبيق، عشان ما نطلبش إذن قبل ما المستخدم يشوف فايدة).
  Future<bool> ensurePermission() async {
    if (!ready) return false;
    try {
      final androidPlugin = _local.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final granted = await androidPlugin?.requestNotificationsPermission();
      permissionGranted = granted ?? permissionGranted;
      if (Firebase.apps.isNotEmpty) {
        final settings = await FirebaseMessaging.instance.requestPermission();
        if (settings.authorizationStatus == AuthorizationStatus.authorized) {
          permissionGranted = true;
        }
      }
    } catch (e) {
      lastError = '$e';
    }
    return permissionGranted;
  }

  Future<void> show(String title, String body,
      {int id = 0, String channel = channelId, String channelLabel = channelName}) async {
    if (!ready) {
      debugPrint('notif show skipped: not ready');
      return;
    }
    try {
    await _local.show(
      id,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          channel,
          channelLabel,
          importance: Importance.high,
          priority: Priority.high,
          // الأيقونة الصغيرة لازم تكون أحادية اللون، وإلا أندرويد يرسم دايرة فاضية
          icon: 'ic_stat_wared',
          largeIcon: const DrawableResourceAndroidBitmap('ic_notif_large'),
        ),
      ),
    );
    debugPrint('notif shown id=$id');
    } catch (e) {
      lastError = '$e';
      debugPrint('notif show failed: $e');
    }
  }

  /// تذكير يومي — بيتكرر كل ٢٤ ساعة من وقت التفعيل.
  Future<void> enableDailyReminder() async {
    if (!ready) return;
    await _local.periodicallyShow(
      7,
      'تذكير وارد ون',
      'افتح وارد ون وسجّل فواتير اليوم قبل إغلاق المحل',
      RepeatInterval.daily,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          reminderChannelId,
          reminderChannelName,
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          icon: 'ic_stat_wared',
          largeIcon: const DrawableResourceAndroidBitmap('ic_notif_large'),
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  Future<void> disableDailyReminder() async {
    if (!ready) return;
    await _local.cancel(7);
  }

  Future<bool> reminderEnabled() async {
    if (!ready) return false;
    final pending = await _local.pendingNotificationRequests();
    return pending.any((p) => p.id == 7);
  }

  Future<void> cancelAll() async {
    if (!ready) return;
    await _local.cancelAll();
  }

  bool get onAndroid => Platform.isAndroid;
}
