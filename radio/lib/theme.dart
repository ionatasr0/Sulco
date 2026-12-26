import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

const bg = Color(0xFFE4E9E9);
const ink = Color(0xFF1B2427);
const muted = Color(0xFF4A575B);
const line = Color(0xFFBFC8C9);
const rail = Color(0xFFD3DADA);

TextStyle titleStyle(double size, [Color color = ink]) =>
    GoogleFonts.anybody(fontSize: size, fontWeight: FontWeight.w800, color: color);

/// Par de cores chapadas (fundo, texto) fixo para cada radio.
(Color, Color) colorsFor(String id) {
  const pairs = [
    (Color(0xFFE8572A), Color(0xFF1B2427)),
    (Color(0xFF1F4E5F), Color(0xFFF2E9D8)),
    (Color(0xFFF2C14E), Color(0xFF1B2427)),
    (Color(0xFF6B3FA0), Color(0xFFF4EFFA)),
    (Color(0xFF2F6B45), Color(0xFFEAF4E4)),
    (Color(0xFFB8336A), Color(0xFFFDEDF3)),
  ];
  final sum = id.codeUnits.fold<int>(0, (a, b) => a + b);
  return pairs[sum % pairs.length];
}
