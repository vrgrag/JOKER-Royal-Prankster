import 'package:flutter/material.dart';

import '../game/game_engine.dart';
import '../models/block.dart';
import '../utils/app_assets.dart';

class GameBoard extends StatefulWidget {
  const GameBoard({
    super.key,
    required this.engine,
    required this.onSolved,
    required this.onMove,
  });

  final GameEngine engine;
  final VoidCallback onSolved;
  final VoidCallback onMove;

  @override
  State<GameBoard> createState() => _GameBoardState();
}

class _GameBoardState extends State<GameBoard> {
  int? _draggingId;
  double _dragOffset = 0;
  int _minDelta = 0;
  int _maxDelta = 0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final size = constraints.biggest.shortestSide;
      final cell = size / widget.engine.gridSize;
      return SizedBox(
        width: size,
        height: size,
        child: Stack(
          children: [
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.6),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Image.asset(AppAssets.gridBoard, fit: BoxFit.cover),
                ),
              ),
            ),
            Positioned.fill(
              child: CustomPaint(
                painter: _GridPainter(
                  gridSize: widget.engine.gridSize,
                  exitRow: widget.engine.exitRow,
                ),
              ),
            ),
            ...widget.engine.blocks.map((b) => _buildBlock(b, cell)),
          ],
        ),
      );
    });
  }

  Widget _buildBlock(Block block, double cell) {
    final isDragging = _draggingId == block.id;
    final width = block.isHorizontal ? block.length * cell : cell;
    final height = block.isHorizontal ? cell : block.length * cell;
    final left = block.col * cell + (block.isHorizontal ? _offsetFor(block) : 0);
    final top = block.row * cell + (block.isHorizontal ? 0 : _offsetFor(block));

    final asset = _assetFor(block.type);

    return Positioned(
      left: left,
      top: top,
      width: width,
      height: height,
      child: GestureDetector(
        onPanStart: (_) => _startDrag(block),
        onPanUpdate: (d) => _updateDrag(block, d, cell),
        onPanEnd: (_) => _endDrag(block, cell),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          padding: const EdgeInsets.all(3),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                if (block.type == BlockType.special)
                  BoxShadow(
                    color: const Color(0xFFFFB300).withValues(alpha: 0.9),
                    blurRadius: 16,
                    spreadRadius: 1,
                  )
                else
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDragging ? 0.6 : 0.4),
                    blurRadius: isDragging ? 12 : 6,
                    offset: const Offset(0, 3),
                  ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(asset, fit: BoxFit.cover),
                  if (block.type == BlockType.magnet)
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: Colors.redAccent.withValues(alpha: 0.7),
                          width: 2,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _assetFor(BlockType type) {
    switch (type) {
      case BlockType.wood:
        return AppAssets.woodBlock;
      case BlockType.ice:
        return AppAssets.iceBlock;
      case BlockType.magnet:
        return AppAssets.magnetBlock;
      case BlockType.special:
        return AppAssets.specialBlock;
    }
  }

  double _offsetFor(Block block) {
    if (_draggingId != block.id) return 0;
    return _dragOffset;
  }

  void _startDrag(Block block) {
    if (block.type == BlockType.magnet) return;
    final range = widget.engine.slideRange(block);
    setState(() {
      _draggingId = block.id;
      _dragOffset = 0;
      _minDelta = range.$1;
      _maxDelta = range.$2;
    });
  }

  void _updateDrag(Block block, DragUpdateDetails details, double cell) {
    if (_draggingId != block.id) return;
    final d = block.isHorizontal ? details.delta.dx : details.delta.dy;
    var next = _dragOffset + d;
    final minPx = _minDelta * cell;
    final maxPx = _maxDelta * cell;
    if (next < minPx) next = minPx;
    if (next > maxPx) next = maxPx;
    setState(() => _dragOffset = next);
  }

  void _endDrag(Block block, double cell) {
    if (_draggingId != block.id) return;
    final steps = (_dragOffset / cell).round();
    if (steps != 0) {
      widget.engine.tryMove(block, steps);
      widget.onMove();
    }
    setState(() {
      _draggingId = null;
      _dragOffset = 0;
    });
    if (widget.engine.isSolved()) {
      widget.onSolved();
    }
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter({required this.gridSize, required this.exitRow});
  final int gridSize;
  final int exitRow;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / gridSize;
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.10)
      ..strokeWidth = 1;
    for (var i = 1; i < gridSize; i++) {
      canvas.drawLine(
          Offset(i * cell, 6), Offset(i * cell, size.height - 6), linePaint);
      canvas.drawLine(
          Offset(6, i * cell), Offset(size.width - 6, i * cell), linePaint);
    }

    final exitPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          const Color(0xFFFFD54F).withValues(alpha: 0.0),
          const Color(0xFFFFB300).withValues(alpha: 0.75),
        ],
      ).createShader(
        Rect.fromLTWH(
            size.width - cell, exitRow * cell, cell, cell),
      );

    final path = Path()
      ..moveTo(size.width - cell * 0.05, exitRow * cell + 4)
      ..lineTo(size.width - 2, exitRow * cell + cell / 2)
      ..lineTo(size.width - cell * 0.05, (exitRow + 1) * cell - 4)
      ..close();
    canvas.drawPath(path, exitPaint);
  }

  @override
  bool shouldRepaint(covariant _GridPainter oldDelegate) => false;
}
