import 'package:flutter/material.dart';

import '../services/storage.dart';

/// A look for the game: the five sand colours and the board behind them.
///
/// Every theme keeps red red, blue blue and so on, because levels name the
/// colours they ask for.
class GameTheme {
  const GameTheme(
    this.id,
    this.name,
    this.stars,
    this.sand,
    this.board, {
    this.price = 0,
  });

  final String id;
  final String name;

  /// Challenge stars that unlock it for free, or null when only sold.
  final int? stars;

  /// Coins it costs in the shop; 0 for the theme everyone has.
  final int price;

  /// Red, blue, green, yellow, purple.
  final List<Color> sand;
  final Color board;

  /// Owned: everyone's, bought, or earned with enough stars.
  bool openFor(Storage storage) {
    final need = stars;
    return price == 0 ||
        storage.boughtThemes.contains(id) ||
        (need != null && storage.totalStars >= need);
  }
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
    price: 300,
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
    price: 600,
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
    price: 1000,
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
    price: 1500,
  ),
  GameTheme(
    'lava',
    'Lav',
    null,
    [
      Color(0xFFFF3B30),
      Color(0xFF4B7BEC),
      Color(0xFF6FCF4A),
      Color(0xFFFFA21F),
      Color(0xFFE14FA8),
    ],
    Color(0xF01C0803),
    price: 500,
  ),
  GameTheme(
    'forest',
    'Orman',
    null,
    [
      Color(0xFFD9574A),
      Color(0xFF3F8FCF),
      Color(0xFF3FA34D),
      Color(0xFFD9B13B),
      Color(0xFF8E5BC7),
    ],
    Color(0xEB0A1A10),
    price: 800,
  ),
  GameTheme(
    'ice',
    'Buzul',
    null,
    [
      Color(0xFFFF6F91),
      Color(0xFF4FA8FF),
      Color(0xFF52E0C4),
      Color(0xFFFFEC8B),
      Color(0xFFA98BFF),
    ],
    Color(0xE80B1C2E),
    price: 1200,
  ),
];
