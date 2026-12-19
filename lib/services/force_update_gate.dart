import 'dart:io' show Platform;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:krishi_kranti/core/theme/app_theme.dart';

class ForceUpdateGate extends StatefulWidget {
  final Widget child;

  const ForceUpdateGate({super.key, required this.child});

  @override
  State<ForceUpdateGate> createState() => _ForceUpdateGateState();
}

class _ForceUpdateGateState extends State<ForceUpdateGate> {
  bool _loading = true;
  bool _updateAvailable = false;
  bool _isMandatory = false;
  bool _dialogShown = false;
  String _title = 'नयाँ अपडेट उपलब्ध छ!';
  String _message =
      'कृषि क्रान्तिको नयाँ संस्करण उपलब्ध छ। कृपया नयाँ सुविधाहरू र सुधारहरूको लागि प्ले स्टोरबाट अपडेट गर्नुहोस्।';
  String _storeUrl =
      'https://play.google.com/store/apps/details?id=com.krishikranti.app';

  @override
  void initState() {
    super.initState();
    _checkForceUpdate();
  }

  @override
  void dispose() {
    super.dispose();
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
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 5));

      if (!snap.exists) {
        if (mounted) setState(() => _loading = false);
        return;
      }

      final data = snap.data() ?? <String, dynamic>{};
      // If 'enabled' is explicitly set to false, skip
      if (data['enabled'] == false) {
        if (mounted) setState(() => _loading = false);
        return;
      }

      int minBuild = 0;
      int latestBuild = 0;
      String? storeUrl;
      if (Platform.isAndroid) {
        minBuild = (data['androidMinBuild'] as num?)?.toInt() ??
            (data['minBuild'] as num?)?.toInt() ??
            0;
        latestBuild = (data['androidLatestBuild'] as num?)?.toInt() ??
            (data['latestBuild'] as num?)?.toInt() ??
            minBuild;
        storeUrl = (data['androidStoreUrl'] ?? '').toString().trim();
      } else if (Platform.isIOS) {
        minBuild = (data['iosMinBuild'] as num?)?.toInt() ?? 0;
        latestBuild = (data['iosLatestBuild'] as num?)?.toInt() ?? minBuild;
        storeUrl = (data['iosStoreUrl'] ?? '').toString().trim();
      }

      final isMandatory = minBuild > 0 && currentBuild < minBuild;
      final hasNewerVersion = (latestBuild > 0 && currentBuild < latestBuild) || isMandatory;

      if (!mounted) return;
      setState(() {
        _title = (data['title'] ??
                data['newsTitle'] ??
                'New Update Available 🚀')
            .toString();
        _message = (data['message'] ??
                data['newsMessage'] ??
                'A newer version of Krishi Kranti is available. Please update from the Play Store for the best experience.')
            .toString();
        if (storeUrl != null && storeUrl.isNotEmpty) {
          _storeUrl = storeUrl;
        } else if (Platform.isAndroid) {
          _storeUrl =
              'https://play.google.com/store/apps/details?id=com.krishikranti.app';
        }
        _isMandatory = isMandatory;
        _updateAvailable = hasNewerVersion;
        _loading = false;
      });
    } catch (_) {
      // Fail-open so users are not blocked if version config cannot be fetched.
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openStore() async {
    // Try native market:// scheme on Android first for instant Play Store launch
    if (Platform.isAndroid) {
      final marketUri =
          Uri.parse('market://details?id=com.krishikranti.app');
      if (await canLaunchUrl(marketUri)) {
        await launchUrl(marketUri, mode: LaunchMode.externalApplication);
        return;
      }
    }

    final uri = Uri.tryParse(_storeUrl);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _showUpdateDialog() async {
    if (_dialogShown || !_updateAvailable || !mounted) return;
    _dialogShown = true;

    await showDialog<void>(
      context: context,
      barrierDismissible: !_isMandatory,
      builder: (context) {
        return PopScope(
          canPop: !_isMandatory,
          child: AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.system_update_rounded,
                    color: AppTheme.primary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'App Update',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textDark,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _message,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppTheme.textMuted,
                    height: 1.45,
                  ),
                ),
                if (_isMandatory) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.amber.withValues(alpha: 0.28)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.info_outline,
                            size: 18, color: Colors.amber.shade900),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'This update is required to continue using the app.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.amber.shade900,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              if (!_isMandatory)
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Later'),
                ),
              ElevatedButton.icon(
                onPressed: () async {
                  if (!_isMandatory) {
                    Navigator.of(context).pop();
                  }
                  await _openStore();
                },
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text('Update Now'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: AppTheme.onPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_updateAvailable) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showUpdateDialog();
      });
    }

    return widget.child;
  }
}
