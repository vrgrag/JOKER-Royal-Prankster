import 'package:clarity_flutter/clarity_flutter.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'frame/prankster_shell.dart';
import 'wire/attribution_relay.dart';
import 'wire/beacon.dart';
import 'wire/crown_store.dart';
import 'wire/masked_http.dart';
import 'wire/push_courier.dart';
import 'wire/signal_poll.dart';
import 'wire/verdict_call.dart';

// ============================================================
// main.dart — Royal Prankster bootstrap
// ============================================================
// Wiring order (do NOT reorder without reading .cursor/rules):
//   1. WidgetsFlutterBinding — required before any plugin call.
//   2. Firebase + AppCheck — best-effort, wrapped in try/catch;
//      a missing google-services.json must not block startup.
//   3. Orientation whitelist — all four are enabled so loading /
//      invite / no-signal / portal rotate freely. The arena
//      re-locks to portrait inside ThronePath._toArena.
//   4. Status bar transparent + light icons — background artwork
//      goes edge-to-edge.
//   5. foolHttp.warmUp() — builds the forged device User-Agent
//      shared by both the verdict HTTP call and the WebView.
//   6. CrownStore.warmUp() — reads SharedPreferences into memory
//      so the first frame of ThronePath can decide the route
//      synchronously (no blank splash).
//   7. Wire components are constructed but NOT kindled here;
//      PushCourier / AttributionRelay run inside ThronePath after
//      the UI is up.
// ============================================================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp();
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? const AndroidDebugProvider()
          : const AndroidPlayIntegrityProvider(),
    );
  } catch (_) {}

  await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));

  await foolHttp.warmUp();

  final CrownStore store = CrownStore();
  await store.warmUp();

  final SignalPoll signalPoll = SignalPoll();
  final AttributionRelay attribution = AttributionRelay();
  final VerdictCall verdictCall = VerdictCall(store);
  final PushCourier pushCourier = PushCourier(store);

  runApp(ClarityWidget(
    clarityConfig: Beacon.config,
    app: PranksterShell(
      store: store,
      signalPoll: signalPoll,
      attribution: attribution,
      verdictCall: verdictCall,
      pushCourier: pushCourier,
    ),
  ));
}
