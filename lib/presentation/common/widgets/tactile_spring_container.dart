import 'package:material_ui/material_ui.dart';
import 'package:pesaflow/core/theme/motion_constants.dart';
import 'package:pesaflow/presentation/common/widgets/motion/haptic_pattern.dart';
import 'package:pesaflow/presentation/common/widgets/motion/motion_aware.dart';

/// A press-interactive container with physics-based spring scale + opacity dim.
///
/// Provides a consistent tactile feel:
/// - Press-down: quick ease to [scaleFactor] + subtle opacity dim
/// - Release: spring-back to 1.0 (haptic fires on release, confirming action)
/// - Reduced motion: instant state changes, no spring physics
class TactileSpringContainer extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scaleFactor;

  /// Optional haptic type to fire on tap-up (not tap-down).
  /// Defaults to [HapticType.selection] when [onTap] is provided.
  final HapticType? haptic;

  /// Optional semantic label for accessibility (VoiceOver / TalkBack).
  final String? semanticLabel;

  /// Whether this widget should be announced as a button by screen readers.
  /// Defaults to `true` when [onTap] is non-null.
  final bool? semanticButton;

  /// Optional background color shown instantly on press-down (Apple-style selection tint).
  /// When non-null, the container gets this background color at [selectedOpacity] opacity on touch.
  final Color? selectedColor;

  /// Opacity of the selection highlight. Defaults to 0.08 (Apple's default).
  final double selectedOpacity;

  /// When true, press feedback is a [selectedColor] background highlight only —
  /// no scale and no opacity dim. Use for full-width list rows, which must not
  /// scale (it clips siblings and reads as a card, not a row). Buttons and
  /// cards keep the default spring scale. Defaults to false.
  final bool highlightOnly;

  /// Minimum edge length of the touch target, in logical pixels.
  ///
  /// Apple HIG requires interactive targets to be at least 44pt. The visual
  /// [child] keeps its intrinsic size and is centred; only the *hit area* grows
  /// to meet the minimum. Larger children are left untouched.
  ///
  /// Set to `0` to opt out — e.g. a tappable sliver that already sits inside a
  /// row whose own hit area already satisfies the guideline.
  final double minTapSize;

  const TactileSpringContainer({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scaleFactor = MotionTokens.scalePress,
    this.haptic,
    this.semanticLabel,
    this.semanticButton,
    this.selectedColor,
    this.selectedOpacity = 0.08,
    this.highlightOnly = false,
    this.minTapSize = 44,
  });

  @override
  State<TactileSpringContainer> createState() => _TactileSpringContainerState();
}

class _TactileSpringContainerState extends State<TactileSpringContainer>
    with SingleTickerProviderStateMixin, MotionAwareMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _opacityAnimation;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    // Unbounded so underdamped springSnappy can overshoot 0.0 naturally
    // instead of clipping flat at scale 1.0.
    _controller = AnimationController.unbounded(vsync: this, value: 0.0);
    _scaleAnimation = Tween<double>(
      begin: 1.0,
      end: widget.scaleFactor,
    ).animate(_controller);
    _opacityAnimation = Tween<double>(
      begin: 1.0,
      end: MotionTokens.opacityPress,
    ).animate(_controller);
  }

  @override
  void didUpdateWidget(covariant TactileSpringContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.scaleFactor != oldWidget.scaleFactor) {
      _scaleAnimation = Tween<double>(
        begin: 1.0,
        end: widget.scaleFactor,
      ).animate(_controller);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _pressDown() {
    if (widget.onTap == null && widget.onLongPress == null) return;
    setState(() => _isPressed = true);
    tweenAnimate(_controller, 1.0, duration: MotionTokens.durationFast);
  }

  void _springBack() {
    if (widget.onTap == null && widget.onLongPress == null) return;
    setState(() => _isPressed = false);
    // For quick taps (< 50ms), impart a small positive velocity so the spring
    // completes a smooth tactile dip-and-rebound without a 1-frame value snap.
    final current = _controller.value;
    final velocity = current < 0.2 ? 3.0 : 0.0;
    springAnimate(
      _controller,
      MotionTokens.springSnappy,
      current,
      0.0,
      velocity: velocity,
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasButton =
        widget.semanticButton ??
        (widget.onTap != null || widget.onLongPress != null);
    // Haptic only fires when a tap action actually exists — an inert or
    // long-press-only container must not vibrate on a plain tap.
    final effectiveHaptic = widget.onTap == null
        ? null
        : (widget.haptic ?? HapticType.selection);
    final isInteractive = widget.onTap != null || widget.onLongPress != null;

    // Grow the touch target to the 44pt HIG minimum without altering the
    // visual size of the child. A Stack centres the child inside the minimum
    // box and, because it sizes to the largest child under the incoming
    // constraints, stays inert for children that already exceed it.
    final visual = (isInteractive && widget.minTapSize > 0)
        ? ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: widget.minTapSize,
              minHeight: widget.minTapSize,
            ),
            child: Stack(alignment: Alignment.center, children: [widget.child]),
          )
        : widget.child;

    final core = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _pressDown(),
      onTapUp: (_) {
        if (effectiveHaptic != null) triggerHaptic(effectiveHaptic);
        _springBack();
        widget.onTap?.call();
      },
      onTapCancel: () => _springBack(),
      onLongPress: widget.onLongPress != null
          ? () {
              triggerHaptic(HapticType.impact);
              _springBack();
              widget.onLongPress!();
            }
          : null,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final highlight = _isPressed && widget.selectedColor != null
              ? widget.selectedColor!.withValues(alpha: widget.selectedOpacity)
              : null;
          if (widget.highlightOnly) {
            return Container(color: highlight, child: child);
          }
          return Opacity(
            opacity: _opacityAnimation.value.clamp(0.0, 1.0),
            child: ScaleTransition(
              scale: _scaleAnimation,
              child: Container(color: highlight, child: child),
            ),
          );
        },
        child: visual,
      ),
    );

    if (widget.semanticLabel == null && !hasButton) return core;
    return Semantics(
      label: widget.semanticLabel,
      button: hasButton,
      enabled: widget.onTap != null || widget.onLongPress != null,
      child: core,
    );
  }
}
