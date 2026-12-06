import 'dart:ui';
import 'package:flutter/material.dart';

/// Spacing, radii, tap targets, and motion duration tokens (4-pt grid).
@immutable
final class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    this.space4 = 4,
    this.space8 = 8,
    this.space12 = 12,
    this.space16 = 16,
    this.space24 = 24,
    this.space32 = 32,
    this.radius4 = 4,
    this.radius8 = 8,
    this.radius12 = 12,
    this.radius16 = 16,
    this.radius20 = 20,
    this.radiusFull = 999,
    this.minTapTarget = 48,
    this.callTapTarget = 56,
    this.motionFast = const Duration(milliseconds: 120),
    this.motionMedium = const Duration(milliseconds: 200),
    this.motionSlow = const Duration(milliseconds: 320),
    this.enterCurve = Curves.easeOut,
    this.exitCurve = Curves.easeIn,
  });

  final double space4;
  final double space8;
  final double space12;
  final double space16;
  final double space24;
  final double space32;

  final double radius4;
  final double radius8;
  final double radius12;
  final double radius16;
  final double radius20;
  final double radiusFull;

  final double minTapTarget;
  final double callTapTarget;

  final Duration motionFast;
  final Duration motionMedium;
  final Duration motionSlow;
  final Curve enterCurve;
  final Curve exitCurve;

  static const defaults = AppTokens();

  static AppTokens of(BuildContext context) {
    final ext = Theme.of(context).extension<AppTokens>();
    assert(
      ext != null,
      'AppTokens missing. Build ThemeData via buildDuoTheme().',
    );
    return ext!;
  }

  /// Collapses duration to zero when OS reduce-motion / disableAnimations is active.
  Duration resolveMotion(BuildContext context, Duration full) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : full;

  @override
  AppTokens copyWith({
    double? space4,
    double? space8,
    double? space12,
    double? space16,
    double? space24,
    double? space32,
    double? radius4,
    double? radius8,
    double? radius12,
    double? radius16,
    double? radius20,
    double? radiusFull,
    double? minTapTarget,
    double? callTapTarget,
    Duration? motionFast,
    Duration? motionMedium,
    Duration? motionSlow,
    Curve? enterCurve,
    Curve? exitCurve,
  }) {
    return AppTokens(
      space4: space4 ?? this.space4,
      space8: space8 ?? this.space8,
      space12: space12 ?? this.space12,
      space16: space16 ?? this.space16,
      space24: space24 ?? this.space24,
      space32: space32 ?? this.space32,
      radius4: radius4 ?? this.radius4,
      radius8: radius8 ?? this.radius8,
      radius12: radius12 ?? this.radius12,
      radius16: radius16 ?? this.radius16,
      radius20: radius20 ?? this.radius20,
      radiusFull: radiusFull ?? this.radiusFull,
      minTapTarget: minTapTarget ?? this.minTapTarget,
      callTapTarget: callTapTarget ?? this.callTapTarget,
      motionFast: motionFast ?? this.motionFast,
      motionMedium: motionMedium ?? this.motionMedium,
      motionSlow: motionSlow ?? this.motionSlow,
      enterCurve: enterCurve ?? this.enterCurve,
      exitCurve: exitCurve ?? this.exitCurve,
    );
  }

  @override
  AppTokens lerp(covariant ThemeExtension<AppTokens>? other, double t) {
    if (other is! AppTokens) return this;
    return AppTokens(
      space4: lerpDouble(space4, other.space4, t)!,
      space8: lerpDouble(space8, other.space8, t)!,
      space12: lerpDouble(space12, other.space12, t)!,
      space16: lerpDouble(space16, other.space16, t)!,
      space24: lerpDouble(space24, other.space24, t)!,
      space32: lerpDouble(space32, other.space32, t)!,
      radius4: lerpDouble(radius4, other.radius4, t)!,
      radius8: lerpDouble(radius8, other.radius8, t)!,
      radius12: lerpDouble(radius12, other.radius12, t)!,
      radius16: lerpDouble(radius16, other.radius16, t)!,
      radius20: lerpDouble(radius20, other.radius20, t)!,
      radiusFull: lerpDouble(radiusFull, other.radiusFull, t)!,
      minTapTarget: lerpDouble(minTapTarget, other.minTapTarget, t)!,
      callTapTarget: lerpDouble(callTapTarget, other.callTapTarget, t)!,
      motionFast: t < 0.5 ? motionFast : other.motionFast,
      motionMedium: t < 0.5 ? motionMedium : other.motionMedium,
      motionSlow: t < 0.5 ? motionSlow : other.motionSlow,
      enterCurve: t < 0.5 ? enterCurve : other.enterCurve,
      exitCurve: t < 0.5 ? exitCurve : other.exitCurve,
    );
  }
}
