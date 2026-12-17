import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';

/// The note field behind the special request row. Saving hands the words back
/// to the screen, which keeps them on the order until it is placed.
Future<String?> showSpecialRequestSheet(
  BuildContext context, {
  required String note,
}) => AppBottomSheet.show<String>(
  context,
  isScrollControlled: true,
  child: SpecialRequestSheet(note: note),
);

class SpecialRequestSheet extends StatefulWidget {
  const SpecialRequestSheet({required this.note, super.key});

  /// The note as it stands, so editing continues from the customer's own words.
  final String note;

  @override
  State<SpecialRequestSheet> createState() => _SpecialRequestSheetState();
}

class _SpecialRequestSheetState extends State<SpecialRequestSheet> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.note,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.specialRequestTitle,
          style: theme.titleMedium?.copyWith(
            fontWeight: AppFontWeights.emphasis,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: l10n.specialRequestLabel,
          helper: l10n.specialRequestHint,
          controller: _controller,
          maxLines: 3,
          // the same 500-character guard the backend keeps on orders.note (0232)
          maxLength: 500,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppButton(
          label: l10n.specialRequestSave,
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
        ),
      ],
    );
  }
}

/// Opens the note sheet for the note as it stands; returns the saved words, or
/// null when the customer closed it without saving.
Future<String?> openSpecialRequest(
  BuildContext context, {
  required String note,
}) => showSpecialRequestSheet(context, note: note);
