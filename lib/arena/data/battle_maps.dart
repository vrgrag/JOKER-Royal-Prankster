import 'dart:math';

import '../model/battle_map.dart';
import '../model/piece.dart';

const int _size = 6;
const int _exitRow = 2;

class _Sculptor {
  _Sculptor(this.rnd);
  final Random rnd;
  final List<Piece> pieces = [];
  final List<List<int>> grid =
      List.generate(_size, (_) => List<int>.filled(_size, -1));
  int _seq = 0;

  int _next() => _seq++;

  bool _fits(int row, int col, int span, PieceAxis axis) {
    for (var i = 0; i < span; i++) {
      final r = axis == PieceAxis.horizontal ? row : row + i;
      final c = axis == PieceAxis.horizontal ? col + i : col;
      if (r < 0 || r >= _size || c < 0 || c >= _size) return false;
      if (grid[r][c] != -1) return false;
    }
    return true;
  }

  Piece _drop(int row, int col, int span, PieceAxis axis, PieceKind kind) {
    final piece = Piece(
      id: _next(),
      row: row,
      col: col,
      span: span,
      axis: axis,
      kind: kind,
    );
    for (final cell in piece.footprint()) {
      grid[cell.$1][cell.$2] = piece.id;
    }
    pieces.add(piece);
    return piece;
  }

  bool tryDrop(int span, PieceAxis axis, PieceKind kind,
      {int tries = 40, int? forceRow, int? forceCol}) {
    for (var t = 0; t < tries; t++) {
      final row = forceRow ??
          (axis == PieceAxis.vertical
              ? rnd.nextInt(_size - span + 1)
              : rnd.nextInt(_size));
      final col = forceCol ??
          (axis == PieceAxis.horizontal
              ? rnd.nextInt(_size - span + 1)
              : rnd.nextInt(_size));
      if (_fits(row, col, span, axis)) {
        _drop(row, col, span, axis, kind);
        return true;
      }
    }
    return false;
  }

  bool tryRowBlock(PieceKind kind) {
    for (var attempt = 0; attempt < 40; attempt++) {
      final span = rnd.nextBool() ? 2 : 3;
      final col = 2 + rnd.nextInt(4);
      final minStart = _exitRow - (span - 1);
      final maxStart = _exitRow;
      final startRow = minStart + rnd.nextInt(maxStart - minStart + 1);
      if (startRow < 0 || startRow + span > _size) continue;
      if (_fits(startRow, col, span, PieceAxis.vertical)) {
        _drop(startRow, col, span, PieceAxis.vertical, kind);
        return true;
      }
    }
    return false;
  }
}

BattleMap _sculpt(int number, Random rnd) {
  final s = _Sculptor(rnd);
  s._drop(_exitRow, 0, 2, PieceAxis.horizontal, PieceKind.joker);

  final tier = ((number - 1) ~/ 8) + 1;

  final blockers = 1 + (tier - 1).clamp(0, 3) + rnd.nextInt(2);
  for (var i = 0; i < blockers; i++) {
    final kind = _pickKind(tier, rnd, allowMagnet: i > 0);
    s.tryRowBlock(kind);
  }

  final filler = tier + rnd.nextInt(3);
  for (var i = 0; i < filler; i++) {
    final axis =
        rnd.nextBool() ? PieceAxis.horizontal : PieceAxis.vertical;
    final span = rnd.nextBool() ? 2 : 3;
    final kind = _pickKind(tier, rnd, allowMagnet: true);
    s.tryDrop(span, axis, kind);
  }

  return BattleMap(number: number, pieces: s.pieces);
}

PieceKind _pickKind(int tier, Random rnd, {required bool allowMagnet}) {
  final roll = rnd.nextInt(100);
  if (tier <= 1) return PieceKind.wood;
  if (tier == 2) {
    if (roll < 75) return PieceKind.wood;
    return PieceKind.ice;
  }
  if (tier == 3) {
    if (roll < 60) return PieceKind.wood;
    if (roll < 85) return PieceKind.ice;
    return allowMagnet ? PieceKind.magnet : PieceKind.ice;
  }
  if (tier == 4) {
    if (roll < 50) return PieceKind.wood;
    if (roll < 78) return PieceKind.ice;
    return allowMagnet ? PieceKind.magnet : PieceKind.ice;
  }
  if (roll < 45) return PieceKind.wood;
  if (roll < 72) return PieceKind.ice;
  return allowMagnet ? PieceKind.magnet : PieceKind.ice;
}

bool _isValidAndSolvable(BattleMap map) {
  final size = map.boardSize;
  final grid = List.generate(size, (_) => List<int>.filled(size, -1));
  for (final p in map.pieces) {
    for (final cell in p.footprint()) {
      final r = cell.$1;
      final c = cell.$2;
      if (r < 0 || r >= size || c < 0 || c >= size) return false;
      if (grid[r][c] != -1) return false;
      grid[r][c] = p.id;
    }
  }
  final joker = map.pieces.firstWhere((p) => p.kind == PieceKind.joker);
  var anyBlocker = false;
  for (var c = joker.col + joker.span; c < size; c++) {
    if (grid[joker.row][c] != -1) {
      anyBlocker = true;
      break;
    }
  }
  if (!anyBlocker) return false;
  return _bfsSolvable(map);
}

bool _bfsSolvable(BattleMap map) {
  final start = _key(map.pieces);
  final seen = <String>{start};
  final queue = <List<Piece>>[
    map.pieces.map((p) => p.copy()).toList(),
  ];
  var iters = 0;
  while (queue.isNotEmpty) {
    iters++;
    if (iters > 20000) return false;
    final state = queue.removeAt(0);
    final joker = state.firstWhere((p) => p.kind == PieceKind.joker);
    if (joker.col + joker.span >= _size) return true;

    for (var i = 0; i < state.length; i++) {
      final piece = state[i];
      if (piece.kind == PieceKind.magnet) continue;
      final range = _range(state, piece);
      for (var d = range.$1; d <= range.$2; d++) {
        if (d == 0) continue;
        final next = state.map((p) => p.copy()).toList();
        final target = next[i];
        if (target.isHorizontal) {
          target.col += d;
        } else {
          target.row += d;
        }
        final k = _key(next);
        if (seen.add(k)) queue.add(next);
      }
    }
  }
  return false;
}

(int, int) _range(List<Piece> pieces, Piece piece) {
  final grid = List.generate(_size, (_) => List<int>.filled(_size, -1));
  for (final p in pieces) {
    if (p.id == piece.id) continue;
    for (final cell in p.footprint()) {
      grid[cell.$1][cell.$2] = p.id;
    }
  }
  var minD = 0;
  var maxD = 0;
  for (var d = -1; d >= -_size; d--) {
    if (!_fitsIn(grid, piece, d)) break;
    minD = d;
  }
  for (var d = 1; d <= _size; d++) {
    if (!_fitsIn(grid, piece, d)) break;
    maxD = d;
  }
  return (minD, maxD);
}

bool _fitsIn(List<List<int>> grid, Piece piece, int d) {
  for (var i = 0; i < piece.span; i++) {
    final r = piece.isHorizontal ? piece.row : piece.row + d + i;
    final c = piece.isHorizontal ? piece.col + d + i : piece.col;
    if (r < 0 || r >= _size || c < 0 || c >= _size) return false;
    if (grid[r][c] != -1) return false;
  }
  return true;
}

String _key(List<Piece> pieces) {
  final parts = pieces.map((p) => '${p.id}:${p.row},${p.col}').toList()
    ..sort();
  return parts.join('|');
}

List<BattleMap> _forge() {
  final out = <BattleMap>[];
  for (var n = 1; n <= 40; n++) {
    var attempts = 0;
    BattleMap map;
    while (true) {
      map = _sculpt(n, Random(3300 + n * 7 + attempts * 31));
      if (_isValidAndSolvable(map)) break;
      attempts++;
      if (attempts > 40) break;
    }
    out.add(map);
  }
  return out;
}

final List<BattleMap> kBattleMaps = _forge();
int get kBattleMapCount => kBattleMaps.length;
