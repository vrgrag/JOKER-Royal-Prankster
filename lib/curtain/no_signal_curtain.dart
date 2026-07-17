import 'package:flutter/material.dart';

import '../setup/prankster_deck.dart';
import '../wire/beacon.dart';
import 'jester_button.dart';

// ============================================================
// NO SIGNAL CURTAIN — offline / no-wifi screen
// ============================================================
// Uses the project's dedicated no-signal artwork
// (orientation-aware) with a Retry pill overlaid at the bottom.
// Retry rebuilds whatever screen the caller supplies.
//
// IMPORTANT (per user brief): the Retry pill is horizontally
// centered across the WHOLE screen — no SafeArea is used, because
// system safe-zones in landscape shift the horizontal center and
// the button ends up visibly off-axis. We center manually via
// left:0 + right:0 + Center.
// ============================================================

class NoSignalCurtain extends StatefulWidget {
  const NoSignalCurtain({super.key, required this.onRetryBuild});

  final WidgetBuilder onRetryBuild;

  @override
  State<NoSignalCurtain> createState() => _NoSignalCurtainState();
}

class _NoSignalCurtainState extends State<NoSignalCurtain> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    Beacon.enter('offline');
  }

  Future<void> _retry() async {
    if (_busy) return;
    Beacon.fire('offline_retry');
    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: widget.onRetryBuild),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    final bool landscape = mq.orientation == Orientation.landscape;
    final String bg =
        landscape ? PranksterDeck.horizNoSignal : PranksterDeck.vertNoSignal;
    final Size size = mq.size;

    // Portrait: ~72 % of width, capped for tablets. Landscape: ~35 %.
    final double retryWidth = landscape
        ? (size.width * 0.35).clamp(220.0, 420.0)
        : (size.width * 0.72).clamp(220.0, 380.0);
    final double retryBottom = landscape
        ? size.height * 0.04
        : size.height * 0.04;

    return Scaffold(
      backgroundColor: const Color(0xFF1B0033),
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(bg,
              fit: BoxFit.cover, width: size.width, height: size.height),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.center,
                end: Alignment.bottomCenter,
                colors: <Color>[Colors.transparent, Color(0x88000000)],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: retryBottom,
            child: Center(
              child: _busy
                  ? const SizedBox(
                      width: 34,
                      height: 34,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(Color(0xFFFFD54F)),
                      ),
                    )
                  : SizedBox(
                      width: retryWidth,
                      child: JesterPillButton(
                        label: 'Retry',
                        width: retryWidth,
                        onTap: _retry,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
