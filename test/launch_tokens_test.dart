// test/launch_tokens_test.dart
import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pesaflow/core/theme/launch_tokens.dart';
import 'package:pesaflow/core/theme/motion_constants.dart';

double _channel(double c) =>
    c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

double _luminance(Color c) =>
    0.2126 * _channel(c.r) + 0.7152 * _channel(c.g) + 0.0722 * _channel(c.b);

double _contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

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
    expect(_contrast(LaunchTokens.mark, LaunchTokens.field), greaterThan(4.5));
    expect(_contrast(LaunchTokens.light, LaunchTokens.field), greaterThan(4.5));
    final tagline = Color.alphaBlend(LaunchTokens.tagline, LaunchTokens.field);
    expect(_contrast(tagline, LaunchTokens.field), greaterThan(4.5));
  });

  test('splash motion values are pinned', () {
    expect(MotionTokens.durationSplashMin, const Duration(milliseconds: 1200));
    expect(
      MotionTokens.durationSplashHandoff,
      const Duration(milliseconds: 220),
    );
    expect(MotionTokens.durationSplashSpin, const Duration(milliseconds: 340));
    expect(MotionTokens.durationSplashBloom, const Duration(milliseconds: 400));
    expect(
      MotionTokens.durationSplashLockup,
      const Duration(milliseconds: 300),
    );
    expect(
      MotionTokens.durationSplashSpecular,
      const Duration(milliseconds: 180),
    );
    expect(
      MotionTokens.durationSplashLoaderMorph,
      const Duration(milliseconds: 1600),
    );
    expect(
      MotionTokens.durationSplashLoaderResolve,
      const Duration(milliseconds: 180),
    );
    expect(MotionTokens.curveSplashSpin, Curves.easeOutCubic);
  });
}
