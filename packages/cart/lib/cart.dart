/// Public API of the cart module (AGENTS.md rule 1): the
/// checkout-as-cart screen (tasks 5.24). Consumes the cart seam from
/// catalog's public domain API; the in-memory implementation stays in
/// catalog_testing (reviewer seam conditions, 3 Dec).
library;

export 'l10n/cart_localizations.dart';
export 'src/data/prefs_address_corrections.dart';
export 'src/domain/address_corrections.dart';
export 'src/domain/address_autofill.dart';
export 'src/domain/address_fill.dart';
export 'src/domain/address_filler.dart';
export 'src/domain/address_line.dart';
export 'src/domain/checkout_policy.dart';
export 'src/domain/reorder_limits.dart';
export 'src/domain/reorder_message.dart';
export 'src/domain/reorder_use_case.dart';
export 'src/presentation/address_picker.dart';
export 'src/presentation/address_route.dart';
export 'src/presentation/address_screen.dart';
export 'src/presentation/address_view_model.dart';
export 'src/presentation/pin_picker_screen.dart';
export 'src/presentation/profile_gate_screen.dart';
export 'src/presentation/checkout_steps.dart';
export 'src/presentation/checkout_summary.dart';
export 'src/presentation/widgets/cart_placed_state.dart';
export 'src/presentation/widgets/deliver_to_card.dart';
export 'src/presentation/widgets/order_summary_sheet.dart';
export 'src/presentation/profile_gate_view_model.dart';
export 'src/presentation/cart_screen.dart';
export 'src/presentation/cart_view_model.dart';
