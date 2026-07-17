import '../model/battle_map.dart';
import '../model/piece.dart';

class BattleEngine {
  BattleEngine(this.map)
      : pieces = map.pieces.map((p) => p.copy()).toList();

  final BattleMap map;
  final List<Piece> pieces;

  int get size => map.boardSize;
  int get exitRow => map.exitRow;

  Piece get joker => pieces.firstWhere((p) => p.kind == PieceKind.joker);

  List<List<int>> buildGrid({int? ignoreId}) {
    final grid = List.generate(size, (_) => List<int>.filled(size, -1));
    for (final p in pieces) {
      if (p.id == ignoreId) continue;
      for (final cell in p.footprint()) {
        final r = cell.$1;
        final c = cell.$2;
        if (r >= 0 && r < size && c >= 0 && c < size) grid[r][c] = p.id;
      }
    }
    return grid;
  }

  bool _canPlace(Piece piece, int newRow, int newCol, List<List<int>> grid) {
    for (var i = 0; i < piece.span; i++) {
      final r = piece.isHorizontal ? newRow : newRow + i;
      final c = piece.isHorizontal ? newCol + i : newCol;
      if (r < 0 || r >= size || c < 0 || c >= size) return false;
      final v = grid[r][c];
      if (v != -1 && v != piece.id) return false;
    }
    return true;
  }

  int slide(Piece piece, int delta) {
    if (piece.kind == PieceKind.magnet) return 0;
    if (delta == 0) return 0;
    final grid = buildGrid(ignoreId: piece.id);
    final step = delta > 0 ? 1 : -1;
    var applied = 0;
    for (var i = 0; i < delta.abs(); i++) {
      final nr = piece.isHorizontal ? piece.row : piece.row + step;
      final nc = piece.isHorizontal ? piece.col + step : piece.col;
      if (!_canPlace(piece, nr, nc, grid)) break;
      piece.row = nr;
      piece.col = nc;
      applied += step;
    }
    return applied;
  }

  (int, int) slideBounds(Piece piece) {
    if (piece.kind == PieceKind.magnet) return (0, 0);
    final grid = buildGrid(ignoreId: piece.id);
    var minD = 0;
    var maxD = 0;
    for (var d = -1; d >= -size; d--) {
      final nr = piece.isHorizontal ? piece.row : piece.row + d;
      final nc = piece.isHorizontal ? piece.col + d : piece.col;
      if (!_canPlace(piece, nr, nc, grid)) break;
      minD = d;
    }
    for (var d = 1; d <= size; d++) {
      final nr = piece.isHorizontal ? piece.row : piece.row + d;
      final nc = piece.isHorizontal ? piece.col + d : piece.col;
      if (!_canPlace(piece, nr, nc, grid)) break;
      maxD = d;
    }
    return (minD, maxD);
  }

  bool cleared() {
    final j = joker;
    return j.row == exitRow && j.col + j.span - 1 >= size - 1;
  }
}
