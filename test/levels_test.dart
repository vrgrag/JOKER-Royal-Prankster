import 'package:flutter_test/flutter_test.dart';
import 'package:royal_prankster/data/levels_data.dart';
import 'package:royal_prankster/game/game_engine.dart';
import 'package:royal_prankster/models/block.dart';

void main() {
  test('all 40 levels exist', () {
    expect(kLevels.length, 40);
  });

  test('every level has valid block placement', () {
    final errors = <String>[];
    for (final level in kLevels) {
      final size = level.gridSize;
      final grid = List.generate(size, (_) => List<int>.filled(size, -1));
      for (final block in level.blocks) {
        if (block.length < 2 || block.length > 3) {
          errors.add(
              'L${level.number} block ${block.id} bad length ${block.length}');
        }
        for (final cell in block.cells()) {
          final r = cell.$1;
          final c = cell.$2;
          if (r < 0 || r >= size || c < 0 || c >= size) {
            errors.add(
                'L${level.number} block ${block.id} OOB ($r,$c) len=${block.length} o=${block.orientation}');
            continue;
          }
          if (grid[r][c] != -1) {
            errors.add(
                'L${level.number} overlap ($r,$c) blocks ${grid[r][c]}<->${block.id}');
          }
          grid[r][c] = block.id;
        }
      }
      final special =
          level.blocks.where((b) => b.type == BlockType.special).toList();
      if (special.length != 1) {
        errors.add('L${level.number} needs exactly 1 special');
      }
    }
    if (errors.isNotEmpty) {
      fail('Level errors:\n${errors.join('\n')}');
    }
  });

  test('every level is not already solved at start', () {
    for (final level in kLevels) {
      final engine = GameEngine(level);
      expect(engine.isSolved(), isFalse,
          reason: 'Level ${level.number} is already solved');
    }
  });
}
