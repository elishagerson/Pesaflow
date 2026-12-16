// test/launch_tokens_test.dart
import 'package:flutter/animation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pesaflow/core/theme/launch_tokens.dart';
import 'package:pesaflow/core/theme/motion_constants.dart';

import './support/contrast.dart';

void main() {
  test('launch palette is pinned', () {
    expect(LaunchTokens.field, const Color(0xFF0B1622));
    expect(LaunchTokens.fieldDeep, const Color(0xFF070B11));
    expect(LaunchTokens.light, const Color(0xFF38BDF8));
    expect(LaunchTokens.mark, const Color(0xFFF8FAFC));
    expect(LaunchTokens.markGhost, const Color(0x38F8FAFC));
    expect(LaunchTokens.tagline, const Color(0x8CF8FAFC));
    expect(LaunchTokens.markSize, 108);
    expect(LaunchTokens.markDesktopSize, 128);
    expect(LaunchTokens.markStroke, 4.5);
    expect(LaunchTokens.ringRadiusFactor, 0.34);
    expect(LaunchTokens.slashHalfLengthFactor, 0.64);
  });

  test('mark, cyan and tagline meet contrast on the field', () {
    expect(contrast(LaunchTokens.mark, LaunchTokens.field), greaterThan(4.5));
    expect(contrast(LaunchTokens.light, LaunchTokens.field), greaterThan(4.5));
    final tagline = Color.alphaBlend(LaunchTokens.tagline, LaunchTokens.field);
    expect(contrast(tagline, LaunchTokens.field), greaterThan(4.5));
  });

  test('splash motion values are pinned', () {
    expect(MotionTokens.durationSplashMin, const Duration(milliseconds: 1200));
    expect(
      MotionTokens.durationSplashHandoff,
      const Duration(milliseconds: 220),
    );
    expect(
      MotionTokens.durationSplashTrace,
      const Duration(milliseconds: 560),
    );
    expect(
      MotionTokens.durationSplashSlash,
      const Duration(milliseconds: 200),
    );
    expect(MotionTokens.durationSplashBloom, const Duration(milliseconds: 400));
    expect(
      MotionTokens.durationSplashLockup,
      const Duration(milliseconds: 300),
    );
    expect(
      MotionTokens.durationSplashLoaderMorph,
      const Duration(milliseconds: 1600),
    );
    expect(
      MotionTokens.durationSplashLoaderResolve,
      const Duration(milliseconds: 180),
    );
    expect(MotionTokens.curveSplashTrace, Curves.easeOutCubic);
  });
}
