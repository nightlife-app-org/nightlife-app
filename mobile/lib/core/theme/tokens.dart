import 'package:material_ui/material_ui.dart';

/// Design tokens. Dark-first: the app is used at night, in dark rooms.
/// Surfaces are near-black (not #000) to avoid OLED smearing on scroll.
abstract final class NColors {
  static const background = Color(0xFF0B0B10);
  static const surface = Color(0xFF15151D);
  static const surfaceHigh = Color(0xFF1F1F2A);
  static const outline = Color(0xFF2C2C3A);

  static const textPrimary = Color(0xFFF5F5FA);
  static const textSecondary = Color(0xFFA0A0B4);
  static const textMuted = Color(0xFF6E6E82);

  /// Primary actions only (buy, save, primary buttons).
  static const accent = Color(0xFFA855F7);
  static const onAccent = Color(0xFF0B0B10);

  /// "Live" and "tonight" states.
  static const live = Color(0xFF22D3EE);

  static const success = Color(0xFF34D399);
  static const warning = Color(0xFFFBBF24);
  static const danger = Color(0xFFF87171);
}

/// 4 pt spacing grid.
abstract final class NSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

abstract final class NRadius {
  static const sm = Radius.circular(8);
  static const md = Radius.circular(14);
  static const lg = Radius.circular(20);
  static const pill = Radius.circular(999);
}

abstract final class NMotion {
  static const fast = Duration(milliseconds: 150);
  static const normal = Duration(milliseconds: 250);
}
