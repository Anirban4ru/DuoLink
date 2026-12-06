import 'dart:ui';

import 'package:duolink/design_system/app_colors.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrastRatio(Color fg, Color bg) {
  final la = fg.computeLuminance();
  final lb = bg.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  group('AppColors WCAG 2.2 AA luminance checks', () {
    for (final entry in <String, AppColors>{
      'light': AppColors.light,
      'dark': AppColors.dark,
    }.entries) {
      test('${entry.key} theme meets AA >= 4.5:1 text and >= 3.0:1 UI', () {
        final c = entry.value;

        expect(
          _contrastRatio(c.textPrimary, c.surfaceBase),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(c.textPrimary, c.surfaceRaised),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(c.textPrimary, c.surfaceSunken),
          greaterThanOrEqualTo(4.5),
        );

        expect(
          _contrastRatio(c.textSecondary, c.surfaceBase),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(c.textSecondary, c.surfaceRaised),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(c.textSecondary, c.surfaceSunken),
          greaterThanOrEqualTo(4.5),
        );

        expect(
          _contrastRatio(c.accentOnPrimary, c.accentPrimary),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(c.accentPrimary, c.surfaceBase),
          greaterThanOrEqualTo(3.0),
        );
        expect(
          _contrastRatio(c.accentPrimary, c.surfaceRaised),
          greaterThanOrEqualTo(4.5),
        );

        expect(
          _contrastRatio(c.bubbleOutgoingText, c.bubbleOutgoing),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(c.textPrimary, c.bubbleIncoming),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(c.textSecondary, c.bubbleIncoming),
          greaterThanOrEqualTo(4.5),
        );

        expect(
          _contrastRatio(c.statusOk, c.surfaceBase),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(c.statusOk, c.surfaceRaised),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(c.statusWarn, c.surfaceBase),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(c.statusWarn, c.surfaceRaised),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(c.statusWarn, c.surfaceSunken),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(c.statusDanger, c.surfaceBase),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(c.statusDanger, c.surfaceRaised),
          greaterThanOrEqualTo(4.5),
        );
      });
    }
  });
}
