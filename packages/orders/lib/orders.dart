/// Orders feature: order history and the in-flight order (AGENTS.md
/// rule 1). Consumed by the catalog shell (home shows order summary
/// cards, the orders tab renders OrdersBody) and by checkout later.
library;

export 'l10n/orders_localizations.dart';
export 'src/data/orders_diagnostics.dart';
export 'src/data/orders_gateway.dart';
export 'src/data/orders_mapper.dart';
export 'src/data/supabase_order_placement.dart';
export 'src/data/supabase_order_live_updates.dart';
export 'src/data/supabase_orders_gateway.dart';
export 'src/data/supabase_orders_repository.dart';
export 'src/domain/address_book.dart';
export 'src/domain/cash_at_the_door.dart';
export 'src/domain/order.dart';
export 'src/domain/cancel_refusal.dart';
export 'src/domain/cart_quote.dart';
export 'src/domain/checkout_key.dart';
export 'src/domain/order_placement.dart';
export 'src/domain/schedule_slot_source.dart';
export 'src/domain/orders_data.dart';
export 'src/domain/order_estimate.dart';
export 'src/domain/order_live_updates.dart';
export 'src/domain/order_tracking.dart';
export 'src/domain/orders_repository.dart';
export 'src/presentation/orders_body.dart';
export 'src/presentation/order_tracking_screen.dart';
export 'src/presentation/order_tracking_view_model.dart';
export 'src/presentation/orders_view_model.dart';
export 'src/presentation/widgets/active_order_card.dart';
export 'src/presentation/widgets/last_order_card.dart';
export 'src/presentation/widgets/orders_skeleton.dart';
export 'src/presentation/widgets/past_order_card.dart';
export 'src/presentation/widgets/tracking_skeleton.dart';
