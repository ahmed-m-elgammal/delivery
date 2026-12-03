import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';

/// Optional order-level note ("Special request", Ali 3 Dec) for
/// instructions like "no spicy" or "call me when you arrive". Per-item
/// notes are explicitly deferred. The owning screen's State holds the
/// controller so the field keeps its cursor while the view model owns
/// the text.
class SpecialRequestField extends StatelessWidget {
  const SpecialRequestField({required this.controller, super.key});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    return AppTextField(
      label: l10n.specialRequestLabel,
      // helper, not hint: the guidance must be scannable at rest;
      // Material hides hintText while the label sits inside (B13)
      helper: l10n.specialRequestHint,
      maxLines: 3,
      maxLength: 200,
      controller: controller,
    );
  }
}
