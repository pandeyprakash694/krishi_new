import 'package:flutter/material.dart';
import '../../../../../lib_old/core/theme/app_theme.dart';

/// Products tab — placeholder for a future marketplace feature.
class FarmerProductsTab extends StatelessWidget {
  const FarmerProductsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.storefront_outlined,
            size: 72,
            color: AppTheme.primary.withOpacity(0.4),
          ),
          const SizedBox(height: 16),
          const Text(
            'Marketplace Coming Soon',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppTheme.textDark,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'You will be able to list and sell\nyour produce directly here.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.textMuted),
          ),
        ],
      ),
    );
  }
}
