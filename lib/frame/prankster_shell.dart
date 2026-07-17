import 'package:flutter/material.dart';

import '../setup/court_identity.dart';
import '../wire/attribution_relay.dart';
import '../wire/crown_store.dart';
import '../wire/push_courier.dart';
import '../wire/signal_poll.dart';
import '../wire/verdict_call.dart';
import 'throne_path.dart';

/// Root MaterialApp for Royal Prankster. Holds the long-lived wire
/// components and hands them to the throne path (loading screen).
class PranksterShell extends StatelessWidget {
  const PranksterShell({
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
  Widget build(BuildContext context) {
    return MaterialApp(
      title: CourtIdentity.displayName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF7A00E6),
          brightness: Brightness.dark,
        ),
      ),
      home: ThronePath(
        store: store,
        signalPoll: signalPoll,
        attribution: attribution,
        verdictCall: verdictCall,
        pushCourier: pushCourier,
      ),
    );
  }
}
