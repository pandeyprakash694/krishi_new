import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:krishi_kranti/core/navigation.dart';
import 'package:krishi_kranti/services/auth_gate.dart';
import 'package:krishi_kranti/screens/chat/chat_screen.dart';
import 'package:krishi_kranti/screens/farmer/farmer_home_screen.dart';
import 'package:krishi_kranti/screens/doctor/doctor_home_screen.dart';
import 'package:krishi_kranti/screens/customer/customer_home_screen.dart';

/// Push notifications over Firebase Cloud Messaging.
///
/// The class keeps its historical name so existing call sites keep working.
/// Sending is done by writing a request into the `push_queue` collection; a
/// Cloud Function delivers it, so no server key ever ships inside the app.
class OneSignalService {
  OneSignalService._();
  static final OneSignalService instance = OneSignalService._();

  static const String _channelId = 'krishi_kranti_alerts';
  static const String _broadcastTopic = 'all_users';

  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  String? _registeredUid;
  String? _currentToken;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission();

    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/launcher_icon'),
      ),
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload == null || payload.isEmpty) return;
        try {
          final decoded = jsonDecode(payload) as Map<String, dynamic>;
          unawaited(_handleNotificationTap(decoded));
        } catch (_) {}
      },
    );

    final androidImpl = _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidImpl?.createNotificationChannel(
      const AndroidNotificationChannel(
        _channelId,
        'Krishi Kranti Alerts',
        description: 'Cases, appointments, chat and news alerts',
        importance: Importance.max,
      ),
    );
    await androidImpl?.requestNotificationsPermission();

    // FCM does not draw a notification while the app is in the foreground.
    FirebaseMessaging.onMessage.listen(_showForeground);

    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      unawaited(_handleNotificationTap(_stringMap(message.data)));
    });

    final initial = await messaging.getInitialMessage();
    if (initial != null) {
      unawaited(_handleNotificationTap(_stringMap(initial.data)));
    }

    messaging.onTokenRefresh.listen((token) {
      _currentToken = token;
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) unawaited(_saveToken(uid, token));
    });

    // Covers every login path (password, OTP, restored session).
    FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) {
        unawaited(setExternalUserId(user.uid));
      }
    });
    final current = FirebaseAuth.instance.currentUser;
    if (current != null) unawaited(setExternalUserId(current.uid));

    debugPrint('✅ Push notifications initialized');
  }

  Map<String, dynamic> _stringMap(Map<String, dynamic> data) =>
      Map<String, dynamic>.from(data);

  Future<void> _showForeground(RemoteMessage message) async {
    final notification = message.notification;
    final title = notification?.title ?? message.data['title']?.toString();
    final body = notification?.body ?? message.data['body']?.toString();
    if (title == null && body == null) return;

    await _local.show(
      id: message.hashCode,
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Krishi Kranti Alerts',
          importance: Importance.max,
          priority: Priority.high,
        ),
      ),
      payload: jsonEncode(message.data),
    );
  }

  Future<void> _handleNotificationTap(Map<String, dynamic>? data) async {
    if (data == null) return;

    final type = (data['type'] ?? '').toString();
    final apptId = (data['apptId'] ?? '').toString();

    final nav = await _waitForNavigator();
    if (nav == null) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      nav.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const AuthGate()),
        (route) => false,
      );
      return;
    }

    final role = await _getCurrentUserRole(user.uid);

    if (type == 'facebook_video' || type == 'news_posted') {
      final url = (data['url'] ?? '').toString();
      final link = (data['link'] ?? '').toString();
      final openTarget = url.isNotEmpty ? url : link;
      if (openTarget.isNotEmpty) {
        final uri = Uri.tryParse(openTarget);
        if (uri != null) {
          unawaited(launchUrl(uri, mode: LaunchMode.externalApplication));
        }
      }

      await _openRoleHome(role: role, tabHint: 'news');
      return;
    }

    if (type == 'chat_message' && apptId.isNotEmpty) {
      await _openChatFromAppointment(apptId: apptId, uid: user.uid);
      return;
    }

    // Appointment-related flows: take user to their relevant home tab.
    await _openRoleHome(role: role, tabHint: 'medical');
  }

  Future<NavigatorState?> _waitForNavigator() async {
    for (var i = 0; i < 10; i++) {
      final nav = navigatorKey.currentState;
      if (nav != null) return nav;
      await Future.delayed(const Duration(milliseconds: 300));
    }
    return navigatorKey.currentState;
  }

  Future<String> _getCurrentUserRole(String uid) async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();
      return (doc.data()?['role'] ?? 'farmer').toString().toLowerCase();
    } catch (_) {
      return 'farmer';
    }
  }

  Future<void> _openRoleHome({
    required String role,
    String tabHint = 'medical',
  }) async {
    final nav = navigatorKey.currentState;
    if (nav == null) return;

    switch (role) {
      case 'admin':
        nav.pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const DoctorHomeScreen()),
          (route) => false,
        );
        return;
      case 'doctor':
        nav.pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const DoctorHomeScreen()),
          (route) => false,
        );
        return;
      case 'buyer':
      case 'customer':
        nav.pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const CustomerHomeScreen()),
          (route) => false,
        );
        return;
      case 'farmer':
      default:
        nav.pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const FarmerHomeScreen()),
          (route) => false,
        );

        // Farmer home exposes tab control via static instance.
        await Future.delayed(const Duration(milliseconds: 120));
        if (tabHint == 'news') {
          FarmerHomeScreenState.instance?.changeTab(2);
        } else {
          FarmerHomeScreenState.instance?.changeTab(1);
        }
    }
  }

  Future<void> _openChatFromAppointment({
    required String apptId,
    required String uid,
  }) async {
    final nav = navigatorKey.currentState;
    if (nav == null) return;

    try {
      final apptDoc = await FirebaseFirestore.instance
          .collection('appointments')
          .doc(apptId)
          .get();

      if (!apptDoc.exists) {
        final role = await _getCurrentUserRole(uid);
        await _openRoleHome(role: role, tabHint: 'medical');
        return;
      }

      final data = apptDoc.data() ?? <String, dynamic>{};
      final farmerId = (data['farmerId'] ?? '').toString();
      final doctorId = (data['doctorId'] ?? '').toString();

      final isFarmer = uid == farmerId;
      final otherUid = isFarmer ? doctorId : farmerId;
      final otherRole = isFarmer ? 'doctor' : 'farmer';
      final otherName = isFarmer
          ? (data['doctorName'] ?? 'Doctor').toString()
          : (data['farmerName'] ?? 'Farmer').toString();

      String otherPhone = isFarmer
          ? (data['doctorPhone'] ?? '').toString()
          : (data['farmerPhone'] ?? '').toString();

      if (otherPhone.isEmpty && otherUid.isNotEmpty) {
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(otherUid)
            .get();
        otherPhone = (userDoc.data()?['phone'] ?? '').toString();
      }

      await _openRoleHome(
        role: await _getCurrentUserRole(uid),
        tabHint: 'medical',
      );

      nav.push(
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            appointmentId: apptId,
            otherPersonName: otherName,
            otherPersonPhone: otherPhone,
            otherPersonRole: otherRole,
          ),
        ),
      );
    } catch (e) {
      debugPrint('⚠️ Could not open chat from notification: $e');
      final role = await _getCurrentUserRole(uid);
      await _openRoleHome(role: role, tabHint: 'medical');
    }
  }

  // ── Device registration ────────────────────────────────────────────────────
  // Stores this device's FCM token on the user document after login.
  Future<void> setExternalUserId(String uid) async {
    try {
      final messaging = FirebaseMessaging.instance;
      final token = await messaging.getToken();
      if (token == null) return;
      _currentToken = token;
      _registeredUid = uid;
      await _saveToken(uid, token);
      await messaging.subscribeToTopic(_broadcastTopic);
      debugPrint('✅ Push token registered for $uid');
    } catch (e) {
      debugPrint('⚠️ Could not register push token: $e');
    }
  }

  Future<void> _saveToken(String uid, String token) async {
    await FirebaseFirestore.instance.collection('users').doc(uid).set({
      'fcmTokens': FieldValue.arrayUnion([token]),
    }, SetOptions(merge: true));
  }

  // Call before signing out so this device stops receiving the user's alerts.
  Future<void> clearExternalUserId() async {
    try {
      final uid = _registeredUid ?? FirebaseAuth.instance.currentUser?.uid;
      final token = _currentToken ?? await FirebaseMessaging.instance.getToken();
      if (uid != null && token != null) {
        await FirebaseFirestore.instance.collection('users').doc(uid).set({
          'fcmTokens': FieldValue.arrayRemove([token]),
        }, SetOptions(merge: true));
      }
      _registeredUid = null;
      debugPrint('✅ Push token cleared');
    } catch (e) {
      debugPrint('⚠️ Could not clear push token: $e');
    }
  }

  // ── Sending (delivered by the `processPushQueue` Cloud Function) ───────────
  Future<void> _enqueue(Map<String, dynamic> request) async {
    try {
      await FirebaseFirestore.instance.collection('push_queue').add({
        ...request,
        'senderId': FirebaseAuth.instance.currentUser?.uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('❌ Could not queue notification: $e');
    }
  }

  Future<void> sendToUser({
    required String uid,
    required String title,
    required String body,
    Map<String, String> data = const {},
  }) async {
    if (uid.trim().isEmpty) return;
    await _enqueue({
      'uids': [uid],
      'title': title,
      'body': body,
      'data': data,
    });
  }

  Future<void> sendToDoctors({
    required String title,
    required String body,
    Map<String, String> data = const {},
  }) async {
    await _enqueue({
      'audience': 'doctors',
      'title': title,
      'body': body,
      'data': data,
    });
  }

  Future<void> sendToAdmins({
    required String title,
    required String body,
    Map<String, String> data = const {},
  }) async {
    await _enqueue({
      'audience': 'admins',
      'title': title,
      'body': body,
      'data': data,
    });
  }

  Future<void> sendToAll({
    required String title,
    required String body,
    Map<String, String> data = const {},
  }) async {
    await _enqueue({
      'audience': 'all',
      'title': title,
      'body': body,
      'data': data,
    });
  }
}
