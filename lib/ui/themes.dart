import 'package:flutter/material.dart';

/// A look for the game: the five sand colours and the board behind them.
///
/// Every theme keeps red red, blue blue and so on, because levels name the
/// colours they ask for.
class GameTheme {
  const GameTheme(this.id, this.name, this.stars, this.sand, this.board);

  final String id;
  final String name;

  /// Challenge stars needed to unlock it.
  final int stars;

  /// Red, blue, green, yellow, purple.
  final List<Color> sand;
  final Color board;
}

const List<GameTheme> kThemes = [
  GameTheme(
    'desert',
    'Çöl',
    0,
    [
      Color(0xFFE8494F),
      Color(0xFF3E86F5),
      Color(0xFF45C65A),
      Color(0xFFF7C63D),
      Color(0xFFB05CF0),
    ],
    Color(0xD90E0A18),
  ),
  GameTheme(
    'neon',
    'Neon',
    15,
    [
      Color(0xFFFF2E63),
      Color(0xFF00B7FF),
      Color(0xFF2BFF88),
      Color(0xFFFFE600),
      Color(0xFFD13BFF),
    ],
    Color(0xF2050309),
  ),
  GameTheme(
    'pastel',
    'Şeker',
    35,
    [
      Color(0xFFFF8FA3),
      Color(0xFF8EC5FF),
      Color(0xFF9BE8A8),
      Color(0xFFFFE08A),
      Color(0xFFCDA9FF),
    ],
    Color(0xE6241B33),
  ),
  GameTheme(
    'jewel',
    'Mücevher',
    60,
    [
      Color(0xFFC2185B),
      Color(0xFF1E5FD6),
      Color(0xFF0FA37F),
      Color(0xFFE0A100),
      Color(0xFF7B2FD0),
    ],
    Color(0xEB071A24),
  ),
  GameTheme(
    'sunset',
    'Gün Batımı',
    90,
    [
      Color(0xFFFF5E4D),
      Color(0xFF5C7CFA),
      Color(0xFF7FBF5A),
      Color(0xFFFFB13D),
      Color(0xFFC057C9),
    ],
    Color(0xE62A0F1E),
  ),
];
