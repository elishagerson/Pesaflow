import 'package:material_ui/material_ui.dart';
import 'package:pesaflow/l10n/app_localizations.dart';

import '../theme/app_colors_theme.dart';
import '../theme/app_theme.dart';
import 'responsive.dart';

import 'package:pesaflow/core/utils/spacing.dart';

extension PesaFlowContext on BuildContext {
  ScreenSize get screenSize => getScreenSize(this);

  AppColorsTheme get appColors =>
      Theme.of(this).extension<AppColorsTheme>() ??
      (Theme.of(this).brightness == Brightness.dark
          ? AppColorsTheme.dark()
          : AppColorsTheme.light());
  AppTypographyTheme get appTypography =>
      Theme.of(this).extension<AppTypographyTheme>() ??
      AppTypographyTheme.base(Theme.of(this).textTheme);

  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  /// Localized strings for this context. Falls back to English when no
  /// localization delegates are installed (e.g. in unit tests).
  AppLocalizations get l10n =>
      AppLocalizations.of(this) ?? lookupAppLocalizations(const Locale('en'));

  bool get isReducedMotion =>
      MediaQuery.maybeOf(this)?.disableAnimations ?? false;

  /// Returns [duration] if motion is allowed, [Duration.zero] otherwise.
  /// Useful for `AnimatedContainer`, `AnimatedSwitcher`, etc.
  Duration motionDuration(Duration duration) =>
      isReducedMotion ? Duration.zero : duration;

  TextStyle ts(
    double size, {
    TextStyle? from,
    Color? color,
    FontWeight? fontWeight,
    double? letterSpacing,
    double? height,
    TextDecoration? decoration,
    FontStyle? fontStyle,
    bool tabular = false,
  }) {
    final t = Theme.of(this).textTheme;
    final TextStyle base;
    if (from != null) {
      base = from;
    } else if (size >= 30) {
      base = t.headlineLarge!;
    } else if (size >= 26) {
      base = t.headlineMedium!;
    } else if (size >= 24) {
      base = t.headlineSmall!;
    } else if (size >= 20) {
      base = t.titleLarge!;
    } else if (size >= 17) {
      base = t.bodyLarge!;
    } else if (size >= 16) {
      base = t.titleMedium!;
    } else if (size >= 15) {
      base = t.bodyMedium!;
    } else if (size >= 14) {
      base = t.titleSmall!;
    } else if (size >= 13) {
      base = t.bodySmall!;
    } else if (size >= 12) {
      base = t.labelMedium!;
    } else if (size >= 11) {
      base = t.labelSmall!;
    } else {
      base =
          Theme.of(this).extension<AppTypographyTheme>()?.labelMicro ??
          t.labelSmall!.copyWith(fontSize: 10);
    }
    return base.copyWith(
      fontSize: size,
      color: color,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
      height: height,
      decoration: decoration,
      fontStyle: fontStyle,
      fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
    );
  }

  bool get isCompactView {
    final s = getScreenSize(this);
    return s == ScreenSize.smallPhone || s == ScreenSize.phone;
  }

  bool get isTabletView {
    final s = getScreenSize(this);
    return s == ScreenSize.smallTablet || s == ScreenSize.largeTablet;
  }

  bool get isDesktopView => getScreenSize(this) == ScreenSize.desktop;

  double get spacing => responsiveSpacing(this);

  EdgeInsets get horizontalPadding => responsiveHorizontalPadding(this);

  EdgeInsets get cardEdgePadding => EdgeInsets.all(responsiveCardPadding(this));

  double gridColumns({
    double narrow = 1,
    double medium = 2,
    double wide = 3,
    double xwide = 4,
  }) {
    final w = MediaQuery.sizeOf(this).width;
    if (w < 600) return narrow;
    if (w < 840) return medium;
    if (w < 1200) return wide;
    return xwide;
  }

  void dismissKeyboard() => FocusScope.of(this).unfocus();

  InputDecoration inputDecoration({
    String? hintText,
    String? labelText,
    Widget? prefixIcon,
    Widget? suffixIcon,
    String? helperText,
    String? errorText,
    String? prefixText,
    String? suffixText,
    EdgeInsetsGeometry? contentPadding,
  }) {
    final theme = Theme.of(this);
    return InputDecoration(
      hintText: hintText,
      labelText: labelText,
      prefixIcon: prefixIcon != null
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: kSpacing12),
              child: prefixIcon,
            )
          : null,
      prefixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      suffixIcon: suffixIcon != null
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: kSpacing12),
              child: suffixIcon,
            )
          : null,
      suffixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      helperText: helperText,
      errorText: errorText,
      prefixText: prefixText,
      suffixText: suffixText,
      filled: true,
      fillColor: isDark ? AppTheme.surfaceHighDark : const Color(0xFFFFFFFF),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusInput),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusInput),
        borderSide: BorderSide(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.05),
          width: 0.8,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusInput),
        borderSide: BorderSide(color: theme.colorScheme.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusInput),
        borderSide: BorderSide(color: theme.colorScheme.error, width: 1.0),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusInput),
        borderSide: BorderSide(color: theme.colorScheme.error, width: 1.5),
      ),
      contentPadding:
          contentPadding ??
          const EdgeInsets.symmetric(
            horizontal: kSpacing16,
            vertical: kSpacing14,
          ),
      labelStyle: theme.textTheme.bodyMedium?.copyWith(
        color: appColors.textMedium,
      ),
      floatingLabelStyle: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.primary,
      ),
      errorStyle: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.error,
      ),
      hintStyle: theme.textTheme.bodyMedium?.copyWith(color: appColors.textLow),
    );
  }

  EdgeInsets get viewPadding => MediaQuery.viewPaddingOf(this);
  double get keyboardInset => MediaQuery.viewInsetsOf(this).bottom;
  double get bottomInset => MediaQuery.paddingOf(this).bottom;
  double get topInset => MediaQuery.paddingOf(this).top;
}

class PageScaffold extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final bool resizeToAvoidBottomInset;
  final Color? backgroundColor;
  final bool dismissKeyboardOnTap;

  const PageScaffold({
    super.key,
    required this.child,
    this.padding,
    this.resizeToAvoidBottomInset = true,
    this.backgroundColor,
    this.dismissKeyboardOnTap = true,
  });

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? Theme.of(context).scaffoldBackgroundColor;
    return GestureDetector(
      onTap: dismissKeyboardOnTap ? () => context.dismissKeyboard() : null,
      child: Container(
        color: bg,
        child: SafeArea(
          child: Padding(
            padding: padding ?? context.horizontalPadding,
            child: child,
          ),
        ),
      ),
    );
  }
}

class FormScaffold extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final bool resizeToAvoidBottomInset;
  final bool safeTop;

  const FormScaffold({
    super.key,
    required this.child,
    this.padding,
    this.resizeToAvoidBottomInset = true,
    this.safeTop = true,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => context.dismissKeyboard(),
      child: SafeArea(
        top: safeTop,
        bottom: false,
        child: SingleChildScrollView(
          padding: padding ?? context.horizontalPadding,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: child,
        ),
      ),
    );
  }
}

class ResponsiveCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? borderRadius;
  final Color? color;
  final List<BoxShadow>? boxShadow;

  const ResponsiveCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.borderRadius,
    this.color,
    this.boxShadow,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rp = responsiveCardPadding(context);
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: color ?? theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(
          borderRadius ?? AppTheme.radiusHero,
        ),
        boxShadow:
            boxShadow ??
            [
              BoxShadow(
                color: Theme.of(context)
                    .extension<AppColorsTheme>()!
                    .shadowSubtle,
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
      ),
      child: Padding(padding: padding ?? EdgeInsets.all(rp), child: child),
    );
  }
}
