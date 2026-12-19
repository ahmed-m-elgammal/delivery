import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_access.dart';
import '../data/rider_side_choice.dart';
import 'role_gate_view_model.dart';

/// After sign-in: opens the customer home for everyone, and the rider home only
/// when an approved rider has chosen the rider side on this session. [access]
/// null (a demo build, which has no roles) and guests open the customer home
/// without asking.
class RoleGate extends StatefulWidget {
  const RoleGate({
    required this.access,
    required this.isGuest,
    required this.fresh,
    required this.customerHome,
    required this.riderHome,
    this.side,
    this.roleUpdates,
    this.onResolved,
    super.key,
  });

  final RiderAccessRepository? access;
  final bool isGuest;

  /// True right after a sign-in: ask the backend, not the device memory.
  final bool fresh;

  final WidgetBuilder customerHome;
  final WidgetBuilder riderHome;

  /// The side an approved rider chose to open, when the app has one. Null (a
  /// test, a demo build) means there is no way to the rider home at all: the
  /// rider side is reached only through this choice, so without it an approved
  /// rider opens the customer home like everyone else.
  final RiderSideChoice? side;

  /// Told the role answer by whoever learns it after this gate resolved: the
  /// profile's request row sets it the moment a code is redeemed. Without it the
  /// gate keeps its first answer for the session, the row appears, and the tap
  /// that should cross to the rider side is refused by the gate's own stale
  /// copy (role_gate_view_model's _onSideChanged). It never moves the home: the
  /// row is still the only way across, this only stops the gate refusing it.
  final ValueListenable<bool>? roleUpdates;

  /// Told the role answer once it is known, so the customer side can show the
  /// rider row only to an approved rider. Never called for a guest.
  final void Function(bool approved)? onResolved;

  @override
  State<RoleGate> createState() => _RoleGateState();
}

class _RoleGateState extends State<RoleGate> with WidgetsBindingObserver {
  late final RoleGateViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = RoleGateViewModel(
      access: widget.access,
      isGuest: widget.isGuest,
      fresh: widget.fresh,
      side: widget.side,
      roleUpdates: widget.roleUpdates,
    )..resolve();
    _viewModel.addListener(_reportApproved);
    WidgetsBinding.instance.addObserver(this);
  }

  /// Someone approved while the app was in the background gets the rider
  /// home when they come back.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _viewModel.recheck();
  }

  void _reportApproved() => widget.onResolved?.call(_viewModel.isApproved);

  @override
  void dispose() {
    _viewModel.removeListener(_reportApproved);
    WidgetsBinding.instance.removeObserver(this);
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => switch (_viewModel.destination) {
        RoleGateDestination.rider => widget.riderHome(context),
        RoleGateDestination.customer => widget.customerHome(context),
        RoleGateDestination.checking => Scaffold(
          body: AppLoader(
            label: RiderLocalizations.of(context).riderCheckingAccount,
          ),
        ),
      },
    );
  }
}
