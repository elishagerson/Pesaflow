import 'package:material_ui/material_ui.dart';
import 'package:pesaflow/core/theme/app_theme.dart';
import 'package:pesaflow/core/theme/launch_tokens.dart';

/// The splash wordmark lockup.
///
/// One [Text.rich] carries the whole `pesaflow` wordmark so the two brand
/// colours can never drift apart, and a fixed-height slot beneath it holds
/// either the tagline or the live stage label. The slot keeps its height when
/// the two swap, so the wordmark never moves.
class SplashLockup extends StatelessWidget {
  const SplashLockup({
    super.key,
    required this.wordmarkOpacity,
    required this.taglineOpacity,
    required this.specularProgress,
    required this.tagline,
    this.stageLabel,
  });

  /// Opacity of the wordmark, driven by the splash timeline.
  final double wordmarkOpacity;

  /// Opacity of the tagline/stage slot, driven by the splash timeline.
  final double taglineOpacity;

  /// Progress of the specular sweep across the wordmark, 0..1.
  final double specularProgress;

  /// The tagline shown while no stage is in flight.
  final String tagline;

  /// When non-null, replaces [tagline] in the same reserved slot.
  final String? stageLabel;

  /// Height reserved for the tagline/stage line, in logical pixels.
  static const double _slotHeight = 28;

  @override
  Widget build(BuildContext context) {
    final stage = stageLabel;

    return ExcludeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Opacity(
            opacity: wordmarkOpacity.clamp(0.0, 1.0),
            child: _buildWordmark(),
          ),
          SizedBox(
            height: _slotHeight,
            child: Center(
              child: Opacity(
                opacity: taglineOpacity.clamp(0.0, 1.0),
                child: stage != null
                    ? _StageLabel(label: stage)
                    : _Tagline(tagline: tagline),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The specular band for [sweep] in 0..1.
  ///
  /// Both ends are transparent so the [ShaderMask] overlays the wordmark's
  /// brand colours instead of repainting them; only the narrow white band
  /// lightens the glyphs as it passes.
  @visibleForTesting
  static LinearGradient specularGradient(double sweep) {
    final center = -1.0 + 2.0 * sweep.clamp(0.0, 1.0);
    return LinearGradient(
      begin: Alignment(center - 0.15, 0),
      end: Alignment(center + 0.15, 0),
      colors: [
        Colors.transparent,
        Colors.white.withValues(alpha: 0.9),
        Colors.transparent,
      ],
      stops: const [0.0, 0.5, 1.0],
    );
  }

  Widget _buildWordmark() {
    final wordmark = Text.rich(
      const TextSpan(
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
      key: const Key('splash_wordmark'),
    );

    final sweep = specularProgress.clamp(0.0, 1.0);
    if (sweep <= 0 || sweep >= 1) return wordmark;

    return ShaderMask(
      blendMode: BlendMode.srcATop,
      shaderCallback: (bounds) => specularGradient(sweep).createShader(bounds),
      child: wordmark,
    );
  }
}

class _Tagline extends StatelessWidget {
  const _Tagline({required this.tagline});

  final String tagline;

  @override
  Widget build(BuildContext context) {
    return Text(
      tagline.toUpperCase(),
      key: const Key('splash_tagline'),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: _slotStyle,
    );
  }
}

class _StageLabel extends StatelessWidget {
  const _StageLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      key: const Key('splash_stage'),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: _slotStyle,
    );
  }
}

const TextStyle _slotStyle = TextStyle(
  fontFamily: AppTheme.fontText,
  fontSize: 10,
  fontWeight: FontWeight.w600,
  letterSpacing: 2.4,
  height: 1.0,
  color: LaunchTokens.tagline,
);
