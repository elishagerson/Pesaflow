import 'package:flutter/animation.dart';

/// Centralized motion design tokens for PesaFlow.
///
/// every interaction should
/// feel physical, purposeful, and invisible — not decorative.
///
/// Usage:
/// ```dart
/// _controller.animateWith(
///   SpringSimulation(kSpringSnappy, 0.0, 1.0, 0.0),
/// );
/// ```
class MotionTokens {
  MotionTokens._();

  // ── Spring Descriptions ──────────────────────────────────────────────
  // Named springs for consistent physics across the app.

  /// Snappy spring for buttons, taps, and quick interactions.
  /// Fast settle, minimal overshoot — feels responsive and precise.
  static const SpringDescription springSnappy = SpringDescription(
    mass: 0.8,
    stiffness: 350.0,
    damping: 22.0,
  );

  /// Bouncy spring for celebrations and emphasis moments.
  /// Noticeable overshoot — use sparingly for emphasis.
  static const SpringDescription springBouncy = SpringDescription(
    mass: 0.6,
    stiffness: 200.0,
    damping: 12.0,
  );

  /// Stiff spring for quick settle with no visible overshoot.
  /// Used for list item stagger and subtle position corrections.
  static const SpringDescription springStiff = SpringDescription(
    mass: 1.0,
    stiffness: 400.0,
    damping: 28.0,
  );

  // ── Durations ────────────────────────────────────────────────────────
  // For tween-based animations where springs aren't appropriate.

  /// Ultra-fast feedback (press-down scale).
  static const Duration durationFast = Duration(milliseconds: 100);

  /// Micro-interaction feedback (selection pills, thumb size changes,
  /// list scroll-into-view nudges) — fast, but with room to read motion.
  static const Duration durationMicro = Duration(milliseconds: 150);

  /// Standard transitions (crossfades, simple state changes).
  static const Duration durationNormal = Duration(milliseconds: 250);

  /// Deliberate transitions (expand/collapse, content reveal).
  static const Duration durationSlow = Duration(milliseconds: 400);

  /// Sheet and dialog entrance.
  static const Duration durationSheet = Duration(milliseconds: 280);

  /// Exit/dismiss animations — always faster than entrance.
  static const Duration durationExit = Duration(milliseconds: 200);

  /// Screen/sheet entrance transitions (push).
  static const Duration durationEntrance = Duration(milliseconds: 240);

  /// Screen/sheet dismiss transitions (pop).
  static const Duration durationDismiss = Duration(milliseconds: 220);

  /// Progress bar and data-driven animations.
  static const Duration durationProgress = Duration(milliseconds: 800);

  /// Post-save navigation delay (e.g. pop after form save).
  static const Duration durationDelayedNav = Duration(milliseconds: 0);

  /// Long progress animations (overall dashboard progress, etc.).
  static const Duration durationLongProgress = Duration(milliseconds: 1000);

  /// Skeleton shimmer sweep cycle.
  static const Duration durationShimmer = Duration(milliseconds: 1500);

  // ── Splash (First Light) ─────────────────────────────────────────────
  static const Duration durationSplashMin = Duration(milliseconds: 1200);
  static const Duration durationSplashHandoff = Duration(milliseconds: 220);

  /// One traced revolution of the mark's ring.
  static const Duration durationSplashTrace = Duration(milliseconds: 560);

  /// The slash's single stroke.
  static const Duration durationSplashSlash = Duration(milliseconds: 200);
  static const Duration durationSplashBloom = Duration(milliseconds: 400);
  static const Duration durationSplashLockup = Duration(milliseconds: 300);
  static const Duration durationSplashLoaderMorph = Duration(
    milliseconds: 1600,
  );
  static const Duration durationSplashLoaderResolve = Duration(
    milliseconds: 180,
  );
  static const Curve curveSplashTrace = Curves.easeOutCubic;

  // ── Curves ──────────────────────────────────────────────────────────
  // Named curves for consistent easing across the app.

  /// Standard entrance curve — fast deceleration.
  static const Curve curveEntrance = Curves.easeOutCubic;

  /// Exit/dismiss curve — fast acceleration out.
  static const Curve curveExit = Curves.easeInCubic;

  /// Standard state-change curve.
  static const Curve curveStandard = Curves.easeOutCubic;

  // ── Scale Factors ────────────────────────────────────────────────────
  // Press-down scale targets for different surface types.

  /// Standard button/interactive element press scale.
  static const double scalePress = 0.96;

  /// Card press — subtler to preserve content readability.
  static const double scaleCardPress = 0.98;

  /// FAB press — deeper to feel "pushable".
  static const double scaleFabPress = 0.92;

  /// Opacity dim during press — subtle tactile depth cue.
  static const double opacityPress = 0.85;

  // ── Stagger Timing ──────────────────────────────────────────────────

  /// Delay between consecutive stagger items (milliseconds).
  static const double staggerDelayMs = 30.0;

  /// Maximum total stagger delay — after this, items appear together.
  static const Duration staggerMaxDelay = Duration(milliseconds: 300);

  /// Slide offset for stagger entrance (fraction of container height).
  static const double staggerSlideOffset = 0.08;

  // ── Thresholds ───────────────────────────────────────────────────────

  /// Minimum fling velocity to trigger sheet dismiss (px/s).
  static const double sheetDismissVelocity = 400.0;

  /// Sheet drag fraction of height to trigger dismiss (without fling).
  static const double sheetDismissFraction = 0.4;

  /// Upward fling velocity threshold — snaps sheet to full open (px/s).
  static const double sheetSnapUpVelocity = -400.0;
}
