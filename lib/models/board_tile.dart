/// Functional categories for the 16 tiles around the 5x5 futuristic game board.
enum BoardTileType {
  startSalary,
  cryptoExchange,
  stocksEtf,
  realEstateBusiness,
  futuresLeverage,
  bankLoans,
  lifeEvent,
  marketNews,
  restEnergy,
  taxesExpenses,
}

/// Represents a single neon tile on the 16-tile perimeter board (indices 0..15).
class BoardTile {
  const BoardTile({
    required this.index,
    required this.type,
    required this.title,
    required this.shortLabel,
    required this.description,
    required this.accentColorHex,
    required this.gridRow,
    required this.gridCol,
  });

  /// Clockwise tile index around the board (0..15).
  final int index;
  final BoardTileType type;

  /// Full Lithuanian display name of the tile.
  final String title;

  /// Compact Lithuanian label rendered inside compact board cells.
  final String shortLabel;

  /// Lithuanian description shown when inspecting or landing on the tile.
  final String description;

  /// Accent neon color hex code.
  final int accentColorHex;

  /// Row index (0..4) in the 5x5 outer perimeter grid.
  final int gridRow;

  /// Column index (0..4) in the 5x5 outer perimeter grid.
  final int gridCol;
}
