import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/cart_repository.dart';
import '../../domain/product.dart';
import 'menu_item_row.dart';

/// One menu row bound to the live cart, so a row shows how many of its
/// product are in the cart and can change that number without the whole
/// page rebuilding: only this row listens.
class MenuRowWithQuantity extends StatelessWidget {
  const MenuRowWithQuantity({
    required this.product,
    required this.parts,
    required this.quantityOf,
    required this.onAdd,
    required this.onQuantity,
    required this.onOpen,
    super.key,
  });

  final Product product;
  final ValueListenable<List<CartVendorPart>> parts;
  final int Function(List<CartVendorPart>, String) quantityOf;
  final ValueChanged<Product> onAdd;
  final void Function(Product, int) onQuantity;

  /// Opens the item in place; the row body and the row's own button both use
  /// it.
  final ValueChanged<Product> onOpen;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<CartVendorPart>>(
      valueListenable: parts,
      builder: (context, cartParts, _) {
        // an item sold with choices or by weight has no row stepper: its lines
        // can hold different choices or amounts, so its quantity is set on the
        // item itself (flow 1.4, rules-v1 section 10)
        final chooses = product.needsChoice;
        final quantity = chooses ? 0 : quantityOf(cartParts, product.id);
        return MenuItemRow(
          product: product,
          hasOptions: chooses,
          onTap: () => onOpen(product),
          onAdd: chooses ? () => onOpen(product) : () => onAdd(product),
          quantity: quantity,
          onQuantityChanged: chooses
              ? null
              : (value) => onQuantity(product, value),
        );
      },
    );
  }
}
