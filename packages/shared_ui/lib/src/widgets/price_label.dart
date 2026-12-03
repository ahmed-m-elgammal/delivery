import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Formatted price with optional currency; both arrive localized and
/// formatted by the caller (money formatting is never done ad hoc).
class PriceLabel extends StatelessWidget {
  const PriceLabel({
    required this.amount,
    this.currency,
    this.large = false,
    super.key,
  });

  final String amount;
  final String? currency;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final base = large ? theme.titleLarge : theme.titleMedium;
    return Text(
      currency == null ? amount : '$amount $currency',
      style: base?.copyWith(fontWeight: AppFontWeights.emphasis),
    );
  }
}
