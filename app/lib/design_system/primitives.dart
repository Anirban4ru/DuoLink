import 'dart:ui';

/// Tier-1 palette and scale primitives. Only files inside `lib/design_system/` may reference these.
abstract final class DuoPrimitives {
  // Light neutral surfaces
  static const neutral98 = Color(0xFFF6F5F2); // surfaceBase
  static const neutral100 = Color(0xFFFFFFFF); // surfaceRaised
  static const neutral93 = Color(0xFFECEAE5); // surfaceSunken
  static const neutral91 = Color(0xFFE9E7E1); // bubbleIncoming light
  static const neutral84 = Color(0xFFD5D2CA); // hairline light

  // Dark neutral surfaces
  static const neutral08 = Color(0xFF121513); // surfaceBase dark
  static const neutral12 = Color(0xFF1A1E1C); // surfaceRaised dark
  static const neutral05 = Color(0xFF0D0F0E); // surfaceSunken dark
  static const neutral16 = Color(0xFF222826); // bubbleIncoming dark
  static const neutral24 = Color(0xFF323B37); // hairline dark

  // Ink neutrals
  static const ink10 = Color(0xFF171A18); // textPrimary light
  static const ink38 = Color(0xFF55605A); // textSecondary light
  static const ink94 = Color(0xFFECEFEC); // textPrimary dark
  static const ink68 = Color(0xFFA3ADA6); // textSecondary dark

  // Deep green-teal accent & outgoing bubble
  static const teal32 = Color(
    0xFF1F6F5C,
  ); // accentPrimary + bubbleOutgoing light
  static const teal72 = Color(0xFF6BC4A6); // accentPrimary dark
  static const teal08 = Color(0xFF0B1411); // accentOnPrimary dark
  static const teal22 = Color(0xFF24493F); // bubbleOutgoing dark

  // Semantic statuses (light warn tuned from #9A6A00 -> #7C5200 for >=4.5:1 on all light surfaces)
  static const okLight = Color(0xFF2E7D4F);
  static const okDark = Color(0xFF7FD39D);
  static const warnLight = Color(0xFF7C5200);
  static const warnDark = Color(0xFFE0B04A);
  static const dangerLight = Color(0xFFB3261E);
  static const dangerDark = Color(0xFFF2928C);

  // Scrims for video call overlays
  static const scrimDark = Color(0xB30D0F0E);
}
