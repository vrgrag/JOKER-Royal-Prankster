import '../models/block.dart';
import '../models/level.dart';

class GameEngine {
  GameEngine(this.level)
      : blocks = level.blocks.map((b) => b.copy()).toList();

  final LevelDefinition level;
  final List<Block> blocks;

  int get gridSize => level.gridSize;
  int get exitRow => level.exitRow;

  Block get specialBlock =>
      blocks.firstWhere((b) => b.type == BlockType.special);

  List<List<int>> buildOccupancy({int? ignoreId}) {
    final grid =
        List.generate(gridSize, (_) => List<int>.filled(gridSize, -1));
    for (final b in blocks) {
      if (b.id == ignoreId) continue;
      for (final cell in b.cells()) {
        final r = cell.$1;
        final c = cell.$2;
        if (r >= 0 && r < gridSize && c >= 0 && c < gridSize) {
          grid[r][c] = b.id;
        }
      }
    }
    return grid;
  }

  /// Returns true if the block can occupy the given position.
  bool _canPlace(Block block, int newRow, int newCol, List<List<int>> occ) {
    for (var i = 0; i < block.length; i++) {
      final r = block.isHorizontal ? newRow : newRow + i;
      final c = block.isHorizontal ? newCol + i : newCol;
      if (r < 0 || r >= gridSize || c < 0 || c >= gridSize) return false;
      final v = occ[r][c];
      if (v != -1 && v != block.id) return false;
    }
    return true;
  }

  /// Attempts to move [block] by [delta] cells along its orientation.
  /// Returns final delta actually applied (can be less than requested).
  int tryMove(Block block, int delta) {
    if (block.type == BlockType.magnet) return 0;
    if (delta == 0) return 0;

    final occ = buildOccupancy(ignoreId: block.id);
    final step = delta > 0 ? 1 : -1;
    var applied = 0;
    for (var i = 0; i < delta.abs(); i++) {
      final nr = block.isHorizontal ? block.row : block.row + step;
      final nc = block.isHorizontal ? block.col + step : block.col;
      if (!_canPlace(block, nr, nc, occ)) break;
      block.row = nr;
      block.col = nc;
      applied += step;
    }
    return applied;
  }

  /// Returns the max range [min, max] a block can slide from current position.
  (int, int) slideRange(Block block) {
    if (block.type == BlockType.magnet) return (0, 0);
    final occ = buildOccupancy(ignoreId: block.id);
    var minDelta = 0;
    var maxDelta = 0;
    for (var d = -1; d >= -gridSize; d--) {
      final nr = block.isHorizontal ? block.row : block.row + d;
      final nc = block.isHorizontal ? block.col + d : block.col;
      if (!_canPlace(block, nr, nc, occ)) break;
      minDelta = d;
    }
    for (var d = 1; d <= gridSize; d++) {
      final nr = block.isHorizontal ? block.row : block.row + d;
      final nc = block.isHorizontal ? block.col + d : block.col;
      if (!_canPlace(block, nr, nc, occ)) break;
      maxDelta = d;
    }
    return (minDelta, maxDelta);
  }

  bool isSolved() {
    final s = specialBlock;
    return s.col + s.length - 1 >= gridSize - 1 && s.row == exitRow;
  }
}
