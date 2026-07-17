import 'piece.dart';

class BattleMap {
  const BattleMap({
    required this.number,
    required this.pieces,
    this.boardSize = 6,
    this.exitRow = 2,
  });

  final int number;
  final List<Piece> pieces;
  final int boardSize;
  final int exitRow;
}
