import 'package:material_ui/material_ui.dart';
import 'package:pesaflow/core/theme/app_theme.dart';
import 'package:pesaflow/core/theme/launch_tokens.dart';

/// The splash wordmark.
///
/// One [Text.rich] carries the whole `pesaflow` wordmark so the two brand tones
/// can never drift apart. Nothing sits beneath it: the splash is the mark and
/// the wordmark, and any status is left to the loader and the live region.
class SplashLockup extends StatelessWidget {
  const SplashLockup({super.key, required this.wordmarkOpacity});

  /// Opacity of the wordmark, driven by the splash timeline.
  final double wordmarkOpacity;

  /// How far the wordmark rises as it fades in, in logical pixels.
  static const double _riseDistance = 8;

  @override
  Widget build(BuildContext context) {
    final wordmark = wordmarkOpacity.clamp(0.0, 1.0);

    return ExcludeSemantics(
      child: Transform.translate(
        // The rise rides the fade, so the entrance is a single gesture.
        offset: Offset(0, _riseDistance * (1 - wordmark)),
        child: Opacity(opacity: wordmark, child: _buildWordmark()),
      ),
    );
  }

  Widget _buildWordmark() {
    return const Text.rich(
      TextSpan(
        style: TextStyle(
          fontFamily: AppTheme.fontText,
          fontSize: 34,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.8,
          height: 1.0,
        ),
        children: [
          TextSpan(
            text: 'pesa',
            style: TextStyle(color: LaunchTokens.light),
          ),
          TextSpan(
            text: 'flow',
            style: TextStyle(color: LaunchTokens.mark),
          ),
        ],
      ),
      key: Key('splash_wordmark'),
    );
  }
}
