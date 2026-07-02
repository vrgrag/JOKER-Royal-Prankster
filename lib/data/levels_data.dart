import 'dart:math';

import '../models/block.dart';
import '../models/level.dart';

const int _gridSize = 6;
const int _exitRow = 2;

class _Placer {
  _Placer(this.rnd);
  final Random rnd;
  final List<Block> blocks = [];
  final List<List<int>> grid =
      List.generate(_gridSize, (_) => List<int>.filled(_gridSize, -1));
  int _nextId = 0;

  int newId() => _nextId++;

  bool _fits(int row, int col, int len, BlockOrientation o) {
    for (var i = 0; i < len; i++) {
      final r = o == BlockOrientation.horizontal ? row : row + i;
      final c = o == BlockOrientation.horizontal ? col + i : col;
      if (r < 0 || r >= _gridSize || c < 0 || c >= _gridSize) return false;
      if (grid[r][c] != -1) return false;
    }
    return true;
  }

  Block _place(int row, int col, int len, BlockOrientation o, BlockType t) {
    final block = Block(
      id: newId(),
      row: row,
      col: col,
      length: len,
      orientation: o,
      type: t,
    );
    for (final cell in block.cells()) {
      grid[cell.$1][cell.$2] = block.id;
    }
    blocks.add(block);
    return block;
  }

  bool tryPlaceRandom(int len, BlockOrientation o, BlockType t,
      {int maxTries = 40, int? forceRow, int? forceCol}) {
    for (var t2 = 0; t2 < maxTries; t2++) {
      final row = forceRow ??
          (o == BlockOrientation.vertical
              ? rnd.nextInt(_gridSize - len + 1)
              : rnd.nextInt(_gridSize));
      final col = forceCol ??
          (o == BlockOrientation.horizontal
              ? rnd.nextInt(_gridSize - len + 1)
              : rnd.nextInt(_gridSize));
      if (_fits(row, col, len, o)) {
        _place(row, col, len, o, t);
        return true;
      }
    }
    return false;
  }

  /// Places a vertical blocker that crosses the exit row.
  bool tryPlaceRowBlocker(BlockType t, {int minCol = 2, int maxCol = 5}) {
    for (var attempt = 0; attempt < 40; attempt++) {
      final len = rnd.nextBool() ? 2 : 3;
      final col = minCol + rnd.nextInt(maxCol - minCol + 1);
      final maxStart = _exitRow;
      final minStart = _exitRow - (len - 1);
      final startRow = minStart + rnd.nextInt(maxStart - minStart + 1);
      if (startRow < 0 || startRow + len > _gridSize) continue;
      if (_fits(startRow, col, len, BlockOrientation.vertical)) {
        _place(startRow, col, len, BlockOrientation.vertical, t);
        return true;
      }
    }
    return false;
  }
}

LevelDefinition _generateLevel(int number, Random rnd) {
  final placer = _Placer(rnd);

  // Special block first.
  placer._place(_exitRow, 0, 2, BlockOrientation.horizontal, BlockType.special);

  // Difficulty tiers: 1..5.
  final tier = ((number - 1) ~/ 8) + 1;

  final blockers = 1 + (tier - 1).clamp(0, 3) + (rnd.nextInt(2));
  for (var i = 0; i < blockers; i++) {
    final t = _pickType(tier, rnd, allowMagnet: i > 0);
    placer.tryPlaceRowBlocker(t);
  }

  final filler = tier + rnd.nextInt(3);
  for (var i = 0; i < filler; i++) {
    final o = rnd.nextBool()
        ? BlockOrientation.horizontal
        : BlockOrientation.vertical;
    final len = rnd.nextBool() ? 2 : 3;
    final type = _pickType(tier, rnd, allowMagnet: true);
    placer.tryPlaceRandom(len, o, type);
  }

  return LevelDefinition(number: number, blocks: placer.blocks);
}

BlockType _pickType(int tier, Random rnd, {required bool allowMagnet}) {
  final roll = rnd.nextInt(100);
  if (tier <= 1) return BlockType.wood;
  if (tier == 2) {
    if (roll < 75) return BlockType.wood;
    return BlockType.ice;
  }
  if (tier == 3) {
    if (roll < 60) return BlockType.wood;
    if (roll < 85) return BlockType.ice;
    return allowMagnet ? BlockType.magnet : BlockType.ice;
  }
  if (tier == 4) {
    if (roll < 50) return BlockType.wood;
    if (roll < 78) return BlockType.ice;
    return allowMagnet ? BlockType.magnet : BlockType.ice;
  }
  if (roll < 45) return BlockType.wood;
  if (roll < 72) return BlockType.ice;
  return allowMagnet ? BlockType.magnet : BlockType.ice;
}

List<LevelDefinition> _buildLevels() {
  final result = <LevelDefinition>[];
  for (var n = 1; n <= 40; n++) {
    var attempts = 0;
    LevelDefinition level;
    while (true) {
      level = _generateLevel(n, Random(1000 + n * 7 + attempts * 31));
      if (_isValidAndBlocking(level)) break;
      attempts++;
      if (attempts > 40) break;
    }
    result.add(level);
  }
  return result;
}

bool _isValidAndBlocking(LevelDefinition level) {
  final size = level.gridSize;
  final grid = List.generate(size, (_) => List<int>.filled(size, -1));
  for (final b in level.blocks) {
    for (final cell in b.cells()) {
      final r = cell.$1;
      final c = cell.$2;
      if (r < 0 || r >= size || c < 0 || c >= size) return false;
      if (grid[r][c] != -1) return false;
      grid[r][c] = b.id;
    }
  }
  final special = level.blocks.firstWhere(
    (b) => b.type == BlockType.special,
    orElse: () => Block(
      id: -1,
      row: 0,
      col: 0,
      length: 2,
      orientation: BlockOrientation.horizontal,
      type: BlockType.wood,
    ),
  );
  if (special.id == -1) return false;
  // Ensure the special block's path is not already clear (must be a puzzle).
  var anyBlocker = false;
  for (var c = special.col + special.length; c < size; c++) {
    if (grid[special.row][c] != -1) {
      anyBlocker = true;
      break;
    }
  }
  if (!anyBlocker) return false;

  // Ensure the special block is not immediately blocked by an immovable magnet.
  return _isSolvable(level);
}

/// BFS solver: verifies the special block can reach the right edge.
bool _isSolvable(LevelDefinition level) {
  final start = _stateKey(level.blocks);
  final visited = <String>{start};
  final queue = <List<Block>>[
    level.blocks.map((b) => b.copy()).toList(),
  ];
  var iterations = 0;
  while (queue.isNotEmpty) {
    iterations++;
    if (iterations > 20000) return false;
    final state = queue.removeAt(0);
    final special = state.firstWhere((b) => b.type == BlockType.special);
    if (special.col + special.length >= _gridSize) return true;

    for (var i = 0; i < state.length; i++) {
      final block = state[i];
      if (block.type == BlockType.magnet) continue;
      final range = _slideRange(state, block);
      for (var d = range.$1; d <= range.$2; d++) {
        if (d == 0) continue;
        final newState = state.map((b) => b.copy()).toList();
        final nb = newState[i];
        if (nb.isHorizontal) {
          nb.col += d;
        } else {
          nb.row += d;
        }
        final key = _stateKey(newState);
        if (visited.add(key)) {
          queue.add(newState);
        }
      }
    }
  }
  return false;
}

(int, int) _slideRange(List<Block> state, Block block) {
  final grid = List.generate(
      _gridSize, (_) => List<int>.filled(_gridSize, -1));
  for (final b in state) {
    if (b.id == block.id) continue;
    for (final cell in b.cells()) {
      grid[cell.$1][cell.$2] = b.id;
    }
  }
  var minD = 0;
  var maxD = 0;
  for (var d = -1; d >= -_gridSize; d--) {
    if (!_fitsIn(grid, block, d)) break;
    minD = d;
  }
  for (var d = 1; d <= _gridSize; d++) {
    if (!_fitsIn(grid, block, d)) break;
    maxD = d;
  }
  return (minD, maxD);
}

bool _fitsIn(List<List<int>> grid, Block block, int d) {
  for (var i = 0; i < block.length; i++) {
    final r = block.isHorizontal ? block.row : block.row + d + i;
    final c = block.isHorizontal ? block.col + d + i : block.col;
    if (r < 0 || r >= _gridSize || c < 0 || c >= _gridSize) return false;
    if (grid[r][c] != -1) return false;
  }
  return true;
}

String _stateKey(List<Block> blocks) {
  final parts = blocks
      .map((b) => '${b.id}:${b.row},${b.col}')
      .toList()
    ..sort();
  return parts.join('|');
}

final List<LevelDefinition> kLevels = _buildLevels();

int get kLevelCount => kLevels.length;
