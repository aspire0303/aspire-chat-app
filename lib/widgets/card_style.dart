import 'package:flutter/material.dart';

/// One colour per feature, so no two cards on a screen share a colour.
/// Change a colour here and every screen that uses it follows.
class AppCards {
  AppCards._();

  static const complaints = Color(0xFFEA580C); // orange
  static const leave = Color(0xFF0F766E); // teal
  static const attendance = Color(0xFF16A34A); // green
  static const notices = Color(0xFF2563EB); // blue
  static const fees = Color(0xFFCA8A04); // gold
  static const payments = Color(0xFF65A30D); // lime
  static const results = Color(0xFFC026D3); // fuchsia
  static const chat = Color(0xFFE11D48); // crimson
  static const trips = Color(0xFF0891B2); // cyan
  static const academics = Color(0xFF7C3AED); // violet
  static const campusData = Color(0xFF4F46E5); // indigo
  static const students = Color(0xFF2563EB); // blue (admin and owner have no Notices card)
  static const marks = Color(0xFF2563EB); // blue (teacher has no Notices card)
  static const evaluation = Color(0xFF4F46E5); // indigo
  static const diary = Color(0xFFCA8A04); // gold (teacher has no Fees card)
  static const holiday = Color(0xFFE11D48); // crimson (owner has no Chat card)
  static const webErp = Color(0xFF475569); // slate
}

Color _mix(Color c, Color to, double t) => Color.lerp(c, to, t)!;

/// Glossy 3D face: light top-left, rich middle, deep bottom-right.
LinearGradient cardGradient(Color c) => LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [_mix(c, Colors.white, 0.20), c, _mix(c, Colors.black, 0.30)],
      stops: const [0.0, 0.45, 1.0],
    );

/// A soft coloured glow plus a tight dark contact shadow, so the card looks lifted.
List<BoxShadow> cardShadows(Color c) => [
      BoxShadow(color: c.withAlpha(120), blurRadius: 18, offset: const Offset(0, 10)),
      const BoxShadow(color: Color(0x40000000), blurRadius: 4, offset: Offset(0, 3)),
    ];

/// Thin light edge on the top of the card.
Border cardEdge() => Border.all(color: Colors.white.withAlpha(70), width: 1);
