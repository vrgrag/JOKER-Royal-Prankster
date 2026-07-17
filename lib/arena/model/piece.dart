enum PieceKind { wood, ice, magnet, joker }

enum PieceAxis { horizontal, vertical }

class Piece {
  Piece({
    required this.id,
    required this.row,
    required this.col,
    required this.span,
    required this.axis,
    required this.kind,
  });

  final int id;
  int row;
  int col;
  final int span;
  final PieceAxis axis;
  final PieceKind kind;

  bool get isHorizontal => axis == PieceAxis.horizontal;

  List<(int, int)> footprint() {
    final list = <(int, int)>[];
    for (var i = 0; i < span; i++) {
      list.add(isHorizontal ? (row, col + i) : (row + i, col));
    }
    return list;
  }

  Piece copy() => Piece(
        id: id,
        row: row,
        col: col,
        span: span,
        axis: axis,
        kind: kind,
      );
}
