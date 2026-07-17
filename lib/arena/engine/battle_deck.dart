import 'package:flutter/material.dart';

import '../model/piece.dart';
import '../rune_bank.dart';
import 'battle_engine.dart';

class BattleDeck extends StatefulWidget {
  const BattleDeck({
    super.key,
    required this.engine,
    required this.onCleared,
    required this.onMoved,
  });

  final BattleEngine engine;
  final VoidCallback onCleared;
  final VoidCallback onMoved;

  @override
  State<BattleDeck> createState() => _BattleDeckState();
}

class _BattleDeckState extends State<BattleDeck> {
  int? _dragId;
  double _offset = 0;
  int _minDelta = 0;
  int _maxDelta = 0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, constraints) {
        final side = constraints.biggest.shortestSide;
        final cell = side / widget.engine.size;
        return SizedBox(
          width: side,
          height: side,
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
                    child: Image.asset(RuneBank.gridBoard, fit: BoxFit.cover),
                  ),
                ),
              ),
              Positioned.fill(
                child: CustomPaint(
                  painter: _GridPainter(
                    size: widget.engine.size,
                    exitRow: widget.engine.exitRow,
                  ),
                ),
              ),
              ...widget.engine.pieces.map((p) => _renderPiece(p, cell)),
            ],
          ),
        );
      },
    );
  }

  Widget _renderPiece(Piece piece, double cell) {
    final dragging = _dragId == piece.id;
    final width = piece.isHorizontal ? piece.span * cell : cell;
    final height = piece.isHorizontal ? cell : piece.span * cell;
    final left = piece.col * cell + (piece.isHorizontal ? _offsetFor(piece) : 0);
    final top = piece.row * cell + (piece.isHorizontal ? 0 : _offsetFor(piece));
    final asset = _assetFor(piece.kind);

    return Positioned(
      left: left,
      top: top,
      width: width,
      height: height,
      child: GestureDetector(
        onPanStart: (_) => _startDrag(piece),
        onPanUpdate: (details) => _updateDrag(piece, details, cell),
        onPanEnd: (_) => _endDrag(piece, cell),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          padding: const EdgeInsets.all(3),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                if (piece.kind == PieceKind.joker)
                  BoxShadow(
                    color: const Color(0xFFFFB300).withValues(alpha: 0.9),
                    blurRadius: 16,
                    spreadRadius: 1,
                  )
                else
                  BoxShadow(
                    color: Colors.black
                        .withValues(alpha: dragging ? 0.6 : 0.4),
                    blurRadius: dragging ? 12 : 6,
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
                  if (piece.kind == PieceKind.magnet)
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

  String _assetFor(PieceKind kind) {
    switch (kind) {
      case PieceKind.wood:
        return RuneBank.woodPiece;
      case PieceKind.ice:
        return RuneBank.icePiece;
      case PieceKind.magnet:
        return RuneBank.magnetPiece;
      case PieceKind.joker:
        return RuneBank.jokerPiece;
    }
  }

  double _offsetFor(Piece piece) => _dragId == piece.id ? _offset : 0.0;

  void _startDrag(Piece piece) {
    if (piece.kind == PieceKind.magnet) return;
    final range = widget.engine.slideBounds(piece);
    setState(() {
      _dragId = piece.id;
      _offset = 0;
      _minDelta = range.$1;
      _maxDelta = range.$2;
    });
  }

  void _updateDrag(Piece piece, DragUpdateDetails details, double cell) {
    if (_dragId != piece.id) return;
    final delta = piece.isHorizontal ? details.delta.dx : details.delta.dy;
    var next = _offset + delta;
    final minPx = _minDelta * cell;
    final maxPx = _maxDelta * cell;
    if (next < minPx) next = minPx;
    if (next > maxPx) next = maxPx;
    setState(() => _offset = next);
  }

  void _endDrag(Piece piece, double cell) {
    if (_dragId != piece.id) return;
    final steps = (_offset / cell).round();
    if (steps != 0) {
      widget.engine.slide(piece, steps);
      widget.onMoved();
    }
    setState(() {
      _dragId = null;
      _offset = 0;
    });
    if (widget.engine.cleared()) widget.onCleared();
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter({required this.size, required this.exitRow});
  final int size;
  final int exitRow;

  @override
  void paint(Canvas canvas, Size s) {
    final cell = s.width / size;
    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.10)
      ..strokeWidth = 1;
    for (var i = 1; i < size; i++) {
      canvas.drawLine(
          Offset(i * cell, 6), Offset(i * cell, s.height - 6), line);
      canvas.drawLine(
          Offset(6, i * cell), Offset(s.width - 6, i * cell), line);
    }
    final exitPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          const Color(0xFFFFD54F).withValues(alpha: 0.0),
          const Color(0xFFFFB300).withValues(alpha: 0.75),
        ],
      ).createShader(
        Rect.fromLTWH(
            s.width - cell, exitRow * cell, cell, cell),
      );
    final path = Path()
      ..moveTo(s.width - cell * 0.05, exitRow * cell + 4)
      ..lineTo(s.width - 2, exitRow * cell + cell / 2)
      ..lineTo(s.width - cell * 0.05, (exitRow + 1) * cell - 4)
      ..close();
    canvas.drawPath(path, exitPaint);
  }

  @override
  bool shouldRepaint(covariant _GridPainter oldDelegate) => false;
}
