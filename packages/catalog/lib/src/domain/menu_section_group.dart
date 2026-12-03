import 'product.dart';

/// A menu section with its products, grouped by the view model so the
/// view only renders (MVVM audit A2).
class MenuSectionGroup {
  const MenuSectionGroup({required this.section, required this.products});

  final MenuSection section;
  final List<Product> products;
}
