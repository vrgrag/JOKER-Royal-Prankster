import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../arena/arena_shell.dart';
import '../curtain/alert_invite_curtain.dart';
import '../curtain/no_signal_curtain.dart';
import '../curtain/portal_curtain.dart';
import '../data/royal_route.dart';
import '../data/verdict_reply.dart';
import '../setup/prankster_deck.dart';
import '../wire/attribution_relay.dart';
import '../wire/beacon.dart';
import '../wire/crown_store.dart';
import '../wire/push_courier.dart';
import '../wire/signal_poll.dart';
import '../wire/verdict_call.dart';

// ============================================================
// THRONE PATH — loading screen + gray/arena routing engine
// ============================================================
// Single startup screen for the shell. Shows the loading artwork
// with an animated progress bar and cycling "Loading…" caption
// while it resolves attribution and queries the verdict endpoint,
// then routes to either the WebView (gray) or the native arena.
//
// [FIRST-LAUNCH UX INVARIANT — do not weaken]
// If the device is offline on the FIRST launch (OneLink install
// with Wi-Fi disabled), `_freshInstall()` short-circuits into
// `_toNoSignal()` BEFORE AppsFlyer is kindled. The user sees the
// No-Signal curtain on frame 1, and Retry restarts the full
// pipeline from initState.
// ============================================================

class ThronePath extends StatefulWidget {
  const ThronePath({
    super.key,
    required this.store,
    required this.signalPoll,
    required this.attribution,
    required this.verdictCall,
    required this.pushCourier,
  });

  final CrownStore store;
  final SignalPoll signalPoll;
  final AttributionRelay attribution;
  final VerdictCall verdictCall;
  final PushCourier pushCourier;

  @override
  State<ThronePath> createState() => _ThronePathState();
}

class _ThronePathState extends State<ThronePath>
    with SingleTickerProviderStateMixin {
  double _progress = 0.05;
  bool _routed = false;
  late final AnimationController _dots;

  @override
  void initState() {
    super.initState();
    _dots = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
    widget.pushCourier.onTokenChanged = _repostAfterToken;
    Beacon.enter('loading');
    _drive();
  }

  @override
  void dispose() {
    widget.pushCourier.onTokenChanged = null;
    _dots.dispose();
    super.dispose();
  }

  void _lift(double value) {
    if (mounted) setState(() => _progress = value);
  }

  Future<void> _drive() async {
    await widget.pushCourier.kindle();
    _lift(0.2);

    switch (widget.store.readRoute()) {
      case RoyalRoute.arena:
        await _toArena(initialLift: 0.4);
        break;
      case RoyalRoute.portal:
        await _resumePortal();
        break;
      case RoyalRoute.pending:
        await _freshInstall();
        break;
    }
  }

  Future<void> _freshInstall() async {
    // Offline-first-launch invariant: show the No-Signal curtain on
    // frame ONE, never a game screen and never a black frame.
    if (!await widget.signalPoll.checkOnline()) {
      _toNoSignal();
      return;
    }
    _lift(0.4);

    await widget.attribution.kindle();
    await Future.wait<void>(<Future<void>>[
      widget.attribution.awaitInstallBundle(),
      widget.attribution.awaitDeepLink(),
    ]);
    _lift(0.7);

    final VerdictReply reply = await _query();
    if (reply.allowed && reply.hasPortal) {
      await widget.store.writeRoute(RoyalRoute.portal);
      _lift(1.0);
      await _breathe();
      _toPortal(reply.portal!);
    } else {
      await widget.store.writeRoute(RoyalRoute.arena);
      await _toArena(initialLift: 0.85);
    }
  }

  Future<void> _resumePortal() async {
    if (!await widget.signalPoll.checkOnline()) {
      _lift(1.0);
      _toNoSignal();
      return;
    }
    _lift(0.4);

    // A pending push link (cold-start tap) wins over everything.
    final String? pending = await widget.store.takePendingPush();
    if (pending != null) {
      Beacon.fire('route_push_link');
      _lift(1.0);
      await _breathe();
      _toPortal(pending);
      return;
    }

    final String? cached = await widget.store.readPortal();

    await widget.attribution.kindle();
    await Future.wait<void>(<Future<void>>[
      widget.attribution.awaitInstallBundle(seconds: 10),
      widget.attribution.awaitDeepLink(),
    ]);
    _lift(0.7);

    final VerdictReply reply = await _query();
    _lift(1.0);
    await _breathe();

    if (reply.allowed && reply.hasPortal) {
      _toPortal(reply.portal!);
    } else if (cached != null) {
      Beacon.fire('route_cached_link');
      _toPortal(cached);
    } else {
      _toNoSignal();
    }
  }

  Future<VerdictReply> _query() async {
    final String locale = Platform.localeName.replaceAll('-', '_');
    final Map<String, dynamic> body =
        await widget.attribution.composeVerdictBody(
      locale: locale,
      pushToken: widget.pushCourier.token,
    );
    Beacon.identify(
      body['af_id']?.toString(),
      tags: <String, String>{
        'af_status': body['af_status']?.toString() ?? '',
        'media_source': body['media_source']?.toString() ?? '',
        'campaign': body['campaign']?.toString() ?? '',
        'os': body['os']?.toString() ?? '',
        'locale': body['locale']?.toString() ?? '',
      },
    );
    return widget.verdictCall.ask(body);
  }

  void _repostAfterToken(String token) async {
    final String locale = Platform.localeName.replaceAll('-', '_');
    final Map<String, dynamic> body =
        await widget.attribution.composeVerdictBody(
      locale: locale,
      pushToken: token,
    );
    widget.verdictCall.ask(body);
  }

  Future<void> _breathe() =>
      Future<void>.delayed(const Duration(milliseconds: 350));

  // ── Routing ──

  Future<void> _toArena({required double initialLift}) async {
    Beacon.tag('run_mode', 'native');
    Beacon.fire('route_native');
    _lift(initialLift);
    // Arena is portrait-only.
    await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    await _warmArenaArt();
    _lift(1.0);
    await _breathe();
    if (_routed || !mounted) return;
    _routed = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const ArenaShell()),
    );
  }

  Future<void> _warmArenaArt() async {
    for (final String path in PranksterDeck.arenaWarmup) {
      if (!mounted) return;
      try {
        await precacheImage(AssetImage(path), context);
      } catch (_) {}
    }
  }

  void _toPortal(String link) {
    if (_routed || !mounted) return;
    _routed = true;
    Beacon.tag('run_mode', 'web');
    Beacon.fire('route_web');
    if (widget.store.shouldPromptAlerts()) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => AlertInviteCurtain(
            store: widget.store,
            pushCourier: widget.pushCourier,
            signalPoll: widget.signalPoll,
            portalLink: link,
          ),
        ),
      );
    } else {
      Beacon.tag(
        'notif_permission',
        widget.store.isAlertAllowed()
            ? 'granted'
            : widget.store.isAlertBlockedByOs()
                ? 'os_denied'
                : 'snoozed',
      );
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => PortalCurtain(
            portalLink: link,
            store: widget.store,
            pushCourier: widget.pushCourier,
            signalPoll: widget.signalPoll,
          ),
        ),
      );
    }
  }

  void _toNoSignal() {
    if (_routed || !mounted) return;
    _routed = true;
    Beacon.fire('route_offline');
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => NoSignalCurtain(
          onRetryBuild: (_) => ThronePath(
            store: widget.store,
            signalPoll: widget.signalPoll,
            attribution: widget.attribution,
            verdictCall: widget.verdictCall,
            pushCourier: widget.pushCourier,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    final bool landscape = mq.orientation == Orientation.landscape;
    final String bg =
        landscape ? PranksterDeck.horizLoading : PranksterDeck.vertLoading;

    return Scaffold(
      backgroundColor: const Color(0xFF1B0033),
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(bg, fit: BoxFit.cover),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.center,
                end: Alignment.bottomCenter,
                colors: <Color>[Colors.transparent, Color(0xAA000000)],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(34, 0, 34, 46),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  AnimatedBuilder(
                    animation: _dots,
                    builder: (BuildContext context, _) {
                      final int n = (_dots.value * 4).floor() % 4;
                      return Text(
                        'Loading${'.' * n}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.4,
                          height: 1.0,
                          shadows: <Shadow>[
                            Shadow(
                              color: Color(0x99000000),
                              offset: Offset(0, 2),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  _ProgressRail(value: _progress),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressRail extends StatelessWidget {
  const _ProgressRail({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        return Container(
          height: 20,
          decoration: BoxDecoration(
            color: const Color(0x55000000),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.8),
              width: 2,
            ),
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              width: c.maxWidth * value.clamp(0.0, 1.0),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: <Color>[Color(0xFFFFD54F), Color(0xFFFF6F00)],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        );
      },
    );
  }
}
