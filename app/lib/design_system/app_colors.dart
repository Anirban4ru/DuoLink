import 'package:duolink/design_system/primitives.dart';
import 'package:flutter/material.dart';

/// Tier-2 semantic color slots read by widgets via `AppColors.of(context)`.
@immutable
final class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.brightness,
    required this.surfaceBase,
    required this.surfaceRaised,
    required this.surfaceSunken,
    required this.textPrimary,
    required this.textSecondary,
    required this.accentPrimary,
    required this.accentOnPrimary,
    required this.bubbleOutgoing,
    required this.bubbleOutgoingText,
    required this.bubbleIncoming,
    required this.statusOk,
    required this.statusWarn,
    required this.statusDanger,
    required this.hairline,
    required this.videoOverlayScrim,
  });

  final Brightness brightness;
  final Color surfaceBase;
  final Color surfaceRaised;
  final Color surfaceSunken;
  final Color textPrimary;
  final Color textSecondary;
  final Color accentPrimary;
  final Color accentOnPrimary;
  final Color bubbleOutgoing;
  final Color bubbleOutgoingText;
  final Color bubbleIncoming;
  final Color statusOk;
  final Color statusWarn;
  final Color statusDanger;
  final Color hairline;
  final Color videoOverlayScrim;

  static const light = AppColors(
    brightness: Brightness.light,
    surfaceBase: DuoPrimitives.neutral98,
    surfaceRaised: DuoPrimitives.neutral100,
    surfaceSunken: DuoPrimitives.neutral93,
    textPrimary: DuoPrimitives.ink10,
    textSecondary: DuoPrimitives.ink38,
    accentPrimary: DuoPrimitives.teal32,
    accentOnPrimary: DuoPrimitives.neutral100,
    bubbleOutgoing: DuoPrimitives.teal32,
    bubbleOutgoingText: DuoPrimitives.neutral100,
    bubbleIncoming: DuoPrimitives.neutral91,
    statusOk: DuoPrimitives.okLight,
    statusWarn: DuoPrimitives.warnLight,
    statusDanger: DuoPrimitives.dangerLight,
    hairline: DuoPrimitives.neutral84,
    videoOverlayScrim: DuoPrimitives.scrimDark,
  );

  static const dark = AppColors(
    brightness: Brightness.dark,
    surfaceBase: DuoPrimitives.neutral08,
    surfaceRaised: DuoPrimitives.neutral12,
    surfaceSunken: DuoPrimitives.neutral05,
    textPrimary: DuoPrimitives.ink94,
    textSecondary: DuoPrimitives.ink68,
    accentPrimary: DuoPrimitives.teal72,
    accentOnPrimary: DuoPrimitives.teal08,
    bubbleOutgoing: DuoPrimitives.teal22,
    bubbleOutgoingText: DuoPrimitives.ink94,
    bubbleIncoming: DuoPrimitives.neutral16,
    statusOk: DuoPrimitives.okDark,
    statusWarn: DuoPrimitives.warnDark,
    statusDanger: DuoPrimitives.dangerDark,
    hairline: DuoPrimitives.neutral24,
    videoOverlayScrim: DuoPrimitives.scrimDark,
  );

  static AppColors of(BuildContext context) {
    final ext = Theme.of(context).extension<AppColors>();
    assert(
      ext != null,
      'AppColors missing. Build ThemeData via buildDuoTheme().',
    );
    return ext!;
  }

  @override
  AppColors copyWith({
    Brightness? brightness,
    Color? surfaceBase,
    Color? surfaceRaised,
    Color? surfaceSunken,
    Color? textPrimary,
    Color? textSecondary,
    Color? accentPrimary,
    Color? accentOnPrimary,
    Color? bubbleOutgoing,
    Color? bubbleOutgoingText,
    Color? bubbleIncoming,
    Color? statusOk,
    Color? statusWarn,
    Color? statusDanger,
    Color? hairline,
    Color? videoOverlayScrim,
  }) {
    return AppColors(
      brightness: brightness ?? this.brightness,
      surfaceBase: surfaceBase ?? this.surfaceBase,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      surfaceSunken: surfaceSunken ?? this.surfaceSunken,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      accentPrimary: accentPrimary ?? this.accentPrimary,
      accentOnPrimary: accentOnPrimary ?? this.accentOnPrimary,
      bubbleOutgoing: bubbleOutgoing ?? this.bubbleOutgoing,
      bubbleOutgoingText: bubbleOutgoingText ?? this.bubbleOutgoingText,
      bubbleIncoming: bubbleIncoming ?? this.bubbleIncoming,
      statusOk: statusOk ?? this.statusOk,
      statusWarn: statusWarn ?? this.statusWarn,
      statusDanger: statusDanger ?? this.statusDanger,
      hairline: hairline ?? this.hairline,
      videoOverlayScrim: videoOverlayScrim ?? this.videoOverlayScrim,
    );
  }

  @override
  AppColors lerp(covariant ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      brightness: t < 0.5 ? brightness : other.brightness,
      surfaceBase: Color.lerp(surfaceBase, other.surfaceBase, t)!,
      surfaceRaised: Color.lerp(surfaceRaised, other.surfaceRaised, t)!,
      surfaceSunken: Color.lerp(surfaceSunken, other.surfaceSunken, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      accentPrimary: Color.lerp(accentPrimary, other.accentPrimary, t)!,
      accentOnPrimary: Color.lerp(accentOnPrimary, other.accentOnPrimary, t)!,
      bubbleOutgoing: Color.lerp(bubbleOutgoing, other.bubbleOutgoing, t)!,
      bubbleOutgoingText: Color.lerp(
        bubbleOutgoingText,
        other.bubbleOutgoingText,
        t,
      )!,
      bubbleIncoming: Color.lerp(bubbleIncoming, other.bubbleIncoming, t)!,
      statusOk: Color.lerp(statusOk, other.statusOk, t)!,
      statusWarn: Color.lerp(statusWarn, other.statusWarn, t)!,
      statusDanger: Color.lerp(statusDanger, other.statusDanger, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      videoOverlayScrim: Color.lerp(
        videoOverlayScrim,
        other.videoOverlayScrim,
        t,
      )!,
    );
  }
}
