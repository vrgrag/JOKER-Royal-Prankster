import 'package:flutter/material.dart';

import '../data/levels_data.dart';
import '../utils/app_assets.dart';
import '../utils/progress_manager.dart';
import 'game_screen.dart';

class LevelsScreen extends StatefulWidget {
  const LevelsScreen({super.key});

  @override
  State<LevelsScreen> createState() => _LevelsScreenState();
}

class _LevelsScreenState extends State<LevelsScreen> {
  int _unlocked = 1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final u = await ProgressManager.unlockedLevel();
    if (!mounted) return;
    setState(() => _unlocked = u);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(AppAssets.bgVertical, fit: BoxFit.cover),
          Container(color: Colors.black.withValues(alpha: 0.4)),
          SafeArea(
            child: Column(
              children: [
                _buildHeader(context),
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.all(18),
                    itemCount: kLevelCount,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 4,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                    ),
                    itemBuilder: (context, index) {
                      final levelNumber = index + 1;
                      final isUnlocked = levelNumber <= _unlocked;
                      return _LevelTile(
                        number: levelNumber,
                        unlocked: isUnlocked,
                        onTap: isUnlocked
                            ? () async {
                                await Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        GameScreen(levelIndex: index),
                                  ),
                                );
                                _load();
                              }
                            : null,
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
      child: Row(
        children: [
          Material(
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
              onTap: () => Navigator.of(context).pop(),
              child: const Padding(
                padding: EdgeInsets.all(10),
                child: Icon(Icons.arrow_back_rounded,
                    color: Colors.white, size: 24),
              ),
            ),
          ),
          const SizedBox(width: 12),
          const Text(
            'Select Level',
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
              shadows: [Shadow(color: Colors.black87, blurRadius: 6)],
            ),
          ),
        ],
      ),
    );
  }
}

class _LevelTile extends StatelessWidget {
  const _LevelTile({
    required this.number,
    required this.unlocked,
    required this.onTap,
  });

  final int number;
  final bool unlocked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: unlocked
          ? const Color(0xFF3A0074).withValues(alpha: 0.85)
          : Colors.black.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: unlocked
                  ? const Color(0xFFFFD54F).withValues(alpha: 0.9)
                  : Colors.white.withValues(alpha: 0.15),
              width: 1.6,
            ),
          ),
          child: Center(
            child: unlocked
                ? Text(
                    '$number',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      shadows: [Shadow(color: Colors.black87, blurRadius: 4)],
                    ),
                  )
                : Icon(
                    Icons.lock_rounded,
                    color: Colors.white.withValues(alpha: 0.7),
                    size: 22,
                  ),
          ),
        ),
      ),
    );
  }
}
