import 'package:flutter/material.dart';

import '../services/storage.dart';

/// How the grains of a theme are textured, and what drifts behind them.
enum Grain { sandy, neon, candy, gem, dusk, ember, leaf, frost }

/// A look for the game: the five sand colours, the board behind them and the
/// sky around it.
///
/// Every theme keeps red red, blue blue and so on, because levels name the
/// colours they ask for.
class GameTheme {
  const GameTheme(
    this.id,
    this.name,
    this.stars,
    this.sand, {
    required this.boardTop,
    required this.boardBottom,
    required this.frame,
    required this.accent,
    required this.sky,
    required this.grain,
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

  /// The board shades from top to bottom.
  final Color boardTop;
  final Color boardBottom;

  /// Border around the board.
  final Color frame;

  /// Lane lines and whatever drifts across the board.
  final Color accent;

  /// Laid over the picture behind the game.
  final Color sky;

  final Grain grain;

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
      Color(0xFFE4553A),
      Color(0xFF3B8FD4),
      Color(0xFF74B03C),
      Color(0xFFF2B93B),
      Color(0xFFA65CC4),
    ],
    boardTop: Color(0xF2241409),
    boardBottom: Color(0xF2573318),
    frame: Color(0xFFD9A14E),
    accent: Color(0xFFFFD79A),
    sky: Color(0x4DB06A24),
    grain: Grain.sandy,
  ),
  GameTheme(
    'neon',
    'Neon',
    15,
    [
      Color(0xFFFF0A54),
      Color(0xFF00E1FF),
      Color(0xFF39FF14),
      Color(0xFFFFF200),
      Color(0xFFD100FF),
    ],
    boardTop: Color(0xFF000000),
    boardBottom: Color(0xFF12002B),
    frame: Color(0xFF00F5FF),
    accent: Color(0xFFFF2BD6),
    sky: Color(0xB3060018),
    grain: Grain.neon,
    price: 300,
  ),
  GameTheme(
    'pastel',
    'Şeker',
    35,
    [
      Color(0xFFFF7E9D),
      Color(0xFF86CBFF),
      Color(0xFFA6F2B0),
      Color(0xFFFFEC8F),
      Color(0xFFD6B0FF),
    ],
    boardTop: Color(0xFF5B2F6E),
    boardBottom: Color(0xFFA9527F),
    frame: Color(0xFFFFA8D0),
    accent: Color(0xFFFFD3EA),
    sky: Color(0x80C0508C),
    grain: Grain.candy,
    price: 600,
  ),
  GameTheme(
    'jewel',
    'Mücevher',
    60,
    [
      Color(0xFFD1083C),
      Color(0xFF1747D1),
      Color(0xFF00956E),
      Color(0xFFE79F00),
      Color(0xFF7A17C9),
    ],
    boardTop: Color(0xFF052A33),
    boardBottom: Color(0xFF020B14),
    frame: Color(0xFF3FE0C8),
    accent: Color(0xFFB8FFF2),
    sky: Color(0x8C00505C),
    grain: Grain.gem,
    price: 1000,
  ),
  GameTheme(
    'sunset',
    'Gün Batımı',
    90,
    [
      Color(0xFFFF4D4D),
      Color(0xFF4F7BFF),
      Color(0xFF9CCB3B),
      Color(0xFFFFC02E),
      Color(0xFFB83FA8),
    ],
    boardTop: Color(0xFF1F1148),
    boardBottom: Color(0xFF9C3D34),
    frame: Color(0xFFFF8A3D),
    accent: Color(0xFFFFB25C),
    sky: Color(0x80C24A3A),
    grain: Grain.dusk,
    price: 1500,
  ),
  GameTheme(
    'lava',
    'Lav',
    null,
    [
      Color(0xFFFF1F0F),
      Color(0xFF2F74E8),
      Color(0xFF93D41B),
      Color(0xFFFF9500),
      Color(0xFFE0268C),
    ],
    boardTop: Color(0xFF0C0202),
    boardBottom: Color(0xFF6B1403),
    frame: Color(0xFFFF5A1F),
    accent: Color(0xFFFF8A2A),
    sky: Color(0x99520A00),
    grain: Grain.ember,
    price: 500,
  ),
  GameTheme(
    'forest',
    'Orman',
    null,
    [
      Color(0xFFC1443C),
      Color(0xFF2C86AE),
      Color(0xFF2E9E3A),
      Color(0xFFD3A22A),
      Color(0xFF82509F),
    ],
    boardTop: Color(0xFF0B2412),
    boardBottom: Color(0xFF2C5424),
    frame: Color(0xFF8BC34A),
    accent: Color(0xFFB7E36B),
    sky: Color(0x99103D18),
    grain: Grain.leaf,
    price: 800,
  ),
  GameTheme(
    'ice',
    'Buzul',
    null,
    [
      Color(0xFFFF5F8A),
      Color(0xFF1F95FF),
      Color(0xFF2FE3C6),
      Color(0xFFFFF4A6),
      Color(0xFF9A86FF),
    ],
    boardTop: Color(0xFF0A2A4D),
    boardBottom: Color(0xFF3F7FA8),
    frame: Color(0xFFBFEFFF),
    accent: Color(0xFFEAFBFF),
    sky: Color(0x802D7FB8),
    grain: Grain.frost,
    price: 1200,
  ),
];
