import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:krishi_kranti/core/theme/app_theme.dart';

class MarketplaceBridgePanel extends StatelessWidget {
  final VoidCallback? onOpenMarketplace;
  final bool showOpenMarketplace;

  const MarketplaceBridgePanel({
    super.key,
    this.onOpenMarketplace,
    this.showOpenMarketplace = true,
  });

  static const String _website = 'https://krishikranti.com.np';
  static const String _facebook = 'https://www.facebook.com/agrovetkranti';
  static const String _tiktok = 'https://www.tiktok.com/@krishi.kranti_dr.bhat';
  static const String _youtube = 'https://www.youtube.com/@krishi.kranti';

  Future<void> _openUrl(BuildContext context, String url) async {
    final uri = Uri.parse(url);
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open link.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: const LinearGradient(
          colors: [AppTheme.terracottaStart, AppTheme.terracottaEnd],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.storefront_rounded, color: Colors.white),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'कृषि बजार केन्द्र',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'संगै रमाइलो किनमेल गरौं — ताजा उत्पादन र विशेष प्रस्तावहरू पत्ता लगाउनुहोस्।',
            style: TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _linkChip(
                context: context,
                icon: Icons.language,
                label: 'Website',
                onTap: () => _openUrl(context, _website),
              ),
              _linkChip(
                context: context,
                icon: Icons.facebook,
                label: 'Facebook',
                onTap: () => _openUrl(context, _facebook),
              ),
              _linkChip(
                context: context,
                icon: Icons.music_note,
                label: 'TikTok',
                onTap: () => _openUrl(context, _tiktok),
              ),
              _linkChip(
                context: context,
                icon: Icons.smart_display,
                label: 'YouTube',
                onTap: () => _openUrl(context, _youtube),
              ),
            ],
          ),
          if (showOpenMarketplace && onOpenMarketplace != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: onOpenMarketplace,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: AppTheme.onPrimary,
                ),
                icon: const Icon(Icons.shopping_bag_outlined),
                label: const Text('Open Customer Marketplace'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _linkChip({
    required BuildContext context,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.16),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withOpacity(0.28)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: Colors.white),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
