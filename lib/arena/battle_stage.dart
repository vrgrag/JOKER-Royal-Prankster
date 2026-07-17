import 'package:flutter/material.dart';

import 'data/battle_maps.dart';
import 'engine/battle_deck.dart';
import 'engine/battle_engine.dart';
import 'model/battle_map.dart';
import 'progress_book.dart';
import 'rune_bank.dart';

class BattleStage extends StatefulWidget {
  const BattleStage({super.key, required this.mapIndex});
  final int mapIndex;

  @override
  State<BattleStage> createState() => _BattleStageState();
}

class _BattleStageState extends State<BattleStage> {
  late BattleEngine _engine;
  late BattleMap _map;
  int _moves = 0;
  bool _cleared = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _map = kBattleMaps[widget.mapIndex];
    _engine = BattleEngine(_map);
    _moves = 0;
    _cleared = false;
  }

  void _restart() => setState(_reload);

  Future<void> _onCleared() async {
    if (_cleared) return;
    _cleared = true;
    await ProgressBook.markCleared(widget.mapIndex + 2);
    if (!mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _WinDialog(
        level: _map.number,
        moves: _moves,
        hasNext: widget.mapIndex + 1 < kBattleMaps.length,
        onRetry: () {
          Navigator.of(context).pop();
          _restart();
        },
        onNext: () {
          Navigator.of(context).pop();
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => BattleStage(mapIndex: widget.mapIndex + 1),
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
          Image.asset(RuneBank.bgVertical, fit: BoxFit.cover),
          Container(color: Colors.black.withValues(alpha: 0.35)),
          SafeArea(
            child: Column(
              children: [
                _buildHeader(),
                const SizedBox(height: 12),
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: BattleDeck(
                        engine: _engine,
                        onCleared: _onCleared,
                        onMoved: () => setState(() => _moves++),
                      ),
                    ),
                  ),
                ),
                _hint(),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Row(
        children: [
          _IconChip(
            icon: Icons.arrow_back_rounded,
            onTap: () => Navigator.of(context).pop(),
          ),
          const Spacer(),
          _InfoChip(
            icon: Icons.grid_view_rounded,
            label: 'Level ${_map.number}',
          ),
          const SizedBox(width: 8),
          _InfoChip(
            icon: Icons.swap_horiz_rounded,
            label: 'Moves $_moves',
          ),
          const Spacer(),
          _IconChip(
            icon: Icons.refresh_rounded,
            onTap: _restart,
          ),
        ],
      ),
    );
  }

  Widget _hint() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Text(
        'Slide the golden block to the right exit',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.9),
          fontSize: 15,
          fontWeight: FontWeight.w500,
          shadows: const [Shadow(color: Colors.black87, blurRadius: 4)],
        ),
      ),
    );
  }
}

class _IconChip extends StatelessWidget {
  const _IconChip({required this.icon, required this.onTap});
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

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});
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
            Image.asset(RuneBank.jester, height: 120),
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
                    onTap: onRetry),
                _DialogButton(
                    icon: Icons.home_rounded, label: 'Menu', onTap: onMenu),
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
