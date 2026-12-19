import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_options.dart';
import 'package:krishi_kranti/core/theme/app_theme.dart';
import 'package:krishi_kranti/services/auth_gate.dart';
import 'package:krishi_kranti/services/force_update_gate.dart';
import 'package:krishi_kranti/services/onesignal_service.dart';
import 'package:krishi_kranti/core/services/image_cache_service.dart';
import 'package:krishi_kranti/core/navigation.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    debugPrint('🔴 Flutter Error: ${details.exceptionAsString()}');
  };

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Status bar style — light icons on dark navy app bar
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  // Status/navigation bar style for edge-to-edge rendering
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: AppTheme.card,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Initialize image cache (memory + disk)
  await ImageCacheService.instance.init();

  // Enable offline persistence for better UX in low-connectivity areas
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );

  runApp(const KrishiKrantiApp());

  // Push setup is optional for showing the first screen. Do it after boot so
  // notification permission or a slow OneSignal response cannot block launch.
  unawaited(_initializeOneSignalInBackground());
}

Future<void> _initializeOneSignalInBackground() async {
  try {
    await OneSignalService.instance.initialize().timeout(
      const Duration(seconds: 8),
    );
  } catch (error) {
    debugPrint('OneSignal startup skipped: $error');
  }
}

class KrishiKrantiApp extends StatelessWidget {
  const KrishiKrantiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Krishi Kranti',
      theme: AppTheme.light,
      navigatorKey: navigatorKey,
      home: const ForceUpdateGate(child: AuthGate()),
      builder: (context, child) {
        ErrorWidget.builder = (FlutterErrorDetails details) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Colors.red,
                      size: 56,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Something went wrong',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      details.exceptionAsString(),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        };
        return child ?? const SizedBox.shrink();
      },
    );
  }
}
