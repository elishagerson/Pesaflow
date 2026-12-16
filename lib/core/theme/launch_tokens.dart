import 'package:flutter/painting.dart';

/// The launch surface's palette.
///
/// These are the app's own dark-surface tokens, not a separate brand palette:
/// the field is `AppTheme.surfaceDark`, the mark is slate-50, and the bloom's
/// accent is the lifted slate brand primary. Nothing here may be a semantic
/// colour — the splash must never read as an income, expense or transfer.
abstract final class LaunchTokens {
  /// `AppTheme.surfaceDark` — the dark canvas the product itself uses.
  static const Color field = Color(0xFF11141A);

  /// One step below [field], for the bloom's outer falloff.
  static const Color fieldDeep = Color(0xFF0A0C10);

  /// `AppTheme.brandPrimaryDark` — the lifted slate accent.
  static const Color light = Color(0xFF9FABB8);

  static const Color mark = Color(0xFFF8FAFC);
  static const Color markGhost = Color(0x38F8FAFC); // 22% white
  static const double markSize = 108;
  static const double markDesktopSize = 128;
  static const double markStroke = 4.5;
  static const double ringRadiusFactor = 0.34;
  static const double slashHalfLengthFactor = 0.64;
}
