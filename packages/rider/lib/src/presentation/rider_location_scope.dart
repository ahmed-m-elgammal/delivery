import 'package:material_ui/material_ui.dart';
import '../domain/rider_location_permission.dart';

import 'rider_location_consent_view_model.dart';
import 'rider_location_reporter.dart';

/// The rider's position loop and the permission behind it, for everything under
/// the rider home.
///
/// It exists so the two facts have one owner. The loop must start when the
/// rider goes online, stop when the app is not in front and stop when the
/// server says the rider is offline; the permission must be read on the first
/// build and again on every resume. Both are the same lifetime as the rider
/// home, and both are read from inside the online pill, which is a frame above
/// the tabs. An InheritedWidget is the smallest way to give the pill those two
/// without a chain of constructor arguments through four widgets.
class RiderLocationScope extends StatefulWidget {
  const RiderLocationScope({
    required this.gate,
    required this.child,
    this.reporter,
    super.key,
  });

  final RiderPermissionGate gate;
  final Widget child;

  /// Null on a build without a device or a backend: the sheet and the caption
  /// still work, and nothing reports.
  final RiderLocationReporter? reporter;

  /// The permission state, for the sheet and the caption. Null outside a scope,
  /// which is a build with no location wiring: then neither draws.
  static RiderLocationConsentViewModel? consentOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_RiderLocationScopeData>()?.consent;

  /// The loop, so the pill can start it at the moment the rider goes online.
  static RiderLocationReporter? reporterOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_RiderLocationScopeData>()?.reporter;

  @override
  State<RiderLocationScope> createState() => _RiderLocationScopeState();
}

class _RiderLocationScopeState extends State<RiderLocationScope>
    with WidgetsBindingObserver {
  late final RiderLocationConsentViewModel _consent =
      RiderLocationConsentViewModel(gate: widget.gate);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // No writer, no surface: a build with no reporter sends nothing, so there
    // is nothing to explain and nothing to ask. That is also every widget test
    // that builds the rider home without location wiring.
    //
    // The loop is not started here: RiderLocationWatcher starts it on the pill's
    // move to online, whatever moved it. Starting it here as well would send one
    // position for a rider who is offline and then stop, which is a call for
    // nothing.
    if (widget.reporter != null) _consent.load();
  }

  @override
  void didUpdateWidget(RiderLocationScope old) {
    super.didUpdateWidget(old);
    if (old.reporter != widget.reporter) {
      old.reporter?.stop();
      widget.reporter?.start();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // the rider can change the permission in the settings and come back
      if (widget.reporter != null) _consent.load();
      widget.reporter?.resume();
    } else {
      // backgrounded or covered: the GPS stops here, which is the whole
      // battery answer (0176). The last position stays, and it ages.
      widget.reporter?.pause();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.reporter?.stop();
    _consent.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _RiderLocationScopeData(
        consent: _consent,
        reporter: widget.reporter,
        child: widget.child,
      );
}

class _RiderLocationScopeData extends InheritedWidget {
  const _RiderLocationScopeData({
    required this.consent,
    required this.reporter,
    required super.child,
  });

  final RiderLocationConsentViewModel consent;
  final RiderLocationReporter? reporter;

  @override
  bool updateShouldNotify(_RiderLocationScopeData old) =>
      old.consent != consent || old.reporter != reporter;
}
