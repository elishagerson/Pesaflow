import 'package:pesaflow/core/boot/boot_controller.dart';
import 'package:pesaflow/core/theme/motion_constants.dart';
import 'package:pesaflow/presentation/splash/pesa_splash.dart';
import 'package:material_ui/material_ui.dart';

/// Holds the branded splash above [child] until the app owns the handoff.
///
/// The app is built underneath the whole time so its first frame is ready when
/// the splash fades. [dismissed] is owned by the caller — the boot chain only
/// reports readiness to [PesaSplash]; it never decides when the splash leaves.
class SplashGate extends StatelessWidget {
  final BootController bootController;
  final bool dismissed;
  final VoidCallback onComplete;
  final Widget child;

  const SplashGate({
    super.key,
    required this.bootController,
    required this.dismissed,
    required this.onComplete,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        IgnorePointer(
          ignoring: dismissed,
          child: AnimatedSwitcher(
            duration: MotionTokens.durationSplashHandoff,
            switchOutCurve: MotionTokens.curveExit,
            transitionBuilder: (child, animation) {
              return FadeTransition(opacity: animation, child: child);
            },
            child: dismissed
                ? const SizedBox.shrink(key: ValueKey('splash_gone'))
                : PesaSplash(
                    key: const ValueKey('splash'),
                    bootController: bootController,
                    onComplete: onComplete,
                  ),
          ),
        ),
      ],
    );
  }
}
