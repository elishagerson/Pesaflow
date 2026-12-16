import 'dart:async';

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
/// A single 1200ms brand beat draws the mark: the ring inks once, clockwise
/// from 12 o'clock (140–700ms), the slash follows as one stroke (620–820ms)
/// and the light gathers behind it, then the wordmark rises into place
/// (780–1040ms). Each element moves once; nothing reverses, bounces or
/// shimmers. At the end of the beat the splash hands over to boot: a ready app
/// completes immediately, a slow boot shows the morphing loader with the
/// current stage, and a watchdog stall holds for 500ms before handing off
/// offline.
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

  /// The bloom: dark until the ring closes, then light gathers behind the mark
  /// and peaks as the slash lands (600–780ms), settling to a quiet 0.10 hold by
  /// 1000ms. One rise, one fall. Reduced motion never blooms.
  double _bloomAt(double t) {
    if (_reduceMotion) return 0;
    if (t <= 600) return 0;
    if (t >= 1000) return 0.10;
    if (t < 780) {
      return 0.38 * Curves.easeOutSine.transform(_seg(t, 600, 780));
    }
    return 0.38 - 0.28 * Curves.easeInOutSine.transform(_seg(t, 780, 1000));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _intro,
      builder: (context, _) {
        final t = _intro.value * _timelineMs;

        // One traced revolution: the ring inks from 12 o'clock, clockwise,
        // and the mark settles from 0.97 to its true size over the same beat.
        final trace = MotionTokens.curveSplashTrace.transform(
          _seg(t, 140, 700),
        );
        final scale = 0.97 + 0.03 * trace;
        // The slash follows the closed ring with one stroke of its own.
        final slash = MotionTokens.curveSplashTrace.transform(
          _seg(t, 620, 820),
        );
        final bloom = _bloomAt(t);
        final wordIn = MotionTokens.curveEntrance.transform(_seg(t, 780, 1040));
        final tagline = _seg(t, 980, 1160);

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
                                        scale: scale,
                                        ringDraw: trace,
                                        slashProgress: slash,
                                      ),
                              ),
                            ),
                            const SizedBox(height: kSpacing20),
                            SplashLockup(
                              wordmarkOpacity: _showLoader ? 0.6 : wordIn,
                              taglineOpacity: tagline,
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
