import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart' show kReleaseMode, debugPrint;
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';

import '../../firebase_options.dart';

/// Startup timing, console only. The splash hang is a startup question, so
/// each step of main() reports the milliseconds it took to reach. Nothing here
/// reaches the screen.
void startupTick(Stopwatch clock, String step) {
  debugPrint('startup: ${clock.elapsedMilliseconds} ms at $step');
}

/// Start crash reporting, and never let it stop the app.
///
/// Firebase is not the app: a throw in [Firebase.initializeApp] used to end
/// main() before runApp was reached, and the phone sat on the launch mark with
/// no error and no screen. A failure here is logged and the app carries on
/// without crash reporting.
///
/// [backend] is the custom key sent about the build ('demo' or 'live'), the
/// only thing the dashboard learns about which backend a run talked to. The
/// key is sent release-builds only, so a dev run never fills the dashboard
/// (docs/crashlytics.md); test, live and demo builds share one Firebase app.
///
/// Answers whether crash reporting is on, so the caller can say so if it ever
/// needs to.
Future<bool> startCrashReporting({
  required String backend,
  // The three Crashlytics calls this function makes, injectable so the guard
  // below can be shown to hold when one of them throws. Production passes none
  // of them and gets the real SDK.
  Future<void> Function()? initialize,
  Future<void> Function(bool enabled)? setCollection,
  void Function(String key, Object value)? setKey,
}) async {
  // One guard around all of it, not just around Firebase.initializeApp: the
  // Crashlytics calls below are just as capable of throwing, and a throw there
  // used to escape this function and end main() before runApp - the phone on
  // the launch mark with no error and no screen, which is the exact failure
  // this function exists to prevent.
  try {
    await (initialize ??
        () => Firebase.initializeApp(
              options: DefaultFirebaseOptions.currentPlatform,
            ))();
    await (setCollection ??
        FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled)(
      kReleaseMode,
    );
    if (!kReleaseMode) return true;

    (setKey ?? FirebaseCrashlytics.instance.setCustomKey)('backend', backend);
    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      FirebaseCrashlytics.instance.recordFlutterFatalError(details);
    };
    WidgetsBinding.instance.platformDispatcher.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
    // a read the orders feature had to swallow still reaches the dashboard: the
    // tracking screen keeps its status and loses only the sentence, and a
    // backend that never got the estimate migration is a fault to see, not a
    // line that quietly never appears
    OrdersDiagnostics.reporter = (error, stack, reason) {
      FirebaseCrashlytics.instance.recordError(
        error,
        stack,
        reason: reason,
        fatal: false,
      );
    };
    return true;
  } catch (error, stack) {
    debugPrint(
      'startup: crash reporting did not start, carrying on without it: '
      '$error\n$stack',
    );
    return false;
  }
}
