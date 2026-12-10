/// Marketak catalog feature module (AGENTS.md rule 1): home screen,
/// categories and vendors.
library;

export 'l10n/catalog_localizations.dart';
export 'src/domain/cart_repository.dart';
export 'src/data/persistent_cart_repository.dart';
export 'src/data/supabase_catalog_gateway.dart';
export 'src/data/prefs_seen_offers.dart';
export 'src/data/supabase_offer_repository.dart';
export 'src/data/supabase_catalog_repository.dart';
export 'src/data/supabase_dish_search_repository.dart';
export 'src/domain/catalog_gateway.dart';
export 'src/domain/dish_hit.dart';
export 'src/domain/dish_search_repository.dart';
export 'src/domain/search_text.dart';
export 'src/domain/catalog_repository.dart';
export 'src/domain/contact_links.dart';
export 'src/domain/home_category.dart';
export 'src/domain/home_data.dart';
export 'src/domain/menu_section_group.dart';
export 'src/domain/offer.dart';
export 'src/domain/offer_repository.dart';
export 'src/domain/seen_offers.dart';
export 'src/domain/product.dart';
export 'src/domain/promo.dart';
export 'src/domain/vendor.dart';
export 'src/domain/vendor_page_data.dart';
export 'src/presentation/home_screen.dart';
export 'src/presentation/home_view_model.dart';
export 'src/presentation/offer_popup.dart';
export 'src/presentation/offer_popup_view_model.dart';
export 'src/presentation/search_screen.dart';
export 'src/presentation/search_view_model.dart';
export 'src/presentation/vendor_screen.dart';
export 'src/presentation/vendor_view_model.dart';
export 'src/presentation/widgets/home_skeleton.dart';
export 'src/presentation/widgets/vendor_skeleton.dart';
