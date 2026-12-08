/// Public API of the rider module. Other modules import only this file
/// (AGENTS.md rule 1).
library;

export 'l10n/rider_localizations.dart';
export 'src/data/cached_rider_access.dart';
export 'src/data/prefs_rider_access_store.dart';
export 'src/data/prefs_rider_side_store.dart';
export 'src/data/rider_side_choice.dart';
export 'src/data/supabase_rider_access.dart';
export 'src/domain/rider_access.dart';
export 'src/domain/rider_side.dart';
export 'src/presentation/rider_home_screen.dart';
export 'src/presentation/rider_push_focus.dart';
export 'src/presentation/role_gate.dart';
export 'src/presentation/role_gate_view_model.dart';
export 'src/data/supabase_rider_orders.dart';
export 'src/domain/rider_order.dart';
export 'src/domain/rider_pool.dart';
export 'src/data/supabase_rider_pool.dart';
export 'src/presentation/rider_pool_view_model.dart';
export 'src/presentation/rider_pool_card.dart';
export 'src/presentation/rider_pool_section.dart';
export 'src/presentation/rider_home_view_model.dart';
export 'src/presentation/rider_states.dart';
export 'src/presentation/rider_order_card.dart';
export 'src/data/supabase_rider_order_actions.dart';
export 'src/domain/rider_order_actions.dart';
export 'src/presentation/rider_order_screen.dart';
export 'src/presentation/rider_order_sections.dart';
export 'src/presentation/rider_order_view_model.dart';
export 'src/data/supabase_rider_account.dart';
export 'src/data/supabase_rider_statement.dart';
export 'src/domain/rider_statement.dart';
export 'src/data/supabase_rider_history.dart';
export 'src/domain/rider_history.dart';
export 'src/domain/rider_account.dart';
export 'src/domain/rider_notifications.dart';
