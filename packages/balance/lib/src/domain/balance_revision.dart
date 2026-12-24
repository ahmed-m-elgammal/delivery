import 'package:flutter/foundation.dart';

/// A counter every surface that shows the balance watches.
///
/// The balance can change without the screen that shows it doing anything: a
/// refund lands, a checkout spends it, a withdrawal is asked for. The screen
/// that made the change bumps this on the way out, and the profile row behind
/// it re-reads. One counter for the whole app, because there is one balance.
final ValueNotifier<int> balanceRevision = ValueNotifier<int>(0);

/// Tells every watcher that the balance may have moved.
void balanceChanged() => balanceRevision.value++;
