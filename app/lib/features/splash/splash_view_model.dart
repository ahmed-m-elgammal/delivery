import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';

/// Holds the splash timing state. The view renders [finished] and
/// navigates when it flips; no navigation or business logic lives here.
class SplashViewModel extends ChangeNotifier {
  SplashViewModel({this.duration = AppDuration.splash});

  /// How long the splash stays up before [finished] flips.
  final Duration duration;

  Timer? _timer;
  bool _finished = false;

  /// True once the splash hold time has elapsed.
  bool get finished => _finished;

  /// Starts the hold timer. Called once by the view.
  void start() {
    _timer ??= Timer(duration, () {
      _finished = true;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
