import 'package:flutter/services.dart';

/// The app's haptic vocabulary: one value per kind of moment, so a tap feels
/// the same everywhere and the choice lives in one place.
enum AppHaptic {
  /// A small confirmation: adding to the cart, stepping a quantity, a tab.
  selection(HapticFeedback.selectionClick),

  /// Something moved on the customer's order: a status change.
  impact(HapticFeedback.mediumImpact),

  /// The customer committed: the order was placed.
  success(HapticFeedback.lightImpact);

  const AppHaptic(this._play);

  final Future<void> Function() _play;

  /// Plays this haptic, unless haptics are switched off for tests.
  void fire() {
    if (AppHaptics.offForTests) return;
    _play();
  }
}

/// The switch that keeps haptics out of tests and goldens, so a platform
/// channel call can never make a test flaky.
abstract final class AppHaptics {
  static bool _offForTests = false;

  static bool get offForTests => _offForTests;

  static void turnOffForTests() => _offForTests = true;

  static void turnOnForTests() => _offForTests = false;
}
