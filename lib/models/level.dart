import 'block.dart';

class LevelDefinition {
  const LevelDefinition({
    required this.number,
    required this.blocks,
    this.gridSize = 6,
    this.exitRow = 2,
  });

  final int number;
  final List<Block> blocks;
  final int gridSize;
  final int exitRow;
}
