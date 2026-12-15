import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'rider_location_consent_view_model.dart';
import 'rider_location_reporter.dart';
import 'rider_location_scope.dart';
import 'rider_location_sheet.dart';
import 'rider_presence_view_model.dart';

/// Drives the position loop off the presence the app already keeps.
///
/// The trigger is the pill's state moving to online, not the tap that caused it.
/// The pill is one way a rider goes online and not the only one: a shift screen
/// calls the same view model, and a loop hung on the tap left that rider online
/// with nothing sending and nothing to restart it. Whatever moves the flag, this
/// sees the move, asks for the permission if the phone can still be asked, and
/// starts the loop.
///
/// It sits between the pill and the header because the pill owns the state and
/// the header draws the caption: one place, above both, and no widget in the
/// middle has to know about it.
class RiderLocationWatcher extends StatefulWidget {
  const RiderLocationWatcher({
    required this.presence,
    required this.child,
    super.key,
  });

  final RiderPresenceViewModel presence;
  final Widget child;

  @override
  State<RiderLocationWatcher> createState() => _RiderLocationWatcherState();
}

class _RiderLocationWatcherState extends State<RiderLocationWatcher> {
  RiderLocationConsentViewModel? _consent;
  RiderLocationReporter? _reporter;
  bool? _wasOnline;
  bool _asked = false;
  bool _linked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_linked) return;
    _linked = true;
    _consent = RiderLocationScope.consentOf(context);
    _reporter = RiderLocationScope.reporterOf(context);
    widget.presence.addListener(_followPresence);
    _wasOnline = widget.presence.online;
    // already online when this mounted: the pill read the server before the
    // first frame, so the move happened before there was a listener
    if (_wasOnline == true) unawaited(_wentOnline());
  }

  @override
  void didUpdateWidget(RiderLocationWatcher old) {
    super.didUpdateWidget(old);
    if (old.presence != widget.presence) {
      old.presence.removeListener(_followPresence);
      widget.presence.addListener(_followPresence);
      _wasOnline = widget.presence.online;
    }
  }

  /// Only the move into online counts. Going offline needs nothing from here:
  /// the server answers offline and the loop stops on that answer, which is the
  /// authority the pill reads too.
  void _followPresence() {
    final online = widget.presence.online;
    final was = _wasOnline;
    _wasOnline = online;
    if (online == true && was != true) unawaited(_wentOnline());
  }

  Future<void> _wentOnline() async {
    final reporter = _reporter;
    if (reporter == null) return;
    final consent = _consent;
    if (consent != null) {
      await consent.load();
      // asked once a run: the phone stops showing its own dialog after two
      // refusals, and a sheet on every switch is nagging. The caption under the
      // pill is the standing way to fix it, and Go offline is the stop.
      if (!_asked && mounted && consent.canAsk) {
        _asked = true;
        final go = await AppBottomSheet.show<bool>(
          context,
          child: const RiderLocationSheet(),
        );
        if (go ?? false) await consent.ask();
      }
    }
    await reporter.start();
  }

  @override
  void dispose() {
    widget.presence.removeListener(_followPresence);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
