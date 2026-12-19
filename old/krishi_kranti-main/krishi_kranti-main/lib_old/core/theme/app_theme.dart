import 'package:flutter/material.dart';

class AppTheme {
  // ─── Brand Colors ────────────────────────────────────────────────────────────
  // Primary: Royal Purple — matches krishikranti.com.np
  static const Color primary      = Color(0xFF5B2C8D);
  static const Color primaryDark  = Color(0xFF3E1A6B);
  static const Color primaryLight = Color(0xFF7B4DB5);

  // Accent: Fresh Green — agriculture / nature
  static const Color accent      = Color(0xFF22C55E);
  static const Color accentDark  = Color(0xFF16A34A);
  static const Color accentLight = Color(0xFF4ADE80);

  // Surfaces
  static const Color background = Color(0xFFF8F5FF);
  static const Color surface    = Colors.white;
  static const Color textDark   = Color(0xFF1A1A2E);
  static const Color textMuted  = Color(0xFF6B6B8A);
  static const Color divider    = Color(0xFFE8E0F5);

  // ─── Status Colors ────────────────────────────────────────────────────────────
  static const Color statusPending    = Color(0xFFD97706);
  static const Color statusApproved   = Color(0xFF2563EB);
  static const Color statusInProgress = Color(0xFF22C55E);
  static const Color statusCompleted  = Color(0xFF6B7280);
  static const Color statusRejected   = Color(0xFFDC2626);

  static Color statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':     return statusPending;
      case 'approved':    return statusApproved;
      case 'in_progress': return statusInProgress;
      case 'completed':   return statusCompleted;
      default:            return statusRejected;
    }
  }

  static String statusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'pending':     return 'Pending';
      case 'approved':    return 'Approved';
      case 'in_progress': return 'In Progress';
      case 'completed':   return 'Completed';
      default:            return status;
    }
  }

  // ─── Theme Data ───────────────────────────────────────────────────────────────
  static ThemeData get light => ThemeData(
    useMaterial3: false,
    primaryColor: primary,
    scaffoldBackgroundColor: background,

    colorScheme: const ColorScheme.light(
      primary:    primary,
      secondary:  accent,
      surface:    surface,
      // Note: 'background' param is deprecated in Flutter 3.19+
      // scaffoldBackgroundColor above handles the background
    ),

    // App bar — Royal Purple
    appBarTheme: const AppBarTheme(
      backgroundColor: primary,
      foregroundColor: Colors.white,
      centerTitle:     true,
      elevation:       0,
      titleTextStyle: TextStyle(
        fontSize:      18,
        fontWeight:    FontWeight.w600,
        color:         Colors.white,
        letterSpacing: 0.3,
      ),
      iconTheme: IconThemeData(color: Colors.white),
    ),

    // Elevated buttons — Royal Purple
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        elevation: 2,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(
            fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),

    // Outlined buttons — Purple border
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: primary,
        side:    const BorderSide(color: primary),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
        shape:   RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10)),
      ),
    ),

    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: primary),
    ),

    // Input fields — purple focus border
    inputDecorationTheme: InputDecorationTheme(
      filled:         true,
      fillColor:      Colors.white,
      contentPadding: const EdgeInsets.symmetric(
          horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide:   const BorderSide(color: Color(0xFFD4C8EE)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide:   const BorderSide(color: Color(0xFFD4C8EE)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide:   const BorderSide(color: primary, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide:   const BorderSide(color: Colors.red),
      ),
      labelStyle:      const TextStyle(color: textMuted),
      prefixIconColor: primary,
    ),

    // Cards
    cardTheme: CardThemeData(
      elevation: 2,
      shape:     RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12)),
      color:     Colors.white,
      margin:    const EdgeInsets.only(bottom: 12),
    ),

    // Bottom nav — purple selected
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      selectedItemColor:   primary,
      unselectedItemColor: textMuted,
      backgroundColor:     Colors.white,
      elevation:           8,
      type:                BottomNavigationBarType.fixed,
      selectedLabelStyle:  TextStyle(
          fontWeight: FontWeight.w600, fontSize: 11),
    ),

    // Snack bar
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape:    RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10)),
    ),

    // Chips
    chipTheme: ChipThemeData(
      backgroundColor: const Color(0xFFF0EBF9),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      shape:   RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20)),
    ),

    // Tab bar
    tabBarTheme: const TabBarThemeData(
      labelColor:           Colors.white,
      unselectedLabelColor: Color(0xFFD4B8F0),
      indicatorColor:       Colors.white,
      indicatorSize:        TabBarIndicatorSize.label,
    ),

    // Checkbox — purple
    // Uses WidgetStateProperty (replaces deprecated MaterialStateProperty)
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? primary : null,
      ),
    ),

    dividerTheme: const DividerThemeData(color: divider, space: 1),
    progressIndicatorTheme:
        const ProgressIndicatorThemeData(color: primary),
  );
}

// ─── Shared Widgets ───────────────────────────────────────────────────────────

class StatusBadge extends StatelessWidget {
  final String status;
  const StatusBadge(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final color = AppTheme.statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color:        color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border:       Border.all(color: color.withOpacity(0.4)),
      ),
      child: Text(
        AppTheme.statusLabel(status),
        style: TextStyle(
          color:      color,
          fontSize:   12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String  title;
  final Widget? trailing;
  const SectionHeader(this.title, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, top: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title,
              style: const TextStyle(
                  fontSize:   16,
                  fontWeight: FontWeight.w700,
                  color:      AppTheme.textDark)),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class LoadingOverlay extends StatelessWidget {
  final bool   isLoading;
  final Widget child;
  const LoadingOverlay(
      {super.key, required this.isLoading, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      child,
      if (isLoading)
        const Positioned.fill(
          child: ColoredBox(
            color: Colors.black26,
            child: Center(child: CircularProgressIndicator()),
          ),
        ),
    ]);
  }
}
