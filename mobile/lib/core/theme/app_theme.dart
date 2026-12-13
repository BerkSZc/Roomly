import 'package:material_ui/material_ui.dart';

import 'app_tokens.dart';

/// Uygulamanın tek teması: Material 3, seed `AppColors.seed`, açık ve koyu.
/// Marka rolleri (zemin, mürekkep, lime ana düğme) türetilen paletin üstüne yazılır.
abstract final class AppTheme {
  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  /// Marka rolleri yazılmış renk paleti.
  static ColorScheme colorScheme(Brightness brightness) {
    final base =
        ColorScheme.fromSeed(
          seedColor: AppColors.seed,
          brightness: brightness,
        ).copyWith(
          primaryContainer: AppColors.lime,
          onPrimaryContainer: AppColors.ink,
        );
    if (brightness == Brightness.dark) return base;
    return base.copyWith(
      primary: AppColors.ink,
      onPrimary: Colors.white,
      surface: AppColors.background,
      onSurface: AppColors.ink,
      outline: AppColors.fieldBorder,
    );
  }

  static ThemeData _build(Brightness brightness) {
    final scheme = colorScheme(brightness);
    final isLight = brightness == Brightness.light;

    const buttonSize = Size(64, AppSizes.control);
    const buttonText = TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.6,
    );
    final buttonShape = StadiumBorder(
      side: BorderSide(
        color: scheme.outline.withValues(alpha: 0.75),
        width: 1.2,
      ),
    );

    OutlineInputBorder pill(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.pill),
      borderSide: BorderSide(color: color, width: width),
    );
    const fieldText = TextStyle(fontSize: 16, fontWeight: FontWeight.w500);

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
          color: scheme.onSurface,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        elevation: 0,
        backgroundColor: isLight ? AppColors.card : scheme.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.lime,
        indicatorShape: const StadiumBorder(),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected)
                ? AppColors.ink
                : (isLight ? AppColors.muted : scheme.onSurfaceVariant),
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w800
                : FontWeight.w600,
            color: states.contains(WidgetState.selected)
                ? scheme.onSurface
                : (isLight ? AppColors.muted : scheme.onSurfaceVariant),
          ),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.lime,
        foregroundColor: AppColors.ink,
        elevation: 2,
        highlightElevation: 4,
        shape: StadiumBorder(),
        extendedTextStyle: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurface,
        titleTextStyle: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: isLight ? AppColors.cardBorder : scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: buttonSize,
          shape: buttonShape,
          backgroundColor: scheme.primaryContainer,
          foregroundColor: scheme.onPrimaryContainer,
          disabledBackgroundColor: scheme.primaryContainer.withValues(
            alpha: 0.6,
          ),
          disabledForegroundColor: scheme.onPrimaryContainer,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: buttonSize,
          shape: buttonShape,
          side: BorderSide(color: scheme.outline, width: 1.2),
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(64, AppSizes.minTouch),
          foregroundColor: scheme.onSurface,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isLight
            ? AppColors.fieldFill
            : scheme.surfaceContainerHighest,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 22,
          vertical: 15,
        ),
        labelStyle: fieldText.copyWith(color: scheme.onSurface),
        hintStyle: fieldText.copyWith(color: scheme.onSurfaceVariant),
        prefixIconColor: scheme.onSurface,
        suffixIconColor: scheme.onSurface,
        border: pill(scheme.outline, 1.2),
        enabledBorder: pill(scheme.outline, 1.2),
        focusedBorder: pill(scheme.onSurface, 1.6),
        errorBorder: pill(scheme.error, 1.3),
        focusedErrorBorder: pill(scheme.error, 1.6),
        disabledBorder: pill(scheme.outline.withValues(alpha: 0.5), 1.2),
      ),
      // Beyaz yüzey kartı, ince kenarlık. Gölge `SurfaceCard` ile; Card düz kalır.
      cardTheme: CardThemeData(
        elevation: 0,
        color: isLight ? AppColors.card : scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          side: BorderSide(
            color: isLight ? AppColors.cardBorder : scheme.outlineVariant,
          ),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
