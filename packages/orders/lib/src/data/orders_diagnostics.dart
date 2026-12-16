/// Where an error the orders feature chose to swallow goes, so it is not silent.
///
/// The tracking screen must not fail because one sentence could not be read: the
/// order's status is the reason the screen exists. But a backend that never got
/// the migration and a call that dropped are different things, and only one of
/// them fixes itself. Swallowing both with nothing anywhere to find them is how
/// a fault lives for ever behind a missing line nobody can explain.
///
/// So the read reports and still answers. The composition root points [reporter]
/// at the crash reporter as a non-fatal; a build with no reporter, and every
/// test, simply drops it.
abstract final class OrdersDiagnostics {
  /// Set once by the composition root; null in tests and previews.
  static void Function(Object error, StackTrace stack, String reason)?
  reporter;

  /// Reports [error] to whoever is listening. Never throws: a reporter that
  /// fails must not break the read it was reporting on.
  static void report(Object error, StackTrace stack, String reason) {
    try {
      reporter?.call(error, stack, reason);
    } on Object {
      // a broken reporter is not a reason to lose the screen
    }
  }
}
