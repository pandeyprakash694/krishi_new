import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class OneSignalService {
  OneSignalService._();
  static final OneSignalService instance = OneSignalService._();

  // ── OneSignal credentials — injected via --dart-define at build time ───────
  // Build command: flutter run --dart-define=ONESIGNAL_APP_ID=xxx --dart-define=ONESIGNAL_REST_API_KEY=yyy
  static const String _appId = String.fromEnvironment(
    'ONESIGNAL_APP_ID',
    defaultValue: '1d986518-b6ac-4e86-a63b-f9e48f5965b3',
  );
  static const String _restApiKey = String.fromEnvironment(
    'ONESIGNAL_REST_API_KEY',
    defaultValue: '',
  );
  // ─────────────────────────────────────────────────────────────────────────

  // ── Initialize OneSignal (call once in main.dart) ─────────────────────────
  Future<void> initialize() async {
    // Only enable verbose logging in debug builds
    assert(() {
      OneSignal.Debug.setLogLevel(OSLogLevel.verbose);
      return true;
    }());

    OneSignal.initialize(_appId);

    // Request notification permission
    await OneSignal.Notifications.requestPermission(true);

    // Listen for permission changes
    OneSignal.Notifications.addPermissionObserver((granted) {
      debugPrint('🔔 Notification permission: $granted');
    });

    // Handle notification tap while app is open
    OneSignal.Notifications.addClickListener((event) {
      final type = event.notification.additionalData?['type'];
      debugPrint('🔔 Notification tapped — type: $type');
      // You can add navigation logic here based on type
    });

    debugPrint('✅ OneSignal initialized');
  }

  // ── Link the OneSignal device to the Firebase user ────────────────────────
  // Call this right after a user logs in or registers.
  Future<void> setExternalUserId(String uid) async {
    try {
      await OneSignal.login(uid);
      debugPrint('✅ OneSignal external user ID set: $uid');
    } catch (e) {
      debugPrint('⚠️ Could not set OneSignal user ID: $e');
    }
  }

  // ── Unlink on logout ──────────────────────────────────────────────────────
  Future<void> clearExternalUserId() async {
    try {
      await OneSignal.logout();
      debugPrint('✅ OneSignal user ID cleared');
    } catch (e) {
      debugPrint('⚠️ Could not clear OneSignal user ID: $e');
    }
  }

  // ── Send notification to a specific Firebase UID ─────────────────────────
  // OneSignal matches the UID to the device via External User ID.
  Future<void> sendToUser({
    required String uid,
    required String title,
    required String body,
    Map<String, String> data = const {},
  }) async {
    try {
      final response = await http.post(
        Uri.parse('https://onesignal.com/api/v1/notifications'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Basic $_restApiKey',
        },
        body: jsonEncode({
          'app_id': _appId,
          'headings': {'en': title},
          'contents': {'en': body},
          'data': data,
          // Target by External User ID (which we set to Firebase UID)
          'include_aliases': {
            'external_id': [uid],
          },
          'target_channel': 'push',
        }),
      );

      if (response.statusCode == 200) {
        debugPrint('✅ Notification sent to $uid: $title');
      } else {
        debugPrint(
          '❌ OneSignal error ${response.statusCode}: ${response.body}',
        );
      }
    } catch (e) {
      debugPrint('❌ sendToUser failed: $e');
    }
  }

  // ── Send notification to all approved doctors ─────────────────────────────
  Future<void> sendToDoctors({
    required String title,
    required String body,
    Map<String, String> data = const {},
  }) async {
    try {
      final doctorsSnap = await FirebaseFirestore.instance
          .collection('users')
          .where('role', isEqualTo: 'doctor')
          .where('isApproved', isEqualTo: true)
          .get();

      if (doctorsSnap.docs.isEmpty) {
        debugPrint('⚠️ No approved doctors found');
        return;
      }

      final doctorUids = doctorsSnap.docs.map((doc) => doc.id).toList();

      final response = await http.post(
        Uri.parse('https://onesignal.com/api/v1/notifications'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Basic $_restApiKey',
        },
        body: jsonEncode({
          'app_id': _appId,
          'headings': {'en': title},
          'contents': {'en': body},
          'data': data,
          'include_aliases': {'external_id': doctorUids},
          'target_channel': 'push',
        }),
      );

      if (response.statusCode == 200) {
        debugPrint(
          '✅ Notification sent to ${doctorUids.length} doctor(s): $title',
        );
      } else {
        debugPrint(
          '❌ OneSignal doctor error ${response.statusCode}: ${response.body}',
        );
      }
    } catch (e) {
      debugPrint('❌ sendToDoctors failed: $e');
    }
  }

  // ── Send notification to all admins ──────────────────────────────────────
  Future<void> sendToAdmins({
    required String title,
    required String body,
    Map<String, String> data = const {},
  }) async {
    try {
      final adminsSnap = await FirebaseFirestore.instance
          .collection('users')
          .where('role', isEqualTo: 'admin')
          .get();

      if (adminsSnap.docs.isEmpty) {
        debugPrint('⚠️ No admin users found');
        return;
      }

      final adminUids = adminsSnap.docs.map((doc) => doc.id).toList();

      final response = await http.post(
        Uri.parse('https://onesignal.com/api/v1/notifications'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Basic $_restApiKey',
        },
        body: jsonEncode({
          'app_id': _appId,
          'headings': {'en': title},
          'contents': {'en': body},
          'data': data,
          'include_aliases': {'external_id': adminUids},
          'target_channel': 'push',
        }),
      );

      if (response.statusCode == 200) {
        debugPrint(
          '✅ Notification sent to ${adminUids.length} admin(s): $title',
        );
      } else {
        debugPrint(
          '❌ OneSignal admin error ${response.statusCode}: ${response.body}',
        );
      }
    } catch (e) {
      debugPrint('❌ sendToAdmins failed: $e');
    }
  }

  // ── Send notification to ALL users ─────────────────────────────────────────
  Future<void> sendToAll({
    required String title,
    required String body,
    Map<String, String> data = const {},
  }) async {
    if (_appId == 'YOUR_ONESIGNAL_APP_ID' || _appId.isEmpty) {
      throw Exception(
        'OneSignal API keys are missing in onesignal_service.dart',
      );
    }

    final response = await http.post(
      Uri.parse('https://onesignal.com/api/v1/notifications'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Basic $_restApiKey',
      },
      body: jsonEncode({
        'app_id': _appId,
        'headings': {'en': title},
        'contents': {'en': body},
        'data': data,
        'included_segments': ['Subscribed Users'],
      }),
    );

    if (response.statusCode != 200) {
      throw Exception(
        'OneSignal error: ${response.statusCode} - ${response.body}',
      );
    }
  }
}
