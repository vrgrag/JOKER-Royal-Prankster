enum BlockType { wood, ice, magnet, special }

enum BlockOrientation { horizontal, vertical }

class Block {
  Block({
    required this.id,
    required this.row,
    required this.col,
    required this.length,
    required this.orientation,
    required this.type,
  });

  final int id;
  int row;
  int col;
  final int length;
  final BlockOrientation orientation;
  final BlockType type;

  bool get isHorizontal => orientation == BlockOrientation.horizontal;

  List<(int, int)> cells() {
    final list = <(int, int)>[];
    for (var i = 0; i < length; i++) {
      if (isHorizontal) {
        list.add((row, col + i));
      } else {
        list.add((row + i, col));
      }
    }
    return list;
  }

  Block copy() => Block(
        id: id,
        row: row,
        col: col,
        length: length,
        orientation: orientation,
        type: type,
      );
}
