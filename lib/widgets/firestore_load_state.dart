import 'package:krishi_kranti/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

class FirestoreLoadState extends StatelessWidget {
  final Object? error;
  final VoidCallback? onRetry;

  const FirestoreLoadState({super.key, this.error, this.onRetry});

  @override
  Widget build(BuildContext context) {
    if (error == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 48),
            const SizedBox(height: 12),
            const Text(
              'Could not load data from Firebase.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              'Check your internet connection and Firebase permissions.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.textDark),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
