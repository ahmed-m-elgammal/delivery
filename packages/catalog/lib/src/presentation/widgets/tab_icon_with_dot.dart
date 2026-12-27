import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';

/// A tab's icon, with the small dot the Orders tab carries while a bag is
/// moving (idea 9, 26 Dec 2026). The dot is the same badge the cart uses, and
/// it carries a spoken label so the state is not colour alone for a customer
/// on a screen reader.
///
/// Its own widget rather than a method on the screen: the screen was over the
/// line cap, and this is the piece of it that is about one icon.
class TabIconWithDot extends StatelessWidget {
  const TabIconWithDot({
    required this.icon,
    required this.live,
    required this.l10n,
    super.key,
  });

  final IconData icon;

  /// Whether a bag is moving. False draws the plain icon.
  final bool live;

  final CatalogLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    if (!live) return Icon(icon);
    return AppBadge(
      child: Semantics(label: l10n.navOrdersLive, child: Icon(icon)),
    );
  }
}
