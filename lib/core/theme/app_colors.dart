import 'package:material_ui/material_ui.dart';

/// Approved Purple & Mint design tokens (project.mdc).
abstract final class AppColors {
  static const Color primary = Color(0xFF7845EC);
  static const Color mint = Color(0xFF40DFB4);
  static const Color lavender = Color(0xFFDDD0F7);
  static const Color background = Color(0xFFF5F5F8);
  static const Color card = Color(0xFFFFFFFF);
  static const Color textPrimary = Color(0xFF20202A);
  static const Color textSecondary = Color(0xFF74738A);
  static const Color border = Color(0xFFE6E5F0);
  static const Color error = Color(0xFFEF4444);
  static const Color warning = Color(0xFFF59E0B);

  /// Soft rose for expense emphasis (list/calendar reference).
  static const Color expense = Color(0xFFE879A0);

  static const Color income = mint;
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color progressTrack = Color(0xFFEDE9FE);

  /// Elevated pastel tint surfaces for card headers and subtle badges.
  static const Color lavenderSurface = Color(0xFFF3EEFD);
  static const Color mintSurface = Color(0xFFE8FAF5);
  static const Color roseSurface = Color(0xFFFDF0F4);
  static const Color textTertiary = Color(0xFF9E9DB2);
}
