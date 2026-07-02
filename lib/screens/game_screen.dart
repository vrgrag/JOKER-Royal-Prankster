import 'package:flutter/material.dart';

import '../data/levels_data.dart';
import '../game/game_engine.dart';
import '../models/level.dart';
import '../utils/app_assets.dart';
import '../utils/progress_manager.dart';
import '../widgets/game_board.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.levelIndex});
  final int levelIndex;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late GameEngine _engine;
  late LevelDefinition _level;
  int _moves = 0;
  bool _solved = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _level = kLevels[widget.levelIndex];
    _engine = GameEngine(_level);
    _moves = 0;
    _solved = false;
  }

  void _restart() {
    setState(_load);
  }

  Future<void> _onSolved() async {
    if (_solved) return;
    _solved = true;
    await ProgressManager.setUnlockedLevel(widget.levelIndex + 2);
    if (!mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _WinDialog(
        level: _level.number,
        moves: _moves,
        hasNext: widget.levelIndex + 1 < kLevels.length,
        onRetry: () {
          Navigator.of(context).pop();
          _restart();
        },
        onNext: () {
          Navigator.of(context).pop();
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) =>
                  GameScreen(levelIndex: widget.levelIndex + 1),
            ),
          );
        },
        onMenu: () {
          Navigator.of(context).pop();
          Navigator.of(context).pop();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(AppAssets.bgVertical, fit: BoxFit.cover),
          Container(color: Colors.black.withValues(alpha: 0.35)),
          SafeArea(
            child: Column(
              children: [
                _buildHeader(context),
                const SizedBox(height: 12),
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: GameBoard(
                        engine: _engine,
                        onSolved: _onSolved,
                        onMove: () => setState(() => _moves++),
                      ),
                    ),
                  ),
                ),
                _buildFooter(),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Row(
        children: [
          _IconButton(
            icon: Icons.arrow_back_rounded,
            onTap: () => Navigator.of(context).pop(),
          ),
          const Spacer(),
          _InfoPill(
              icon: Icons.grid_view_rounded,
              label: 'Level ${_level.number}'),
          const SizedBox(width: 8),
          _InfoPill(
              icon: Icons.swap_horiz_rounded, label: 'Moves $_moves'),
          const Spacer(),
          _IconButton(
            icon: Icons.refresh_rounded,
            onTap: _restart,
          ),
        ],
      ),
    );
  }

  Widget _buildFooter() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Text(
        'Slide the golden block to the right exit',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 15,
          color: Colors.white.withValues(alpha: 0.9),
          fontWeight: FontWeight.w500,
          shadows: const [Shadow(color: Colors.black87, blurRadius: 4)],
        ),
      ),
    );
  }
}

class _IconButton extends StatelessWidget {
  const _IconButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.45),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: const Color(0xFFFFD54F).withValues(alpha: 0.7),
          width: 1.2,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(icon, color: Colors.white, size: 24),
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFFFD54F).withValues(alpha: 0.6),
          width: 1.1,
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFFFFD54F), size: 16),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

class _WinDialog extends StatelessWidget {
  const _WinDialog({
    required this.level,
    required this.moves,
    required this.hasNext,
    required this.onRetry,
    required this.onNext,
    required this.onMenu,
  });

  final int level;
  final int moves;
  final bool hasNext;
  final VoidCallback onRetry;
  final VoidCallback onNext;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF1B0033),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: const Color(0xFFFFD54F).withValues(alpha: 0.7),
          width: 2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(AppAssets.jester, height: 120),
            const SizedBox(height: 12),
            Text(
              'Level $level Complete!',
              style: const TextStyle(
                color: Color(0xFFFFD54F),
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Solved in $moves moves',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.85),
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _DialogButton(
                  icon: Icons.refresh_rounded,
                  label: 'Retry',
                  onTap: onRetry,
                ),
                _DialogButton(
                  icon: Icons.home_rounded,
                  label: 'Menu',
                  onTap: onMenu,
                ),
                if (hasNext)
                  _DialogButton(
                    icon: Icons.play_arrow_rounded,
                    label: 'Next',
                    onTap: onNext,
                    highlight: true,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DialogButton extends StatelessWidget {
  const _DialogButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlight = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: highlight
          ? const Color(0xFFFFB300)
          : Colors.white.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon,
                  color: highlight ? Colors.black : Colors.white, size: 24),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: highlight ? Colors.black : Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
