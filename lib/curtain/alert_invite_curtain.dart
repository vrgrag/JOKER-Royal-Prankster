import 'package:flutter/material.dart';

import '../setup/court_identity.dart';
import '../setup/prankster_deck.dart';
import '../wire/beacon.dart';
import '../wire/crown_store.dart';
import '../wire/push_courier.dart';
import '../wire/signal_poll.dart';
import 'jester_button.dart';
import 'portal_curtain.dart';

// ============================================================
// ALERT INVITE CURTAIN — push permission opt-in screen
// ============================================================
// Shown once before the WebView on the first entry into gray
// mode. Accept triggers the OS permission dialog; Skip arms the
// 3-day cooldown. Either way the user then continues to the
// content link.
//
// IMPORTANT (per user brief): no SafeArea — buttons are centered
// horizontally across the WHOLE screen. In landscape the cutout /
// system inset can shift the horizontal center and buttons visibly
// drift; centering across the raw screen keeps them aligned with
// the artwork.
// ============================================================

class AlertInviteCurtain extends StatefulWidget {
  const AlertInviteCurtain({
    super.key,
    required this.store,
    required this.pushCourier,
    required this.signalPoll,
    required this.portalLink,
  });

  final CrownStore store;
  final PushCourier pushCourier;
  final SignalPoll signalPoll;
  final String portalLink;

  @override
  State<AlertInviteCurtain> createState() => _AlertInviteCurtainState();
}

class _AlertInviteCurtainState extends State<AlertInviteCurtain> {
  @override
  void initState() {
    super.initState();
    Beacon.enter('alert_invite');
  }

  Future<void> _accept() async {
    Beacon.fire('alert_invite_accept');
    final bool granted = await widget.pushCourier.askPermission();
    Beacon.tag('notif_permission', granted ? 'granted' : 'denied');
    Beacon.fire(granted ? 'alert_granted' : 'alert_denied');
    if (!granted) {
      await widget.store.writeInviteWake(_wakeAt());
    }
    if (mounted) _forward();
  }

  Future<void> _skip() async {
    Beacon.fire('alert_invite_skip');
    Beacon.tag('notif_permission', 'skipped');
    await widget.store.writeInviteWake(_wakeAt());
    if (mounted) _forward();
  }

  int _wakeAt() =>
      DateTime.now().millisecondsSinceEpoch ~/ 1000 +
      CourtIdentity.alertInviteCooldown;

  void _forward() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => PortalCurtain(
          portalLink: widget.portalLink,
          store: widget.store,
          pushCourier: widget.pushCourier,
          signalPoll: widget.signalPoll,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    final Size size = mq.size;
    final bool landscape = mq.orientation == Orientation.landscape;
    final String bg =
        landscape ? PranksterDeck.horizAlerts : PranksterDeck.vertAlerts;

    final double acceptWidth = landscape
        ? (size.width * 0.35).clamp(220.0, 420.0)
        : (size.width * 0.72).clamp(220.0, 380.0);
    final double skipWidth = landscape
        ? (size.width * 0.28).clamp(180.0, 340.0)
        : (size.width * 0.58).clamp(180.0, 320.0);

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
            bottom: landscape ? size.height * 0.02 : size.height * 0.02,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                SizedBox(
                  width: acceptWidth,
                  child: JesterPillButton(
                    label: 'Accept',
                    compact: landscape,
                    width: acceptWidth,
                    onTap: _accept,
                  ),
                ),
                SizedBox(height: landscape ? 10 : 14),
                SizedBox(
                  width: skipWidth,
                  child: JesterPillButton(
                    label: 'Skip',
                    compact: landscape,
                    width: skipWidth,
                    primary: false,
                    onTap: _skip,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
