import 'dart:async';
import 'dart:io' show Platform;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:krishi_kranti/core/theme/app_theme.dart';
import 'package:krishi_kranti/core/navigation.dart';

class ForceUpdateGate extends StatefulWidget {
  final Widget child;

  const ForceUpdateGate({super.key, required this.child});

  @override
  State<ForceUpdateGate> createState() => _ForceUpdateGateState();
}

class _ForceUpdateGateState extends State<ForceUpdateGate> {
  StreamSubscription<User?>? _authSubscription;
  bool _loading = true;
  bool _updateAvailable = false;
  bool _shouldShowUpdatePrompt = false;
  bool _dialogShown = false;
  String _title = 'Update Available';
  String _message =
      'A newer version of Krishi Kranti is available. Please update when convenient.';
  String? _storeUrl;

  @override
  void initState() {
    super.initState();
    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user == null) {
        _dialogShown = false;
        return;
      }

      if (_updateAvailable) {
        _resolvePromptEligibility(user);
      }
    });
    _checkForceUpdate();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  Future<void> _resolvePromptEligibility(User user) async {
    try {
      final userSnap = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get(const GetOptions(source: Source.server));

      final userData = userSnap.data() ?? <String, dynamic>{};
      final role = (userData['role'] ?? '').toString().toLowerCase();
      final shouldShowPrompt = role == 'farmer' || role == 'doctor';

      if (!mounted) return;
      setState(() {
        _shouldShowUpdatePrompt = shouldShowPrompt;
      });
    } catch (_) {
      // On any error, still show the prompt so the user is not silently blocked.
      if (!mounted) return;
      setState(() {
        _shouldShowUpdatePrompt = true;
      });
    }
  }

  Future<void> _checkForceUpdate() async {
    try {
      if (kIsWeb) {
        if (mounted) setState(() => _loading = false);
        return;
      }

      final info = await PackageInfo.fromPlatform();
      final currentBuild = int.tryParse(info.buildNumber) ?? 0;

      final snap = await FirebaseFirestore.instance
          .collection('app_config')
          .doc('force_update')
          .get(const GetOptions(source: Source.server));

      if (!snap.exists) {
        if (mounted) setState(() => _loading = false);
        return;
      }

      final data = snap.data() ?? <String, dynamic>{};
      final bool forceEnabled = data['enabled'] == true;
      if (!forceEnabled) {
        if (mounted) setState(() => _loading = false);
        return;
      }

      int minBuild = 0;
      String? storeUrl;
      if (Platform.isAndroid) {
        minBuild = (data['androidMinBuild'] as num?)?.toInt() ?? 0;
        storeUrl = (data['androidStoreUrl'] ?? '').toString().trim();
      } else if (Platform.isIOS) {
        minBuild = (data['iosMinBuild'] as num?)?.toInt() ?? 0;
        storeUrl = (data['iosStoreUrl'] ?? '').toString().trim();
      }

      final requiresUpdate = minBuild > 0 && currentBuild < minBuild;
      final currentUser = FirebaseAuth.instance.currentUser;

      if (!mounted) return;
      setState(() {
        _title = (data['title'] ?? 'Update Available').toString();
        _message =
            (data['message'] ??
                    'A newer version of Krishi Kranti is available. Please update when convenient.')
                .toString();
        _storeUrl = (storeUrl == null || storeUrl.isEmpty) ? null : storeUrl;
        _updateAvailable = requiresUpdate;
        _shouldShowUpdatePrompt = false;
        _loading = false;
      });

      if (requiresUpdate && currentUser != null) {
        await _resolvePromptEligibility(currentUser);
      }
    } catch (_) {
      // Fail-open so users are not blocked if version config cannot be fetched.
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openStore() async {
    if (_storeUrl == null) return;
    final uri = Uri.tryParse(_storeUrl!);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _showUpdateDialog() async {
    if (_dialogShown || !_shouldShowUpdatePrompt) return;
    final ctx = navigatorKey.currentContext;
    if (ctx == null) return;
    _dialogShown = true;

    await showDialog<void>(
      context: ctx,
      barrierDismissible: true,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Row(
            children: const [
              Icon(Icons.system_update_alt_rounded, color: AppTheme.primary),
              SizedBox(width: 10),
              Expanded(child: Text('Update Available')),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _message,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppTheme.textMuted,
                  height: 1.45,
                ),
              ),
              if (_storeUrl == null) ...[
                const SizedBox(height: 12),
                const Text(
                  'Store link is not configured yet. Please contact support.',
                  style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
            ElevatedButton.icon(
              onPressed: _storeUrl == null
                  ? null
                  : () async {
                      Navigator.of(context).pop();
                      await _openStore();
                    },
              icon: const Icon(Icons.open_in_new_rounded),
              label: const Text('Update'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_shouldShowUpdatePrompt && !_dialogShown) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showUpdateDialog();
      });
    }

    return widget.child;
  }
}
