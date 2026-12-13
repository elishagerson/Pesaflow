import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:pesaflow/core/boot/boot_controller.dart';
import 'package:pesaflow/core/theme/launch_tokens.dart';
import 'package:pesaflow/core/theme/motion_constants.dart';
import 'package:pesaflow/core/utils/context_extensions.dart';
import 'package:pesaflow/core/utils/spacing.dart';
import 'package:pesaflow/presentation/common/widgets/motion/pesa_loader.dart';
import 'package:pesaflow/presentation/splash/widgets/pesa_mark.dart';
import 'package:pesaflow/presentation/splash/widgets/splash_lockup.dart';

/// The cold-start moment, coupled to [BootController].
///
/// A single 1200ms brand beat draws and settles the mark, blooms the field,
/// locks in the wordmark and sweeps its specular highlight. At the end of the
/// beat the splash hands over to boot: a ready app completes immediately, a
/// slow boot shows the morphing loader with the current stage, and a watchdog
/// stall holds for 500ms before handing off offline.
///
/// Reduced motion collapses the beat to a static lockup, skips haptics and
/// completes after a 500ms hold. The splash owns the live-region semantics for
/// the whole frame; the art and lockup stay decorative.
class PesaSplash extends StatefulWidget {
  final BootController bootController;
  final VoidCallback onComplete;

  const PesaSplash({
    super.key,
    required this.bootController,
    required this.onComplete,
  });

  @override
  State<PesaSplash> createState() => _PesaSplashState();
}

class _PesaSplashState extends State<PesaSplash> with TickerProviderStateMixin {
  static const double _timelineMs = 1200;
  static const double _hapticAtMs = 820;

  static final TweenSequence<double> _bloomSequence = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0.0, end: 0.50), weight: 1),
    TweenSequenceItem(tween: Tween(begin: 0.50, end: 0.15), weight: 1),
  ]);

  late final AnimationController _intro;

  bool _started = false;
  bool _reduceMotion = false;
  bool _brandBeatDone = false;
  bool _showLoader = false;
  bool _done = false;
  bool _hapticSent = false;

  Timer? _reducedTimer;
  Timer? _resolveTimer;
  Timer? _stallTimer;

  @override
  void initState() {
    super.initState();
    _intro = AnimationController(
      vsync: this,
      duration: MotionTokens.durationSplashMin,
    )..addListener(_onIntroTick);
    widget.bootController.addListener(_onBootChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _reduceMotion = context.isReducedMotion;

    if (_reduceMotion) {
      _intro.value = 1;
      _reducedTimer = Timer(const Duration(milliseconds: 500), () {
        _brandBeatDone = true;
        _evaluate();
      });
    } else {
      _intro.forward();
    }
  }

  @override
  void dispose() {
    widget.bootController.removeListener(_onBootChanged);
    _reducedTimer?.cancel();
    _resolveTimer?.cancel();
    _stallTimer?.cancel();
    _intro.dispose();
    super.dispose();
  }

  void _onIntroTick() {
    if (_reduceMotion) return;

    if (!_hapticSent && _intro.value * _timelineMs >= _hapticAtMs) {
      _hapticSent = true;
      HapticFeedback.lightImpact();
    }

    // A ticker at exactly its duration is not "done" until a later frame
    // advances past it, so the brand beat completes on the value, not on the
    // ticker's completion future.
    if (!_brandBeatDone && _intro.value >= 1) {
      _brandBeatDone = true;
      _evaluate();
    }
  }

  void _onBootChanged() {
    if (!mounted) return;
    // The stage label lives behind the splash's single live region, so a
    // stage change must rebuild the lockup even when the loader is already up.
    if (_showLoader && !_done) setState(() {});
    _evaluate();
  }

  /// Decides the next beat once the brand beat has landed.
  ///
  /// A stalled handoff owns its own completion timer, so a late [BootStage.ready]
  /// can never shorten it.
  void _evaluate() {
    if (!mounted ||
        _done ||
        !_brandBeatDone ||
        _stallTimer != null ||
        _resolveTimer != null) {
      return;
    }

    final boot = widget.bootController;

    if (boot.isStalled) {
      _revealLoader();
      _stallTimer = Timer(const Duration(milliseconds: 500), _finish);
      return;
    }

    if (boot.isReady) {
      if (_showLoader) {
        // Crossfade back to the mark before handoff.
        setState(() => _showLoader = false);
        _resolveTimer = Timer(
          MotionTokens.durationSplashLoaderResolve,
          _finish,
        );
      } else {
        _finish();
      }
      return;
    }

    _revealLoader();
  }

  void _revealLoader() {
    if (_showLoader) return;
    setState(() => _showLoader = true);
  }

  void _finish() {
    if (!mounted || _done) return;
    _done = true;
    widget.onComplete();
  }

  String _liveLabel(BuildContext context) =>
      _showLoader ? _stageLabel(context) : context.l10n.splash_starting;

  String _stageLabel(BuildContext context) {
    final l10n = context.l10n;
    switch (widget.bootController.stage) {
      case BootStage.openingLedger:
        return l10n.splash_stage_opening_ledger;
      case BootStage.preparing:
        return l10n.splash_stage_preparing;
      case BootStage.finishing:
        return l10n.splash_stage_finishing;
      case BootStage.stalled:
        return l10n.splash_stage_stalled;
      case BootStage.ready:
        return l10n.splash_starting;
    }
  }

  /// The bloom: `TweenSequence` 0 → 0.50 (220–420ms) → 0.15 (420–620ms),
  /// held at zero before and 0.15 after. Reduced motion never blooms.
  double _bloomAt(double t) {
    if (_reduceMotion) return 0;
    if (t <= 220) return 0;
    if (t >= 620) return 0.15;
    return _bloomSequence.transform(_seg(t, 220, 620));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _intro,
      builder: (context, _) {
        final t = _intro.value * _timelineMs;

        final ringAlpha = 0.22 + 0.78 * _seg(t, 90, 300);
        // 1.15 turns, then the residual rotation decays to exactly zero across
        // the settle window so the app always lands on the mark's true angle.
        final spin =
            1.15 *
            2 *
            math.pi *
            MotionTokens.curveSplashSpin.transform(_seg(t, 90, 430)) *
            (1 - _seg(t, 520, 820));
        final preSettleScale = 1.0 - 0.24 * _seg(t, 90, 430);
        final settleScale =
            0.76 + 0.24 * Curves.easeOutBack.transform(_seg(t, 520, 820));
        final scale = t < 520 ? preSettleScale : settleScale;
        final slash = _seg(t, 300, 430);
        final sweep = _seg(t, 90, 430);
        // The sweep travels 90–430ms then fades out by 620ms. Reduced motion
        // never shows it, so the static lockup renders a clean ring.
        final sweepOpacity = _reduceMotion ? 0.0 : 1 - _seg(t, 430, 620);
        final bloom = _bloomAt(t);
        final wordIn = MotionTokens.curveEntrance.transform(_seg(t, 700, 1000));
        final tagline = _seg(t, 820, 1000);
        final specular = _seg(t, 900, 1080);

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light.copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
          ),
          child: ColoredBox(
            color: LaunchTokens.field,
            child: RepaintBoundary(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  IgnorePointer(
                    child: CustomPaint(painter: _BloomPainter(glow: bloom)),
                  ),
                  Semantics(
                    liveRegion: true,
                    label: _liveLabel(context),
                    child: ExcludeSemantics(
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: LaunchTokens.markSize,
                              height: LaunchTokens.markSize,
                              child: AnimatedSwitcher(
                                duration: _reduceMotion
                                    ? Duration.zero
                                    : MotionTokens.durationSplashLoaderResolve,
                                child: _showLoader
                                    ? PesaLoader(
                                        key: const ValueKey('splash_loader'),
                                        size: 72,
                                        reduceMotion: _reduceMotion,
                                      )
                                    : PesaMark(
                                        key: const ValueKey('splash_mark'),
                                        size: LaunchTokens.markSize,
                                        color: LaunchTokens.mark,
                                        ringAlpha: ringAlpha,
                                        rotation: _reduceMotion ? 0 : spin,
                                        scale: scale,
                                        sweepProgress: sweep,
                                        slashProgress: slash,
                                        glow: bloom,
                                        sweepOpacity: sweepOpacity,
                                      ),
                              ),
                            ),
                            const SizedBox(height: kSpacing20),
                            SplashLockup(
                              wordmarkOpacity: _showLoader ? 0.6 : wordIn,
                              taglineOpacity: tagline,
                              specularProgress: specular,
                              tagline: context.l10n.splash_tagline
                                  .toUpperCase(),
                              stageLabel: _showLoader
                                  ? _stageLabel(context)
                                  : null,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Normalised progress through [from]..[to] within the 1200ms timeline.
  static double _seg(double t, double from, double to) =>
      ((t - from) / (to - from)).clamp(0.0, 1.0);
}

/// The expanding radial light behind the mark.
class _BloomPainter extends CustomPainter {
  const _BloomPainter({required this.glow});

  final double glow;

  @override
  void paint(Canvas canvas, Size size) {
    if (glow <= 0) return;
    final center = size.center(Offset.zero);
    final radius = size.longestSide * 0.75;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            LaunchTokens.light.withValues(alpha: 0.32 * glow),
            LaunchTokens.fieldDeep.withValues(alpha: 0.10 * glow),
            LaunchTokens.fieldDeep.withValues(alpha: 0),
          ],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _BloomPainter old) => old.glow != glow;
}
