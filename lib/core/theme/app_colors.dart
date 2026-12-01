import 'package:material_ui/material_ui.dart';

/// Approved Purple & Mint design tokens (project.mdc) for Light and Dark themes.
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

  /// Elevated pastel tint surfaces for card headers and subtle badges (Light).
  static const Color lavenderSurface = Color(0xFFF3EEFD);
  static const Color mintSurface = Color(0xFFE8FAF5);
  static const Color roseSurface = Color(0xFFFDF0F4);
  static const Color textTertiary = Color(0xFF9E9DB2);
  static const Color lightIncomeText = Color(0xFF0D9488);

  /// Approved Dark Theme palette tokens.
  static const Color darkBackground = Color(0xFF151827);
  static const Color darkCard = Color(0xFF202638);
  static const Color darkTextPrimary = Color(0xFFF3F4F8);
  static const Color darkTextSecondary = Color(0xFFA0A4B8);
  static const Color darkTextTertiary = Color(0xFF72778F);
  static const Color darkBorder = Color(0xFF2E354D);
  static const Color darkLavenderSurface = Color(0xFF282448);
  static const Color darkMintSurface = Color(0xFF193238);
  static const Color darkRoseSurface = Color(0xFF342235);
  static const Color darkProgressTrack = Color(0xFF2C294A);
  static const Color darkPrimaryAccent = Color(0xFFA78BFA);
}

/// Theme-aware semantic colour extension preserving Light Theme and adapting Dark Theme.
@immutable
class AppThemeColors extends ThemeExtension<AppThemeColors> {
  const AppThemeColors({
    required this.background,
    required this.card,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.border,
    required this.lavenderSurface,
    required this.mintSurface,
    required this.roseSurface,
    required this.progressTrack,
    required this.incomeText,
    required this.primaryAccent,
  });

  final Color background;
  final Color card;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color border;
  final Color lavenderSurface;
  final Color mintSurface;
  final Color roseSurface;
  final Color progressTrack;
  final Color incomeText;
  final Color primaryAccent;

  static const light = AppThemeColors(
    background: AppColors.background,
    card: AppColors.card,
    textPrimary: AppColors.textPrimary,
    textSecondary: AppColors.textSecondary,
    textTertiary: AppColors.textTertiary,
    border: AppColors.border,
    lavenderSurface: AppColors.lavenderSurface,
    mintSurface: AppColors.mintSurface,
    roseSurface: AppColors.roseSurface,
    progressTrack: AppColors.progressTrack,
    incomeText: AppColors.lightIncomeText,
    primaryAccent: AppColors.primary,
  );

  static const dark = AppThemeColors(
    background: AppColors.darkBackground,
    card: AppColors.darkCard,
    textPrimary: AppColors.darkTextPrimary,
    textSecondary: AppColors.darkTextSecondary,
    textTertiary: AppColors.darkTextTertiary,
    border: AppColors.darkBorder,
    lavenderSurface: AppColors.darkLavenderSurface,
    mintSurface: AppColors.darkMintSurface,
    roseSurface: AppColors.darkRoseSurface,
    progressTrack: AppColors.darkProgressTrack,
    incomeText: AppColors.mint,
    primaryAccent: AppColors.darkPrimaryAccent,
  );

  @override
  AppThemeColors copyWith({
    Color? background,
    Color? card,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? border,
    Color? lavenderSurface,
    Color? mintSurface,
    Color? roseSurface,
    Color? progressTrack,
    Color? incomeText,
    Color? primaryAccent,
  }) {
    return AppThemeColors(
      background: background ?? this.background,
      card: card ?? this.card,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      border: border ?? this.border,
      lavenderSurface: lavenderSurface ?? this.lavenderSurface,
      mintSurface: mintSurface ?? this.mintSurface,
      roseSurface: roseSurface ?? this.roseSurface,
      progressTrack: progressTrack ?? this.progressTrack,
      incomeText: incomeText ?? this.incomeText,
      primaryAccent: primaryAccent ?? this.primaryAccent,
    );
  }

  @override
  AppThemeColors lerp(ThemeExtension<AppThemeColors>? other, double t) {
    if (other is! AppThemeColors) return this;
    return AppThemeColors(
      background: Color.lerp(background, other.background, t)!,
      card: Color.lerp(card, other.card, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
      border: Color.lerp(border, other.border, t)!,
      lavenderSurface: Color.lerp(lavenderSurface, other.lavenderSurface, t)!,
      mintSurface: Color.lerp(mintSurface, other.mintSurface, t)!,
      roseSurface: Color.lerp(roseSurface, other.roseSurface, t)!,
      progressTrack: Color.lerp(progressTrack, other.progressTrack, t)!,
      incomeText: Color.lerp(incomeText, other.incomeText, t)!,
      primaryAccent: Color.lerp(primaryAccent, other.primaryAccent, t)!,
    );
  }
}

extension AppThemeColorsX on BuildContext {
  AppThemeColors get appColors =>
      Theme.of(this).extension<AppThemeColors>() ??
      (Theme.of(this).brightness == Brightness.dark
          ? AppThemeColors.dark
          : AppThemeColors.light);
}
