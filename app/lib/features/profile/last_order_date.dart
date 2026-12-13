import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:settings/settings.dart';

/// Reads the customer's newest past order once and hands it to the Profile
/// tab's Order history subtitle.
///
/// The read belongs to the orders module and the row belongs to the settings
/// module; neither imports the other (AGENTS.md rule 1), so the composition
/// root joins them here. It waits at most [AppDuration.optionalRead]: a
/// subtitle is optional, and a slow network must not hold the screen. If the
/// read fails or runs out of time the subtitle is simply absent, which is
/// true; the screen never claims an order that is not there.
class LastOrderDate extends StatefulWidget {
  const LastOrderDate({
    required this.repository,
    required this.builder,
    super.key,
  });

  final OrdersRepository repository;
  final Widget Function(LastOrderInfo? lastOrder) builder;

  @override
  State<LastOrderDate> createState() => _LastOrderDateState();
}

class _LastOrderDateState extends State<LastOrderDate> {
  LastOrderInfo? _lastOrder;

  @override
  void initState() {
    super.initState();
    _read();
  }

  Future<void> _read() async {
    LastOrderInfo? lastOrder;
    try {
      final data = await widget.repository.fetchOrders().timeout(
        AppDuration.optionalRead,
      );
      lastOrder = LastOrderInfo(_newest(data.pastOrders));
    } on Object {
      // unknown, not "no orders": the subtitle stays off
      lastOrder = null;
    }
    if (!mounted) return;
    setState(() => _lastOrder = lastOrder);
  }

  /// The newest past order's date, whatever order the backend returned them
  /// in; null when the customer has never ordered.
  DateTime? _newest(List<PastOrderSummary> pastOrders) {
    DateTime? newest;
    for (final order in pastOrders) {
      if (newest == null || order.date.isAfter(newest)) newest = order.date;
    }
    return newest;
  }

  @override
  Widget build(BuildContext context) => widget.builder(_lastOrder);
}
