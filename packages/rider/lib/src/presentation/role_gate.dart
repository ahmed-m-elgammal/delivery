import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_access.dart';
import 'role_gate_view_model.dart';

/// After sign-in: opens the rider home for an approved rider and the customer
/// home for everyone else. [access] null (a demo build, which has no roles)
/// and guests open the customer home without asking.
class RoleGate extends StatefulWidget {
  const RoleGate({
    required this.access,
    required this.isGuest,
    required this.fresh,
    required this.customerHome,
    required this.riderHome,
    super.key,
  });

  final RiderAccessRepository? access;
  final bool isGuest;

  /// True right after a sign-in: ask the backend, not the device memory.
  final bool fresh;

  final WidgetBuilder customerHome;
  final WidgetBuilder riderHome;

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
    )..resolve();
    WidgetsBinding.instance.addObserver(this);
  }

  /// Someone approved while the app was in the background gets the rider
  /// home when they come back.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _viewModel.recheck();
  }

  @override
  void dispose() {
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
