import 'package:flutter/material.dart';

// ============================================================
// JESTER BUTTON — pill button used across the gray-flow screens
// ============================================================
// The retry / accept / skip buttons on the offline and push-invite
// screens all share this look. It uses a fixed cross-axis center
// alignment and `height: 1.0` on the label to defeat baseline drift
// (see gray_part_pitfalls.md §13).
// ============================================================

class JesterPillButton extends StatefulWidget {
  const JesterPillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.compact = false,
    this.width,
    this.primary = true,
  });

  final String label;
  final VoidCallback onTap;
  final bool compact;
  final double? width;

  /// When false, the button uses the muted purple gradient (used by the
  /// Skip action so it reads as secondary but is still a real, tappable
  /// button — never a subdued text link, per pitfalls §12).
  final bool primary;

  @override
  State<JesterPillButton> createState() => _JesterPillButtonState();
}

class _JesterPillButtonState extends State<JesterPillButton> {
  double _scale = 1.0;

  static const List<Color> _primaryGradient = <Color>[
    Color(0xFFFFD54F),
    Color(0xFFFF6F00),
  ];

  static const List<Color> _mutedGradient = <Color>[
    Color(0xFF6D48B7),
    Color(0xFF3F1D82),
  ];

  @override
  Widget build(BuildContext context) {
    final List<Color> gradient =
        widget.primary ? _primaryGradient : _mutedGradient;
    final Color labelColor =
        widget.primary ? Colors.black : Colors.white;
    final Color glow = widget.primary
        ? const Color(0xFFFFB300)
        : const Color(0xFF7A00E6);

    return GestureDetector(
      onTapDown: (_) => setState(() => _scale = 0.96),
      onTapCancel: () => setState(() => _scale = 1.0),
      onTapUp: (_) {
        setState(() => _scale = 1.0);
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 90),
        child: Container(
          width: widget.width,
          height: widget.compact ? 46 : 54,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: gradient,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.85),
              width: 1.8,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: glow.withValues(alpha: 0.55),
                offset: const Offset(0, 5),
                blurRadius: 18,
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                offset: const Offset(0, 3),
                blurRadius: 8,
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Text(
                widget.label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: labelColor,
                  fontSize: widget.compact ? 15 : 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                  height: 1.0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
