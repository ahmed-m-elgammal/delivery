import 'package:material_ui/material_ui.dart';

import '../domain/rider_order.dart';

/// Opens the card a push named, as soon as the home has that card.
///
/// A tap can arrive before the rider home exists: the app may have been on the
/// customer side, and the orders are read after the gate swaps sides. So the
/// order id is kept by the wiring, and the home asks here for the order it
/// names on the first frame that has it. One open per id: the notifier is
/// cleared as it opens, so a rebuild or a remount cannot open the same order
/// twice.
class RiderPushFocus extends StatefulWidget {
  const RiderPushFocus({
    required this.partId,
    required this.orderFor,
    required this.onOpen,
    required this.child,
    super.key,
  });

  /// The part a tapped push named. Null on a build without push, which then
  /// never opens anything by itself.
  final ValueNotifier<String?>? partId;

  /// The card for this part, once the home has loaded it. Null while the list
  /// is still loading, or when the bag is not the rider's any more.
  final RiderOrder? Function(String partId) orderFor;

  /// Opens one order: the home's own route to the order screen.
  final void Function(RiderOrder order) onOpen;

  final Widget child;

  @override
  State<RiderPushFocus> createState() => _RiderPushFocusState();
}

class _RiderPushFocusState extends State<RiderPushFocus> {
  /// The id already opened, so the post-frame callback opens one order once.
  String? _opened;

  @override
  void initState() {
    super.initState();
    widget.partId?.addListener(_schedule);
    _schedule();
  }

  @override
  void didUpdateWidget(RiderPushFocus old) {
    super.didUpdateWidget(old);
    if (old.partId != widget.partId) {
      old.partId?.removeListener(_schedule);
      widget.partId?.addListener(_schedule);
      _schedule();
    }
  }

  @override
  void dispose() {
    widget.partId?.removeListener(_schedule);
    super.dispose();
  }

  /// The list is read after the gate swaps sides, and a widget cannot navigate
  /// while it builds: try after the frame, and again on the next build the home
  /// makes when its snapshot lands.
  void _schedule() {
    final id = widget.partId?.value;
    if (id == null || id == _opened) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.partId?.value != id) return;
      final order = widget.orderFor(id);
      if (order == null) return;
      _opened = id;
      widget.partId?.value = null;
      widget.onOpen(order);
    });
  }

  @override
  Widget build(BuildContext context) {
    _schedule();
    return widget.child;
  }
}
